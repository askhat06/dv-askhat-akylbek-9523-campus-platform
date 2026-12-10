variable "prefix" {
  description = "Variant resource_prefix: start of every cloud and Kubernetes resource name"
  type        = string
  default     = "dv-askhat-akylbek-9523"
}

variable "project_id" {
  description = "GCP project"
  type        = string
  default     = "dv-askhat-akylbek-9523"
}

variable "region" {
  description = "GCP region (us-central1 is in the Always Free list)"
  type        = string
  default     = "us-central1"
}

variable "zone" {
  type    = string
  default = "us-central1-a"
}

variable "vpc_cidr" {
  description = "Variant vpc_cidr. Subnets are carved out of it."
  type        = string
  default     = "10.95.0.0/16"
}

variable "admin_cidr" {
  description = "Your public IP as x.x.x.x/32: the only source allowed to reach the Kubernetes API (6443). SSH is only via IAP."
  type        = string
}

variable "server_machine_type" {
  description = "k3s server: public subnet, Traefik ingress, monitoring"
  type        = string
  default     = "e2-standard-2"
}

variable "agent_machine_type" {
  description = "k3s agent: private subnet, no external IP, runs PostgreSQL and ClickHouse"
  type        = string
  default     = "e2-standard-2"
}

variable "backup_retention_days" {
  description = "Variant backup_retention_days: lifecycle delete age on the backup bucket"
  type        = number
  default     = 7
}

variable "log_retention_days" {
  description = "Retention of the Cloud Logging bucket that receives pod logs"
  type        = number
  default     = 7
}

variable "github_repo" {
  description = "owner/name of the GitHub repository allowed to use Workload Identity Federation"
  type        = string
  default     = "askhat06/dv-askhat-akylbek-9523-campus-platform"
}

variable "k3s_version" {
  type    = string
  default = "v1.34.3+k3s1"
}
