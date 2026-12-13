# Change: Add Garmin health dashboards to Grafana

## Why
The owner's Garmin data (sleep, heart rate, HRV, stress, body battery, activities) lives only in Garmin Connect. Pulling it into the homelab gives long-term trends in the Grafana that already exists, without sending any of it through Prometheus.

## What Changes
- New `garmin` namespace and Argo CD Application `garmin` under the app-of-apps
- InfluxDB 1.11 (`influxdb:1.11.8`) on a 5Gi local-path volume, with SOPS-encrypted passwords for an admin, a read/write `garmin` user for the fetcher and a read-only `grafana` user
- [garmin-grafana](https://github.com/arpanghosh8453/garmin-grafana)'s fetcher (`thisisarpanghosh/garmin-fetch-data:v0.5.0`) as a Deployment that polls Garmin Connect and writes to InfluxDB. It logs in only with stored tokens; the live tokens sit on a small volume, seeded from a SOPS Secret. It ships with `replicas: 0` until the owner creates that Secret from a separate Garmin login
- Grafana: an InfluxDB data source provisioned by the datasource sidecar from a SOPS Secret in `monitoring`, and the project's "Garmin Stats" dashboard as a sidecar ConfigMap
- Egress: a `garmin` allowlist (fetcher to `connectapi.garmin.com` and `diauth.garmin.com` on 443 and to InfluxDB; InfluxDB nothing) and Grafana to InfluxDB in `egress-monitoring.yaml`

## Impact
- Affected specs: `garmin-health` (new)
- Affected code:
  - `kubernetes/argocd-apps/garmin/garmin-app.yaml`
  - `kubernetes/manifests/garmin/` (namespace, InfluxDB, fetcher, `garmin-influxdb.sops.yaml`, KSOPS generator, kustomization)
  - `kubernetes/manifests/monitoring/dashboard-garmin.yaml`
  - `kubernetes/manifests/monitoring/sops/grafana-datasource-garmin.sops.yaml` and `ksops-generator.yaml`
  - `kubernetes/manifests/egress/egress-garmin.yaml`, `egress-monitoring.yaml`
  - `AGENTS.md` (managed applications)
- Breaking changes: none
- Out of scope: any new hostname (the data is only visible through the existing Grafana), the project's Strength Training and Shoe Wear dashboards (they need a garmin-grafana release newer than v0.5.0), historical backfill
