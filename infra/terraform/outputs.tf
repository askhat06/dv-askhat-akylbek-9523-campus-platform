output "vpc" {
  value = {
    name           = google_compute_network.vpc.name
    vpc_cidr       = var.vpc_cidr
    public_subnet  = google_compute_subnetwork.public.ip_cidr_range
    private_subnet = google_compute_subnetwork.private.ip_cidr_range
  }
}
output "server_public_ip" {
  description = "App URL: http://<ip>/"
  value       = google_compute_instance.server.network_interface[0].access_config[0].nat_ip
}
output "server_private_ip" {
  value = google_compute_instance.server.network_interface[0].network_ip
}
output "agent_private_ip" {
  description = "Database node: private only, no external IP"
  value       = google_compute_instance.agent.network_interface[0].network_ip
}
output "registry" {
  value = local.registry
}
output "backup_bucket" {
  value = google_storage_bucket.backups.name
}
output "files_bucket" {
  value = google_storage_bucket.files.name
}
output "log_bucket" {
  value = google_logging_project_bucket_config.k8s.id
}
output "node_service_account" {
  value = google_service_account.node.email
}
output "ci_service_account" {
  description = "GitHub repo variable GCP_SA"
  value       = google_service_account.ci.email
}
output "wif_provider" {
  description = "GitHub repo variable GCP_WIF_PROVIDER"
  value       = google_iam_workload_identity_pool_provider.github.name
}
