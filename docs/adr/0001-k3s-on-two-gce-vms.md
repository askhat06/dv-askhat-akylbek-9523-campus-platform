# 0001. Kubernetes: k3s on two Compute Engine VMs

* Status: accepted · Date: 2026-12-10

## Context
The variant requires `k3s-2-nodes`: a real multi-node cluster built on cloud VMs by Terraform/scripts.
We need an ingress, node failure tolerance for the app, and a place for a self-hosted database that is not public.

## Decision
Two `e2-standard-2` Debian 12 VMs created by Terraform. The **server** VM sits in the public subnet with the only
external IP and runs the control plane and Traefik. The **agent** VM sits in the private subnet without an external
IP, is labelled `role=db`, and runs PostgreSQL and ClickHouse. Both are bootstrapped by GCE startup scripts
(`infra/terraform/templates/*.tftpl`) that read the join token from Secret Manager. k3s add-ons (Traefik,
local-path storage, metrics-server, helm-controller) are reused instead of installing them separately.

## Alternatives
* **GKE** — the control plane fee is covered for one zonal cluster, but nodes and a load balancer cost more and the
  variant asks for k3s.
* **One node** — cheaper, but no node failure drill and the DB would share the public node.
* **kind/k3d locally** — capped at half points, no cloud networking.

## Consequences
+ Cheap (about $0.13/h for both VMs), boots in about 2 minutes, `terraform destroy` removes everything.
+ The node drill is real: draining the server moves the app pods to the agent.
− The control plane is a single point of failure (no HA etcd). Acceptable for a course project.
− PostgreSQL uses a local-path PV, so it is tied to the agent node; losing that disk is covered by backups, not replication.
