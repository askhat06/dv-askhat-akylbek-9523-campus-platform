locals {
  public_cidr  = cidrsubnet(var.vpc_cidr, 8, 1) # 10.95.1.0/24
  private_cidr = cidrsubnet(var.vpc_cidr, 8, 2) # 10.95.2.0/24
}

resource "google_compute_network" "vpc" {
  name                    = "${var.prefix}-vpc"
  auto_create_subnetworks = false
}

resource "google_compute_subnetwork" "public" {
  name                     = "${var.prefix}-public"
  network                  = google_compute_network.vpc.id
  ip_cidr_range            = local.public_cidr
  region                   = var.region
  private_ip_google_access = true
  log_config {
    aggregation_interval = "INTERVAL_10_MIN"
    flow_sampling        = 0.5
  }
}

resource "google_compute_subnetwork" "private" {
  name                     = "${var.prefix}-private"
  network                  = google_compute_network.vpc.id
  ip_cidr_range            = local.private_cidr
  region                   = var.region
  private_ip_google_access = true # GCS / Artifact Registry / Secret Manager without internet
  log_config {
    aggregation_interval = "INTERVAL_10_MIN"
    flow_sampling        = 0.5
  }
}

# Egress for the private subnet only (image pulls from Docker Hub/quay). No inbound.
resource "google_compute_router" "router" {
  name    = "${var.prefix}-router"
  network = google_compute_network.vpc.id
  region  = var.region
}

resource "google_compute_router_nat" "nat" {
  name                               = "${var.prefix}-nat"
  router                             = google_compute_router.router.name
  region                             = var.region
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "LIST_OF_SUBNETWORKS"
  subnetwork {
    name                    = google_compute_subnetwork.private.id
    source_ip_ranges_to_nat = ["ALL_IP_RANGES"]
  }
  log_config {
    enable = true
    filter = "ERRORS_ONLY"
  }
}

# ---------- firewall: everything not listed is denied (implied deny ingress) ----------

resource "google_compute_firewall" "ingress_web" {
  name          = "${var.prefix}-allow-web"
  network       = google_compute_network.vpc.id
  description   = "Traefik ingress: the only service open to the internet"
  direction     = "INGRESS"
  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["${var.prefix}-server"]
  allow {
    protocol = "tcp"
    ports    = ["80", "443"]
  }
}

resource "google_compute_firewall" "kubeapi_admin" {
  name          = "${var.prefix}-allow-kubeapi-admin"
  network       = google_compute_network.vpc.id
  description   = "Kubernetes API only from the admin IP"
  direction     = "INGRESS"
  source_ranges = [var.admin_cidr]
  target_tags   = ["${var.prefix}-server"]
  allow {
    protocol = "tcp"
    ports    = ["6443"]
  }
}

resource "google_compute_firewall" "iap_ssh" {
  name          = "${var.prefix}-allow-iap-ssh"
  network       = google_compute_network.vpc.id
  description   = "SSH only through Identity-Aware Proxy (no SSH from the internet)"
  direction     = "INGRESS"
  source_ranges = ["35.235.240.0/20"]
  target_tags   = ["${var.prefix}-server", "${var.prefix}-agent"]
  allow {
    protocol = "tcp"
    ports    = ["22"]
  }
}

resource "google_compute_firewall" "cluster_internal" {
  name        = "${var.prefix}-allow-cluster"
  network     = google_compute_network.vpc.id
  description = "Node-to-node k3s traffic (API, flannel VXLAN, kubelet, pods) between the two nodes only"
  direction   = "INGRESS"
  source_tags = ["${var.prefix}-server", "${var.prefix}-agent"]
  target_tags = ["${var.prefix}-server", "${var.prefix}-agent"]
  allow { protocol = "tcp" }
  allow { protocol = "udp" }
  allow { protocol = "icmp" }
}
