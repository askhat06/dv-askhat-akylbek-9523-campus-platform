terraform {
  required_version = ">= 1.6"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
  # State: local file, never committed (.gitignore). Remote state is optional:
  #   terraform init -backend-config="bucket=<prefix>-tfstate"  (see README)
}

provider "google" {
  project = var.project_id
  region  = var.region
  zone    = var.zone
  default_labels = {
    project = var.prefix
    owner   = "askhat-akylbek"
    managed = "terraform"
  }
}
