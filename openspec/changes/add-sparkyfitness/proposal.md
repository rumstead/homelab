# Change: Add SparkyFitness for calorie tracking, with Claude logging food

## Why
The owner wants free calorie tracking with barcode scanning and food lookup, where a photo or a short message to Claude becomes a diary entry. MyFitnessPal double counts workouts that reach it through both Garmin and Apple Health. SparkyFitness is self-hosted, has an iPhone app, syncs with Garmin and Apple Health, and has an MCP server that can write to the diary.

## What Changes
- New `sparkyfitness` namespace and Argo CD Application under the app-of-apps: PostgreSQL, the SparkyFitness server, its frontend and its Garmin service, all pinned
- A Tailscale Ingress `fitness` (`https://fitness.tailb4b203.ts.net`), tailnet only
- Garmin is the only source of calories burned (Device Projection mode); Apple Health supplies weight and body fat and receives logged food
- Claude Code on crete uses the SparkyFitness MCP server with an API key of the owner's account
- A daily encrypted backup of the database and uploads to a private Backblaze B2 bucket, with an alert when it goes stale and a restore test
- Egress allowlists for the namespace, and the frontend as a backend of the Tailscale ingress proxies
- Renovate keeps the three SparkyFitness images in one PR of their own
- `AGENTS.md`: managed applications and tailnet hostnames

## Impact
- Affected specs: `sparkyfitness` (new)
- Affected code:
  - `kubernetes/argocd-apps/sparkyfitness/sparkyfitness-app.yaml`
  - `kubernetes/manifests/sparkyfitness/`
  - `kubernetes/manifests/egress/egress-sparkyfitness.yaml`, `egress-tailscale.yaml`
  - `kubernetes/manifests/monitoring/` (backup alert)
  - the Renovate config, `AGENTS.md`
- Breaking changes: none
- Needs from the owner: a Backblaze B2 bucket and application key, a SparkyFitness account, a Garmin login in the app, a free USDA API key, and the iPhone app settings
- Out of scope: public access (Funnel stays off), the claude.ai connector, the Hevy integration, SparkyFitness's own AI chat, food data in Grafana, backups of other namespaces
