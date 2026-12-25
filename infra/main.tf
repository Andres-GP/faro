terraform {
  required_version = ">= 1.6"
  required_providers {
    oci = {
      source  = "oracle/oci"
      version = "~> 10.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "oci" {
  config_file_profile = var.oci_profile
  region              = var.region
}

locals {
  compartment = coalesce(var.compartment_ocid, var.tenancy_ocid)
  tags        = { project = "faro", managed-by = "opentofu" }
}

data "oci_identity_availability_domains" "ads" {
  compartment_id = var.tenancy_ocid
}

# Latest Ubuntu 24.04 build for Ampere, so a re-create never boots a stale image.
data "oci_core_images" "ubuntu" {
  compartment_id           = local.compartment
  operating_system         = "Canonical Ubuntu"
  operating_system_version = "24.04"
  shape                    = "VM.Standard.A1.Flex"
  sort_by                  = "TIMECREATED"
  sort_order               = "DESC"
}

# ---------------------------------------------------------------- network

resource "oci_core_vcn" "faro" {
  compartment_id = local.compartment
  cidr_blocks    = ["10.42.0.0/16"]
  display_name   = "faro"
  dns_label      = "faro"
  freeform_tags  = local.tags
}

resource "oci_core_internet_gateway" "faro" {
  compartment_id = local.compartment
  vcn_id         = oci_core_vcn.faro.id
  display_name   = "faro-igw"
  freeform_tags  = local.tags
}

resource "oci_core_route_table" "public" {
  compartment_id = local.compartment
  vcn_id         = oci_core_vcn.faro.id
  display_name   = "faro-public"
  freeform_tags  = local.tags

  route_rules {
    destination       = "0.0.0.0/0"
    network_entity_id = oci_core_internet_gateway.faro.id
  }
}

resource "oci_core_security_list" "public" {
  compartment_id = local.compartment
  vcn_id         = oci_core_vcn.faro.id
  display_name   = "faro-public"
  freeform_tags  = local.tags

  egress_security_rules {
    destination = "0.0.0.0/0"
    protocol    = "all"
  }

  # SSH only from the admin's address. Everything else goes through Caddy.
  ingress_security_rules {
    protocol = "6"
    source   = var.ssh_cidr
    tcp_options {
      min = 22
      max = 22
    }
  }

  dynamic "ingress_security_rules" {
    for_each = [80, 443]
    content {
      protocol = "6"
      source   = "0.0.0.0/0"
      tcp_options {
        min = ingress_security_rules.value
        max = ingress_security_rules.value
      }
    }
  }

  # Path MTU discovery.
  ingress_security_rules {
    protocol = "1"
    source   = "0.0.0.0/0"
    icmp_options {
      type = 3
      code = 4
    }
  }
}

resource "oci_core_subnet" "public" {
  compartment_id    = local.compartment
  vcn_id            = oci_core_vcn.faro.id
  cidr_block        = "10.42.1.0/24"
  display_name      = "faro-public"
  dns_label         = "public"
  route_table_id    = oci_core_route_table.public.id
  security_list_ids = [oci_core_security_list.public.id]
  freeform_tags     = local.tags
}

# ---------------------------------------------------------------- secrets

resource "random_password" "postgres" {
  length  = 32
  special = false
}

resource "random_password" "clickhouse" {
  length  = 32
  special = false
}

resource "random_password" "redis" {
  length  = 32
  special = false
}

resource "random_password" "minio" {
  length  = 32
  special = false
}

resource "random_password" "nextauth" {
  length  = 48
  special = false
}

resource "random_password" "salt" {
  length  = 32
  special = false
}

resource "random_password" "admin" {
  length  = 24
  special = false
}

resource "random_id" "encryption_key" {
  byte_length = 32
}

resource "random_uuid" "public_key" {}
resource "random_uuid" "secret_key" {}

locals {
  public_key = "pk-lf-${random_uuid.public_key.result}"
  secret_key = "sk-lf-${random_uuid.secret_key.result}"
}

# ---------------------------------------------------------------- server

resource "oci_core_instance" "faro" {
  compartment_id      = local.compartment
  availability_domain = data.oci_identity_availability_domains.ads.availability_domains[0].name
  display_name        = "faro"
  shape               = "VM.Standard.A1.Flex"
  freeform_tags       = local.tags

  # The whole Always Free Ampere allowance, in one machine.
  shape_config {
    ocpus         = var.ocpus
    memory_in_gbs = var.memory_gb
  }

  source_details {
    source_type             = "image"
    source_id               = data.oci_core_images.ubuntu.images[0].id
    boot_volume_size_in_gbs = var.boot_volume_gb
  }

  create_vnic_details {
    subnet_id        = oci_core_subnet.public.id
    assign_public_ip = true
    hostname_label   = "faro"
  }

  metadata = {
    ssh_authorized_keys = trimspace(file(pathexpand(var.ssh_public_key_path)))
    user_data = base64encode(templatefile("${path.module}/cloud-init.yaml", {
      repo_url = var.repo_url
      env = templatefile("${path.module}/langfuse.env.tftpl", {
        postgres_password   = random_password.postgres.result
        clickhouse_password = random_password.clickhouse.result
        redis_password      = random_password.redis.result
        minio_password      = random_password.minio.result
        nextauth_secret     = random_password.nextauth.result
        salt                = random_password.salt.result
        encryption_key      = random_id.encryption_key.hex
        admin_email         = var.admin_email
        admin_password      = random_password.admin.result
        project_id          = var.project_id
        public_key          = local.public_key
        secret_key          = local.secret_key
      })
    }))
  }

  # Secrets and bootstrap only matter on first boot; later changes ship through git.
  lifecycle {
    ignore_changes = [metadata, source_details[0].source_id]
  }
}
