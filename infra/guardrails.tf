# Cost guardrails. The account stays on Free Tier (never upgraded), so Oracle
# cannot bill it; these make that hold even if someone upgrades it by mistake.

# Quotas cap what can be created in the tenancy at the Always Free allowance:
# every compute shape is zeroed, then only the free ones get their free amount.
resource "oci_limits_quota" "always_free" {
  compartment_id = var.tenancy_ocid
  name           = "faro-always-free-only"
  description    = "Only Always Free compute and storage can be created."
  freeform_tags  = local.tags
  statements = [
    "zero compute-core quotas in tenancy",
    "zero compute-memory quotas in tenancy",
    "set compute-core quota standard-a1-core-count to ${var.ocpus} in tenancy",
    "set compute-memory quota standard-a1-memory-count to ${var.memory_gb} in tenancy",
    # A1 is also counted per region; both names need the allowance.
    "set compute-core quota standard-a1-core-regional-count to ${var.ocpus} in tenancy",
    "set compute-memory quota standard-a1-memory-regional-count to ${var.memory_gb} in tenancy",
    "set compute-core quota standard-e2-micro-core-count to 2 in tenancy",
    "set block-storage quota total-storage-gb to 200 in tenancy",
  ]
}

# A $1 budget with an alert on the first cent of real spend, and a forecast alert.
resource "oci_budget_budget" "tripwire" {
  compartment_id = var.tenancy_ocid
  target_type    = "COMPARTMENT"
  targets        = [var.tenancy_ocid]
  amount         = 1
  reset_period   = "MONTHLY"
  display_name   = "faro-tripwire"
  description    = "Should stay at $0. Any alert means something paid exists."
  freeform_tags  = local.tags
}

resource "oci_budget_alert_rule" "actual" {
  count          = var.alert_email == null ? 0 : 1
  budget_id      = oci_budget_budget.tripwire.id
  type           = "ACTUAL"
  threshold      = 1
  threshold_type = "PERCENTAGE"
  display_name   = "any-actual-spend"
  recipients     = var.alert_email
  message        = "OCI spend is above $0.01 this month. faro should cost nothing: check for paid resources."
}

resource "oci_budget_alert_rule" "forecast" {
  count          = var.alert_email == null ? 0 : 1
  budget_id      = oci_budget_budget.tripwire.id
  type           = "FORECAST"
  threshold      = 50
  threshold_type = "PERCENTAGE"
  display_name   = "forecast-spend"
  recipients     = var.alert_email
  message        = "OCI forecasts spend this month. faro should cost nothing: check for paid resources."
}
