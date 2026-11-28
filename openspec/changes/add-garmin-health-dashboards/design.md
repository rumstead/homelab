## Context
[garmin-grafana](https://github.com/arpanghosh8453/garmin-grafana) polls Garmin Connect with the python [`garminconnect`](https://github.com/cyberjunky/python-garminconnect) library and writes daily and intraday health data and activities to InfluxDB, with Grafana dashboards on top. Its latest release is v0.5.0 (2026-04-20), published as `thisisarpanghosh/garmin-fetch-data:v0.5.0`, and it pins `garminconnect==0.3.2` (`pyproject.toml:10` at the tag). The project recommends InfluxDB 1.x (`compose-example.yml:1`, image `influxdb:1.11` at `:63`).

The owner already runs the [garmin MCP](https://github.com/Taxuspt/garmin_mcp) on crete. It pins the same `garminconnect==0.3.2` (`pyproject.toml:13`; the installed copy is 0.3.2) and keeps its session in `~/.garminconnect/garmin_tokens.json` with the keys `di_token`, `di_refresh_token` and `di_client_id`.

Grafana runs in `monitoring` from kube-prometheus-stack. Its sidecars load dashboards (`grafana_dashboard: "1"`) and data sources (`grafana_datasource: "1"`) from ConfigMaps and Secrets (`RESOURCE=both`) in `monitoring` only. Every namespace outside `kube-system` is under the egress default deny in `egress/baseline.yaml`.

## Goals / Non-Goals
- Goals:
  - Garmin health data in the existing Grafana, stored in InfluxDB and never in Prometheus
  - Every credential in git only as SOPS
  - Egress limited to the Garmin hosts the fetcher calls
- Non-Goals:
  - A hostname for InfluxDB or the fetcher (Grafana is the only way in)
  - Logging in to Garmin from the cluster with an email and password
  - Historical backfill (a one-off with `MANUAL_START_DATE`, outside this change)

## Decisions

### Tokens: a separate Garmin session, not the MCP's
**Format is compatible.** garmin-grafana v0.5.0 reads `TOKEN_DIR` (default `~/.garminconnect`, `garmin_fetch.py:45`) and calls `Garmin().login(TOKEN_DIR)` (`:154`). In garminconnect 0.3.2 a directory path resolves to `<dir>/garmin_tokens.json` (`client.py:1065-1075`) and `loads()` reads exactly `di_token`, `di_refresh_token` and `di_client_id` (`client.py:1077-1088`). That is the file the MCP writes (`garmin-mcp-auth` calls `garmin.client.dump(token_path)`, `auth_cli.py:175`), from the same library version.

**Sharing one refresh token is not safe.** The library refreshes the DI access token when it is within 15 minutes of expiry or after a 401 (`client.py:991`, `:1137`, and on login `__init__.py:448-453`). The refresh grant at `diauth.garmin.com` stores whatever refresh token comes back (`client.py:960`: `self.di_refresh_token = data.get("refresh_token", self.di_refresh_token)`) and rewrites the token file (`client.py:1004`). Garmin returns a new refresh token on every refresh and refuses the old one:
- [drkostas/hevy2garmin#721](https://github.com/drkostas/hevy2garmin/issues/721): "one refresh against the stored tokens returned a different `refresh_token`"; a stale stored token was refused at the next start.
- [isllabres/garmin-mcp-server#17](https://github.com/isllabres/garmin-mcp-server/issues/17): a refresh at `diauth.garmin.com` returned 200 and "the refresh token rotated".
- [jaroslawhartman/withings-sync#260](https://github.com/jaroslawhartman/withings-sync/issues/260): a stale stored token fails with `400 invalid_grant` "Invalid refresh token".
- On crete the MCP's token file was rewritten at the moment its current access token was issued; the access token lives about 23 hours, so the MCP refreshes about daily.

A copy of the MCP's file in the cluster would refresh within a day, and the MCP's next refresh would then fail (or the other way round), forcing a new login with an MFA code. So the cluster gets its own login, and nothing from `~/.garminconnect` is committed.

**Where the live tokens live.** Because the fetcher rewrites `garmin_tokens.json` on every refresh, the file must be writable and must survive restarts: a pod restart that went back to the Secret's copy would present an already rotated refresh token. The live file sits on the `garmin-tokens` PVC (100Mi, local-path) mounted at `/tokens` (`TOKEN_DIR=/tokens`). The `seed-tokens` init container copies the optional `garmin-tokens-seed` Secret onto the PVC when the PVC has no tokens or when the Secret's SHA-256 differs from the one recorded at the last copy, so re-seeding after a lost session is a git change. With no tokens anywhere the init container exits 1 with a message. The Deployment uses `strategy: Recreate`, so two fetchers never refresh the same token.

**Seed.** The cluster has its own Garmin session, created with `garmin-mcp-auth` in a directory the MCP never uses, and stored as `garmin-tokens-seed.sops.yaml`. Without stdin, a failed token login in v0.5.0 falls through to `input()` (`garmin_fetch.py:164`) and the container exits with `EOFError`; that means the session was lost and a new seed is needed (Migration Plan, steps 2 to 4).

### Fetcher
- Image `thisisarpanghosh/garmin-fetch-data:v0.5.0`, the newest tag; Renovate proposes the next release. Runs as the image's `appuser` (1000) with a read-only root filesystem, all capabilities dropped and an emptyDir `/tmp`.
- `USER_TIMEZONE=America/New_York`, so the timezone does not depend on the last activity. The other settings keep the project's defaults: a 5 minute update check and the default `FETCH_SELECTION`.
- Requests 50m / 192Mi, limits 500m / 768Mi (pandas plus FIT parsing).

### InfluxDB
- `influxdb:1.11.8`, the newest patch of the line the project documents, with `tsi1` indexing, HTTP auth on, usage reporting off and the `_internal` self-monitoring store off.
- The image's init script creates `GarminStats` and the users on the first start with an empty volume: `admin`, `garmin` (all privileges on `GarminStats`; the fetcher both writes and reads its last sync time) and `grafana` (read only). The three passwords are random (48 hex characters), generated straight into `garmin-influxdb.sops.yaml`.
- 5Gi local-path PVC, the size the project's Helm chart suggests (`k8s/values.yaml:58`); years of daily data plus GPS points of activities fit well inside it.
- Runs as the image's `influxdb` user (1500) with a read-only root filesystem and an emptyDir `/tmp`. Requests 50m / 192Mi, limits 1 CPU / 1Gi.

### Grafana
- Data source `Garmin-InfluxDB` (uid `garmin_influxdb`, InfluxQL, user `grafana`, database `GarminStats`, not default) provisioned from the Secret `grafana-datasource-garmin` in `monitoring`, labelled `grafana_datasource: "1"` and encrypted as `monitoring/sops/grafana-datasource-garmin.sops.yaml`. The password exists only in that Secret and in `garmin-influxdb`.
- Dashboard ConfigMap `grafana-dashboard-garmin` from the v0.5.0 `Garmin-Grafana-Dashboard.json`. The `${DS_GARMIN_STATS}` import input is replaced with the uid `garmin_influxdb`, `__inputs`/`__requires` are removed and the `TimeZone` variable defaults to `America/New_York`. It is about 400KB, over the 256KB annotation limit of client-side apply; the kube-prometheus-stack Application that syncs `kubernetes/manifests/monitoring` uses `ServerSideApply=true`, so this is fine there.
- Two panels ("Hourly walk heatmap", "Sleep Regularity") use the `marcusolsson-hourly-heatmap-panel` plugin (2.0.1, signed). It is installed once on Grafana's volume (`/var/lib/grafana/plugins`), downloaded on crete and checked against the sha256 grafana.com publishes, so Grafana itself never downloads plugins and its egress stays closed. It survives restarts and upgrades; if Grafana's volume is lost, copy it in again the same way.

### Egress
- `egress-garmin.yaml`: pods labelled `app: garmin-fetch` reach `connectapi.garmin.com` and `diauth.garmin.com` on 443 and `app: influxdb` on 8086. With stored tokens, garminconnect 0.3.2 sends every API call to `connectapi` (`client.py:157`, `:1093-1095`, `:1140`) and refreshes at `diauth` (`client.py:110`). The SSO hosts are only for an email and password login, which the cluster does not do. InfluxDB gets nothing beyond the baseline's DNS.
- `egress-monitoring.yaml`: Grafana reaches `app: influxdb` in `garmin` on 8086.

### Namespace
`garmin` enforces Pod Security `baseline` and audits and warns at `restricted`; both pods meet `restricted` (a server-side dry run reports no warnings).

## Risks / Trade-offs
- The Garmin session is lost (the PVC is deleted, a refresh fails, or Garmin revokes it) → the fetcher crash-loops with `EOFError` after the token login fails; seed a new login with the steps below. Data already in InfluxDB is untouched, and the fetcher back-fills from the last stored point when it runs again.
- A new Garmin login could end other sessions → not observed for the DI tokens garminconnect uses; if the MCP stops working after the owner's login, run `garmin-mcp-auth` again for the MCP's own directory.
- Garmin changes its private API or login flow → upstream releases follow; Renovate proposes the new tag.
- Health data is sensitive → it stays inside the cluster, readable only through Grafana's existing login, and InfluxDB has no route or ingress.

## Migration Plan
1. Merge this change. Argo CD creates `garmin`, InfluxDB with an empty database, the data source and the dashboard. The fetcher stays at 0 replicas.
2. On crete, create a Garmin session that only the cluster uses, in a new directory (email, password and the MFA code; never point the MCP at this directory):
   ```sh
   dir=$(mktemp -d)
   GARMINTOKENS_BASE64="$dir/garmin_tokens.b64" \
     uvx --from git+https://github.com/Taxuspt/garmin_mcp garmin-mcp-auth --token-path "$dir"
   ```
3. From the repo root, encrypt it as the seed Secret and remove the plaintext:
   ```sh
   jq -n --rawfile t "$dir/garmin_tokens.json" \
     '{apiVersion: "v1", kind: "Secret", type: "Opaque",
       metadata: {name: "garmin-tokens-seed", namespace: "garmin"},
       stringData: {"garmin_tokens.json": $t}}' \
     | sops encrypt --filename-override kubernetes/manifests/garmin/garmin-tokens-seed.sops.yaml \
         --input-type json --output-type yaml /dev/stdin \
     > kubernetes/manifests/garmin/garmin-tokens-seed.sops.yaml
   rm -rf "$dir"
   ```
4. Add `./garmin-tokens-seed.sops.yaml` to `kubernetes/manifests/garmin/ksops-generator.yaml`, set `replicas: 1` in `fetch.yaml`, and merge.
5. Check: `seed-tokens` logs the copy, the fetcher logs "Login to Garmin Connect successful using stored session tokens", and the Garmin Stats dashboard shows the last 7 days.
6. Rollback: delete the Application. The PVCs use the `Retain` reclaim policy, so the data stays on the node until removed by hand.

## Open Questions
- Should Grafana be allowed to download the hourly heatmap plugin (`storage.googleapis.com` on 443), or should the two panels that use it be dropped from the dashboard?
- Backfill history from Garmin with a one-off `MANUAL_START_DATE` run once the fetcher is up?
