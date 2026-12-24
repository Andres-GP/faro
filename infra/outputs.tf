output "public_ip" {
  description = "Public address of the server."
  value       = oci_core_instance.faro.public_ip
}

output "url" {
  description = "Langfuse, served by Caddy with a Let's Encrypt certificate."
  value       = "https://faro-${replace(oci_core_instance.faro.public_ip, ".", "-")}.sslip.io"
}

output "ssh" {
  description = "Admin shell."
  value       = "ssh -i ~/.ssh/faro_ed25519 ubuntu@${oci_core_instance.faro.public_ip}"
}

output "project_id" {
  description = "Langfuse project id, sent as the langfuse-project-id header."
  value       = var.project_id
}

output "public_key" {
  description = "Langfuse project public key."
  value       = local.public_key
}

output "secret_key" {
  description = "Langfuse project secret key. Read it with: tofu output -raw secret_key"
  value       = local.secret_key
  sensitive   = true
}

output "admin_email" {
  description = "Langfuse login."
  value       = var.admin_email
}

output "admin_password" {
  description = "Langfuse password. Read it with: tofu output -raw admin_password"
  value       = random_password.admin.result
  sensitive   = true
}
