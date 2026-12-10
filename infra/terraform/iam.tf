data "google_project" "this" {}

# ---------- node identity: the only credential on the VMs (no key files) ----------
resource "google_service_account" "node" {
  account_id   = "dv-askhat-9523-node"
  display_name = "${var.prefix} k3s nodes"
}

resource "google_project_iam_member" "node" {
  for_each = toset([
    "roles/logging.logWriter", # Fluent Bit -> Cloud Logging
    "roles/monitoring.metricWriter",
    "roles/secretmanager.viewer", # list secret names (metadata only) for the sync step
  ])
  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.node.email}"
}

resource "google_secret_manager_secret_iam_member" "node_access" {
  for_each  = google_secret_manager_secret.app
  secret_id = each.value.id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.node.email}"
}

resource "google_secret_manager_secret_iam_member" "node_k3s_token" {
  secret_id = google_secret_manager_secret.k3s_token.id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.node.email}"
}

resource "google_artifact_registry_repository_iam_member" "node_pull" {
  repository = google_artifact_registry_repository.app.name
  location   = var.region
  role       = "roles/artifactregistry.reader"
  member     = "serviceAccount:${google_service_account.node.email}"
}

resource "google_storage_bucket_iam_member" "node_buckets" {
  for_each = { backups = google_storage_bucket.backups.name, files = google_storage_bucket.files.name }
  bucket   = each.value
  role     = "roles/storage.objectAdmin"
  member   = "serviceAccount:${google_service_account.node.email}"
}

# ---------- CI: GitHub Actions via Workload Identity Federation (no JSON keys) ----------
resource "google_service_account" "ci" {
  account_id   = "dv-askhat-9523-ci"
  display_name = "${var.prefix} GitHub Actions"
}

resource "google_iam_workload_identity_pool" "github" {
  workload_identity_pool_id = "dv-askhat-9523-github"
  display_name              = "GitHub Actions"
}

resource "google_iam_workload_identity_pool_provider" "github" {
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = "github"
  display_name                       = "GitHub OIDC"
  attribute_mapping = {
    "google.subject"       = "assertion.sub"
    "attribute.repository" = "assertion.repository"
    "attribute.ref"        = "assertion.ref"
  }
  attribute_condition = "assertion.repository == '${var.github_repo}'"
  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

resource "google_service_account_iam_member" "ci_wif" {
  service_account_id = google_service_account.ci.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/attribute.repository/${var.github_repo}"
}

resource "google_artifact_registry_repository_iam_member" "ci_push" {
  repository = google_artifact_registry_repository.app.name
  location   = var.region
  role       = "roles/artifactregistry.writer"
  member     = "serviceAccount:${google_service_account.ci.email}"
}

# deploy = IAP-tunnelled OS Login SSH to the k3s server, then ops/deploy.sh
resource "google_project_iam_member" "ci" {
  for_each = toset([
    "roles/compute.viewer",
    "roles/compute.osAdminLogin",
    "roles/iap.tunnelResourceAccessor",
  ])
  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.ci.email}"
}

resource "google_service_account_iam_member" "ci_act_as_node" {
  service_account_id = google_service_account.node.name
  role               = "roles/iam.serviceAccountUser"
  member             = "serviceAccount:${google_service_account.ci.email}"
}

# /readyz checks the bucket with buckets.get (objectAdmin has only object permissions)
resource "google_storage_bucket_iam_member" "node_bucket_read" {
  for_each = { backups = google_storage_bucket.backups.name, files = google_storage_bucket.files.name }
  bucket   = each.value
  role     = "roles/storage.legacyBucketReader"
  member   = "serviceAccount:${google_service_account.node.email}"
}
