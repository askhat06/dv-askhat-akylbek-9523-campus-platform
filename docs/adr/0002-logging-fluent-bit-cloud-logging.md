# 0002. Logging: Fluent Bit to Google Cloud Logging, 7-day retention

* Status: accepted · Date: 2026-12-10

## Context
The variant's `logging_stack` is `cloud-logging-fluentbit`. The app writes one JSON line per request with a `request_id`.
We need all pod logs in one place, a query that follows a request, and a retention policy.

## Decision
Fluent Bit runs as a DaemonSet (k3s HelmChart `k8s/platform/fluent-bit.yaml`), tails `/var/log/containers/*.log`
with the CRI parser, enriches records with Kubernetes metadata, merges the app's JSON into `jsonPayload`, and sends them
with the `stackdriver` output as `k8s_container` resources of cluster `dv-askhat-akylbek-9523-k3s`. It authenticates
with the VM service account (`roles/logging.logWriter`) through the metadata server — no key files.
A Terraform log sink routes these entries into the log bucket `dv-askhat-akylbek-9523-k8s` with **7-day retention**.

Query: `jsonPayload.request_id="<id>"` (the id is returned in the `x-request-id` header).

## Why 7 days
Logs are for debugging recent incidents; metrics (Prometheus, 3 days) and backups cover the rest. Seven days covers a
week of operation plus a weekend, keeps the volume far below the 50 GiB/month free allotment, and limits how long
request metadata is stored.

## Alternatives
* Loki + Alloy in the cluster — not my variant; also costs cluster memory.
* Cloud Logging agent (Ops Agent) on the VMs — collects host logs well, but Kubernetes metadata is weaker than Fluent Bit's filter.
