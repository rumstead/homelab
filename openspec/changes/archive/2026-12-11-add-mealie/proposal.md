# Change: Add Mealie for recipes, meal plans and shopping lists

## Why
The owner and his wife want one place for recipes, a meal plan and shared shopping lists that they control and can reach from their phones. Mealie is a self-hosted app for exactly that, and the tailnet already gives private access without a public hostname.

## What Changes
- New `mealie` namespace and Argo CD Application `mealie` under the app-of-apps
- Mealie `v3.31.0` (`ghcr.io/mealie-recipes/mealie:v3.31.0`) as a single-replica Deployment with the `Recreate` strategy, SQLite on a 5Gi local-path volume
- Public signup off (`ALLOW_SIGNUP=false`), `BASE_URL=https://mealie.tailb4b203.ts.net`, timezone `America/New_York`, API docs off; no SMTP and no LLM integration
- A Tailscale Ingress `mealie`, and the Mealie pod added as a backend of the ingress proxies in `egress-tailscale.yaml` on port 9000
- Egress: the Mealie pod may reach any host on TCP 80 and 443 (recipe import), nothing else beyond cluster DNS
- `AGENTS.md`: managed applications and tailnet hostnames

## Impact
- Affected specs: `mealie` (new)
- Affected code:
  - `kubernetes/argocd-apps/mealie/mealie-app.yaml`
  - `kubernetes/manifests/mealie/` (namespace, PVC, Deployment, Service, Ingress, kustomization)
  - `kubernetes/manifests/egress/egress-mealie.yaml`, `egress-tailscale.yaml`
  - `AGENTS.md`
- Breaking changes: none
- Out of scope: SMTP, OpenAI or any LLM integration, OIDC, off-box backups (they wait for the homelab backup work), a LAN hostname
