resource "random_password" "k3s_token" {
  length  = 48
  special = false
}

locals {
  registry = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.app.repository_id}"
  common = {
    prefix       = var.prefix
    project_id   = var.project_id
    k3s_version  = var.k3s_version
    token_secret = google_secret_manager_secret.k3s_token.secret_id
  }
}

resource "google_compute_instance" "server" {
  name         = "${var.prefix}-k3s-server"
  machine_type = var.server_machine_type
  zone         = var.zone
  tags         = ["${var.prefix}-server"]

  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-12"
      size  = 30
      type  = "pd-balanced"
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.public.id
    access_config {} # the ONE public IP of the platform
  }

  service_account {
    email  = google_service_account.node.email
    scopes = ["cloud-platform"]
  }

  shielded_instance_config {
    enable_secure_boot          = true
    enable_vtpm                 = true
    enable_integrity_monitoring = true
  }

  metadata = {
    enable-oslogin         = "TRUE"
    block-project-ssh-keys = "TRUE"
    startup-script = templatefile("${path.module}/templates/server.sh.tftpl", merge(local.common, {
      registry    = local.registry
      region      = var.region
      sync_script = file("${path.module}/../../ops/node/sync-secrets.sh")
      ar_script   = file("${path.module}/../../ops/node/registry-refresh.sh")
    }))
  }

  depends_on = [google_secret_manager_secret_version.k3s_token, google_secret_manager_secret_iam_member.node_k3s_token]
}

resource "google_compute_instance" "agent" {
  name         = "${var.prefix}-k3s-agent"
  machine_type = var.agent_machine_type
  zone         = var.zone
  tags         = ["${var.prefix}-agent"]

  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-12"
      size  = 30
      type  = "pd-balanced"
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.private.id
    # no access_config: no external IP, the database node is not reachable from the internet
  }

  service_account {
    email  = google_service_account.node.email
    scopes = ["cloud-platform"]
  }

  shielded_instance_config {
    enable_secure_boot          = true
    enable_vtpm                 = true
    enable_integrity_monitoring = true
  }

  metadata = {
    enable-oslogin         = "TRUE"
    block-project-ssh-keys = "TRUE"
    startup-script = templatefile("${path.module}/templates/agent.sh.tftpl", merge(local.common, {
      server_ip = google_compute_instance.server.network_interface[0].network_ip
    }))
  }

  depends_on = [google_compute_router_nat.nat]
}
