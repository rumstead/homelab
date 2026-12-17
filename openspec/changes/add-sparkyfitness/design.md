## Context
[SparkyFitness](https://github.com/CodeWithCJ/SparkyFitness) v1.13.2 (2026-11-30) is a calorie and fitness tracker under a non-commercial license that allows personal use. The cluster has one worker, local-path storage and a default deny on egress. Claude Code runs on crete, which reaches tailnet Ingresses, and the owner uses that session from their phone.

Garmin Connect is already polled by the `garmin-fetch` Deployment and the garmin MCP on crete. Hevy writes workouts to Apple Health.

## Goals / Non-Goals
- Goals:
  - Log food by barcode, by search, or by sending Claude a photo or a message
  - Count each day's burned calories once
  - Keep the app and its data on the tailnet, with an encrypted copy off the box. Photos and messages sent to Claude go through Anthropic, and food searches go to Open Food Facts and USDA
- Non-Goals:
  - Reaching SparkyFitness from the internet or from the regular Claude app
  - Replacing Hevy or the Garmin dashboards

## Decisions

### Approach
| Option | Trade-off |
|---|---|
| **SparkyFitness, tailnet only (chosen)** | Has every feature asked for; costs a database and three services to run |
| SparkyFitness on a public address | Works from any Claude chat; puts health data behind a login page on the internet and breaks the tailnet-only rule |
| A custom app | Fits exactly; needs a native iPhone app to reach Apple Health |

### Manifests
Plain manifests like the other apps. The project's Helm chart is community-provided and its maintainers do not run it, but its security contexts and probes are the reference for these.

| Workload | Image | User | Port | Requests | Limits |
|---|---|---|---|---|---|
| `sparkyfitness-db` | `postgres:18.7-alpine` | 70 | 5432 | 50m / 256Mi | 1 / 1Gi |
| `sparkyfitness-server` | `codewithcj/sparkyfitness_server:v1.13.2` | 1000 | 3010 | 200m / 256Mi | 1 / 1Gi |
| `sparkyfitness-frontend` | `codewithcj/sparkyfitness:v1.13.2` | 101 | 8080 | 50m / 64Mi | 500m / 256Mi |
| `sparkyfitness-garmin` | `codewithcj/sparkyfitness_garmin:v1.13.2` | 1 | 8000 | 100m / 128Mi | 500m / 512Mi |

- One replica each. The database and server use `Recreate` because their volumes are ReadWriteOnce.
- Volumes: 5Gi for the database, 2Gi for uploads.
- Read-only root filesystems with emptyDirs for the paths each image writes.
- The server runs forward-only database migrations at startup, so the three app images move together and an upgrade follows a fresh backup. Renovate opens the PR only when all three have the new version (`minimumGroupSize: 3`). PostgreSQL majors need a dump and restore, so Renovate does not propose them.

### Access
- The Ingress points at the frontend, whose nginx passes `/api` and `/mcp` to the server. `SPARKY_FITNESS_FRONTEND_URL` is the `ts.net` address and `SPARKY_FITNESS_TRUSTED_PROXY_HOPS=2` (the Tailscale proxy and nginx).
- The owner registers one account, which becomes the admin, and signup is then turned off in git.
- The phone needs Tailscale connected to log food.

### Calories burned
Device Projection takes one device total per day as the day's expenditure and never adds workouts to it. Garmin sends that total (resting plus active); Apple Health totals are ignored. The diary shows it as **Projected TDEE** with the source **Device total calories**, and the calories left come from it. The separate **burned** figure is SparkyFitness's own sum and can differ.

On the current day the total so far is scaled up to a full day, so a morning workout inflates the budget until evening: 400 kcal burned at 7:00 can read about 3000 at 9:00 on a day that ends near 2600. Completed days use Garmin's total as it is.

When the Garmin total is missing or implausible, SparkyFitness estimates from resting burn plus active calories, and that figure does add Garmin and Apple Health active calories together. So the iPhone app must not send activity:

| Source | Setting |
|---|---|
| Garmin | Connected, hourly sync |
| Apple Health, read | Weight and body fat on; workouts, active energy, total calories and steps off |
| Apple Health, write | Nutrition on; everything else off |
| Hevy | Not connected to SparkyFitness |

- The Garmin total covers lifting only while the watch is worn.
- The hourly sync covers today and the three days before. After a longer outage, a manual sync covers seven days.
- Garmin sync also imports foods from Garmin's own food log, with no setting found to turn that off. Food is logged in SparkyFitness only.

### Garmin session
The owner signs in to Garmin once in the SparkyFitness UI, with an MFA code if asked. SparkyFitness stores the tokens encrypted in its database, not the password. This is its own session, because Garmin replaces the refresh token on every refresh.

### Claude
- The MCP server is added to Claude Code on crete at user scope with an API key from the owner's account. The key lives in `~/.claude.json`, never in git.
- The key can do whatever the owner can, admin routes included. It is usable only from the tailnet, and the MCP tools expose no admin functions while the developer tools stay off.
- Claude reads labels, barcodes and plates itself. It uses a food database match when there is one, the label next, and an estimate last. It logs the entry, then replies with the food, amount and calories, and says when a figure is an estimate. A wrong entry is fixed by telling it.

### Backups
A daily CronJob copies the database and uploads to a private Backblaze B2 bucket through its S3-compatible API:

1. `postgres:18.7-alpine` runs `pg_dump` into an emptyDir.
2. `restic/restic:0.20.0` encrypts the dump and uploads, sends what changed, and checks the repository.

| Option | Trade-off |
|---|---|
| **Backblaze B2 (chosen)** | 10 GB free, no payment method needed to sign up |
| Cloudflare R2 | 10 GB free; enabling it goes through a checkout |
| Private GitHub repo | No new account; files are capped at 100 MiB |
| Google Drive | Existing account; the rclone client is being retired and the quota has already run out once |
| Amazon Prime | Amazon Photos keeps photos and videos, with no place for a database dump |

- Restic keeps 7 daily, 4 weekly and 6 monthly snapshots and stores unchanged data once.
- The bucket's lifecycle setting is **Keep only the last version of the file**. B2 otherwise keeps the files restic deletes, hidden, and they count toward the 10 GB.
- The application key is limited to this bucket with **Read and Write**. It is in `sparkyfitness-backup.sops.yaml` with the repository address and the restic password.
- A restore needs this git repo, the age key and the bucket. The age key has to exist somewhere other than crete.
- To restore into an empty database, create the `sparky_app` role, load the dump with `psql`, copy the uploads back, then start the server.
- One alert fires when the last successful run is older than 36 hours, or when there has been none 36 hours after the CronJob was created. With the whole homelab down it cannot email, and the missing Monday report is the signal.

### Egress
| Workload | Allowed |
|---|---|
| Server | Database, Garmin service, `world.openfoodfacts.org`, `search.openfoodfacts.org`, `api.nal.usda.gov`, `raw.githubusercontent.com` |
| Frontend | Server |
| Garmin service | `sso.garmin.com`, `connect.garmin.com`, `connectapi.garmin.com`, `diauth.garmin.com` |
| Backup job | Database, `s3.*.backblazeb2.com` |
| Database | None |

`raw.githubusercontent.com` serves the project's announcements and the exercise library. The GitHub release check is turned off in the admin settings, since Renovate covers updates.

## Risks / Trade-offs
- Garmin sync uses an unofficial login, and the project's compose file calls it a work in progress → burned calories are compared with Garmin Connect in the first days.
- A third client polls Garmin and could trigger rate limits → hourly sync; check that `garmin-fetch` keeps working.
- crete or Tailscale being down stops logging → accepted for a personal app.
- An entry corrected after its day has left the phone's sync window (up to seven days) keeps its old copy in Apple Health → the app's **Remove from Apple Health** clears a date range.
- Photo estimates of plates can be well off → Claude marks them as estimates and asks for a weight when it matters.
- The project changes quickly and its migrations are one-way → pinned images, its own Renovate PR, a backup before each upgrade.

## Migration Plan
1. Deploy with signup open, reachable from the tailnet only. Create the account, then turn signup off.
2. Turn on backups and pass the restore test.
3. Connect Garmin, set Device Projection, and set up the iPhone app.
4. Connect Claude and log a test food.
5. Switch over: disconnect MyFitnessPal from Garmin and Apple Health, turn on the nutrition write, and log food only in SparkyFitness. The MyFitnessPal account stays, so switching back means reconnecting it.

Back to MyFitnessPal:
1. Use **Remove from Apple Health** in the app, then reconnect MyFitnessPal.
2. Remove the Application and its manifests from git, delete the `sparkyfitness` namespace, delete the B2 application key and the SparkyFitness API key, and disconnect Garmin. The volumes use the `Retain` policy and stay on the node until removed by hand.
3. Keep the bucket until the data is no longer wanted.

A failed upgrade: set the previous image versions in git and restore the archive taken before the upgrade, because the migrated database does not go back on its own.
