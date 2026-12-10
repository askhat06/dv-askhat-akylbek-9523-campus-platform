# ---------- container registry ----------
resource "google_artifact_registry_repository" "app" {
  repository_id = var.prefix
  location      = var.region
  format        = "DOCKER"
  description   = "campus-app images, tagged with git SHA and semver"
  docker_config {
    immutable_tags = true # a tag always means the same image
  }
  cleanup_policies {
    id     = "keep-last-30"
    action = "KEEP"
    most_recent_versions {
      keep_count = 30
    }
  }
}

# ---------- buckets ----------
resource "google_storage_bucket" "backups" {
  name                        = "${var.prefix}-backups"
  location                    = var.region
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = true

  # variant: backup_retention_days = 7
  lifecycle_rule {
    condition {
      age            = var.backup_retention_days
      matches_prefix = ["postgres/"]
    }
    action {
      type = "Delete"
    }
  }
}

resource "google_storage_bucket" "files" {
  name                        = "${var.prefix}-files"
  location                    = var.region
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = true
}

# ---------- logs: pod logs land in a dedicated bucket with 7-day retention ----------
resource "google_logging_project_bucket_config" "k8s" {
  project        = var.project_id
  location       = "global"
  bucket_id      = "${var.prefix}-k8s"
  retention_days = var.log_retention_days
}

resource "google_logging_project_sink" "k8s" {
  name                   = "${var.prefix}-k8s-sink"
  destination            = "logging.googleapis.com/${google_logging_project_bucket_config.k8s.id}"
  filter                 = "resource.type=\"k8s_container\" AND resource.labels.cluster_name=\"${var.prefix}-k3s\""
  unique_writer_identity = true
}

# ---------- secrets: placeholders only, values are set by ops/seed-secrets.sh ----------
# Secret id = <prefix>__<namespace>__<k8s-secret>__<key>; the sync step turns it into a Kubernetes Secret.
locals {
  app_secrets = toset([
    "${var.prefix}__${var.prefix}__app-secrets__SECRET_KEY",
    "${var.prefix}__${var.prefix}__app-secrets__CLICKHOUSE_URL",
    "${var.prefix}__${var.prefix}__db-secrets__POSTGRES_PASSWORD",
    "${var.prefix}__${var.prefix}__db-secrets__ADMIN_PASSWORD",
    "${var.prefix}__${var.prefix}__db-secrets__APP_RW_PASSWORD",
    "${var.prefix}__${var.prefix}__db-secrets__APP_RO_PASSWORD",
    "${var.prefix}__${var.prefix}__db-secrets__CLICKHOUSE_PASSWORD",
    "${var.prefix}__monitoring__grafana-admin__admin-user",
    "${var.prefix}__monitoring__grafana-admin__admin-password",
    "${var.prefix}__monitoring__grafana-datasources__APP_RO_PASSWORD",
    "${var.prefix}__monitoring__grafana-datasources__CLICKHOUSE_PASSWORD",
  ])
}

resource "google_secret_manager_secret" "app" {
  for_each  = local.app_secrets
  secret_id = each.value
  replication {
    user_managed {
      replicas {
        location = var.region
      }
    }
  }
}

resource "google_secret_manager_secret" "k3s_token" {
  secret_id = "${var.prefix}-k3s-token"
  replication {
    user_managed {
      replicas {
        location = var.region
      }
    }
  }
}

resource "google_secret_manager_secret_version" "k3s_token" {
  secret      = google_secret_manager_secret.k3s_token.id
  secret_data = random_password.k3s_token.result
}
