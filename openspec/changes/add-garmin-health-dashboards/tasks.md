## 1. Research
- [x] 1.1 Confirm garmin-grafana v0.5.0 loads the `garmin_tokens.json` format the garmin MCP writes (both pin garminconnect 0.3.2)
- [x] 1.2 Confirm whether a token refresh rotates `di_refresh_token` (it does; see design.md)

## 2. Manifests
- [x] 2.1 Add `kubernetes/manifests/garmin/namespace.yaml` with Pod Security labels
- [x] 2.2 Add `influxdb.yaml` (PVC, Deployment, Service) and `garmin-influxdb.sops.yaml` with random passwords
- [x] 2.3 Add `fetch.yaml` (token PVC, seed script, Deployment at `replicas: 0`)
- [x] 2.4 Add `ksops-generator.yaml` and `kustomization.yaml`
- [x] 2.5 Add `kubernetes/argocd-apps/garmin/garmin-app.yaml`
- [x] 2.6 Add `monitoring/sops/grafana-datasource-garmin.sops.yaml` and list it in the monitoring KSOPS generator
- [x] 2.7 Add `monitoring/dashboard-garmin.yaml` from the v0.5.0 dashboard
- [x] 2.8 Add `egress/egress-garmin.yaml` and Grafana's InfluxDB egress in `egress-monitoring.yaml`
- [x] 2.9 Update `AGENTS.md` managed applications
- [x] 2.10 Server-side dry run of every non-SOPS manifest and yamllint

## 3. Rollout
- [ ] 3.1 Argo CD `garmin` is Synced and Healthy; InfluxDB is Ready and Grafana lists the `Garmin-InfluxDB` data source
- [x] 3.2 The owner creates a separate Garmin login and commits `garmin-tokens-seed.sops.yaml` (design.md, Migration Plan)
- [x] 3.3 Add the seed to `ksops-generator.yaml` and set the fetcher to `replicas: 1`
- [ ] 3.4 The fetcher logs a stored-token login and the Garmin Stats dashboard shows data
- [ ] 3.5 After the fetcher's first token refresh (about a day), the fetcher and the host's garmin MCP both still work
- [ ] 3.6 Hubble shows no dropped egress from `garmin` and none from Grafana to InfluxDB
