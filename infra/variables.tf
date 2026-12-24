variable "tenancy_ocid" {
  description = "Tenancy OCID, from ~/.oci/config."
  type        = string
}

variable "compartment_ocid" {
  description = "Compartment for every resource. Defaults to the tenancy root."
  type        = string
  default     = null
}

variable "oci_profile" {
  description = "Profile in ~/.oci/config that signs API calls."
  type        = string
  default     = "DEFAULT"
}

variable "region" {
  description = "Home region. Always Free Ampere capacity only exists there."
  type        = string
  default     = "sa-bogota-1"
}

variable "ocpus" {
  description = "Ampere cores. 2 is the 2026 Always Free allowance."
  type        = number
  default     = 2
  validation {
    condition     = var.ocpus >= 1 && var.ocpus <= 2
    error_message = "Stay inside the Always Free allowance: 1 or 2 OCPUs."
  }
}

variable "memory_gb" {
  description = "Memory in GB. 12 is the 2026 Always Free allowance."
  type        = number
  default     = 12
  validation {
    condition     = var.memory_gb >= 6 && var.memory_gb <= 12
    error_message = "Stay inside the Always Free allowance: at most 12 GB."
  }
}

variable "boot_volume_gb" {
  description = "Boot volume size. Always Free covers 200 GB of block storage in total."
  type        = number
  default     = 100
  validation {
    condition     = var.boot_volume_gb >= 50 && var.boot_volume_gb <= 200
    error_message = "Between 50 and 200 GB, the Always Free block storage allowance."
  }
}

variable "ssh_cidr" {
  description = "Only this range can reach SSH, e.g. your IP with /32."
  type        = string
}

variable "ssh_public_key_path" {
  description = "Public key installed for the ubuntu user."
  type        = string
  default     = "~/.ssh/faro_ed25519.pub"
}

variable "repo_url" {
  description = "Public git repository the server pulls its configuration from."
  type        = string
  default     = "https://github.com/Andres-GP/faro.git"
}

variable "admin_email" {
  description = "Login for the first Langfuse user. Sign up is disabled after that."
  type        = string
  default     = "admin@faro.local"
}

variable "project_id" {
  description = "Id of the Langfuse project created on first boot."
  type        = string
  default     = "portfolio"
}

variable "alert_email" {
  description = "Where budget alerts go. Keep it in terraform.tfvars, which is git-ignored."
  type        = string
  default     = null
}
