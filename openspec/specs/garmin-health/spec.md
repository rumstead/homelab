# garmin-health Specification

## Purpose
Keeps the owner's Garmin health data in the cluster and shows it in Grafana, using a Garmin session of the cluster's own.

## Requirements

### Requirement: Garmin Data Store
The cluster SHALL store Garmin health data in an Argo CD managed InfluxDB 1.x Deployment in the `garmin` namespace, on a local-path PersistentVolumeClaim, with HTTP authentication enabled. Garmin data SHALL NOT be written to Prometheus.

#### Scenario: First start
- **WHEN** InfluxDB starts with an empty volume
- **THEN** it SHALL create the `GarminStats` database, an admin user, a `garmin` user with all privileges on `GarminStats` and a `grafana` user with read access only

#### Scenario: Restart
- **WHEN** the InfluxDB pod is replaced
- **THEN** the data written before SHALL still be there

### Requirement: Garmin Fetcher
The cluster SHALL run garmin-grafana's fetcher from a pinned version tag as a Deployment of at most one replica with the `Recreate` strategy, logging in to Garmin Connect only with stored tokens and writing to InfluxDB as the `garmin` user.

#### Scenario: Tokens present
- **WHEN** the fetcher starts and the token volume holds a valid session
- **THEN** it SHALL log in without an email, password or MFA code and write new data to `GarminStats`

#### Scenario: No tokens
- **WHEN** neither the token volume nor the `garmin-tokens-seed` Secret holds tokens
- **THEN** the `seed-tokens` init container SHALL exit non-zero with a message and the fetcher SHALL NOT start

### Requirement: Dedicated Garmin Session
The fetcher SHALL use a Garmin session created for the cluster alone. Tokens of any other client, including the garmin MCP on the host, SHALL NOT be copied into the cluster, because Garmin replaces the refresh token on every refresh.

#### Scenario: Token refresh
- **WHEN** the fetcher refreshes its access token
- **THEN** the rotated tokens SHALL be written to the `garmin-tokens` volume and used after the next restart
- **AND** the host's garmin MCP session SHALL keep working

#### Scenario: Re-seed
- **WHEN** the content of the `garmin-tokens-seed` Secret changes
- **THEN** the next fetcher start SHALL replace the tokens on the volume with the Secret's

### Requirement: Garmin Credentials at Rest
The InfluxDB passwords, the Grafana data source and the Garmin token seed SHALL be stored in git only as SOPS-encrypted `*.sops.yaml` files rendered by KSOPS.

#### Scenario: Committed secrets
- **WHEN** the manifests are committed
- **THEN** every value under `data` or `stringData` in those files SHALL be an `ENC[...]` value

### Requirement: Garmin Dashboards in Grafana
Grafana SHALL read Garmin data through an InfluxDB data source with uid `garmin_influxdb`, provisioned by the datasource sidecar from a labelled Secret in `monitoring` and authenticated as the read-only `grafana` user, and SHALL load garmin-grafana's dashboard from a labelled ConfigMap in `monitoring`.

#### Scenario: Dashboard loads
- **WHEN** a signed-in user opens the Garmin Stats dashboard
- **THEN** its panels SHALL query `GarminStats` through `garmin_influxdb`

#### Scenario: Write attempt from Grafana
- **WHEN** a query through `garmin_influxdb` tries to write or drop data
- **THEN** InfluxDB SHALL refuse it

### Requirement: Garmin Egress
Pods in `garmin` SHALL have egress only to what they need: the fetcher to `connectapi.garmin.com` and `diauth.garmin.com` on TCP 443 and to InfluxDB on TCP 8086, and InfluxDB to nothing beyond cluster DNS. Grafana SHALL reach InfluxDB in `garmin` on TCP 8086.

#### Scenario: Fetcher calls another host
- **WHEN** the fetcher connects to any host other than the two Garmin hosts, InfluxDB and cluster DNS
- **THEN** the connection SHALL be dropped

#### Scenario: InfluxDB outbound
- **WHEN** InfluxDB opens any connection other than a DNS query
- **THEN** the connection SHALL be dropped

### Requirement: Garmin Pod Hardening
The `garmin` namespace SHALL enforce Pod Security `baseline` and warn at `restricted`. Every container SHALL run as a non-root user with a read-only root filesystem, no privilege escalation, all capabilities dropped, and CPU and memory requests and limits.

#### Scenario: Server-side dry run
- **WHEN** the Deployments are dry-run against the API server
- **THEN** no Pod Security `restricted` warning SHALL be reported
