## Context
[Mealie](https://github.com/mealie-recipes/mealie) is a recipe manager with meal planning and shared shopping lists. Its latest release is v3.31.0 (2026-11-13), published as `ghcr.io/mealie-recipes/mealie:v3.31.0`. It stores everything under `/app/data` (SQLite database, recipe images, backups) and listens on 9000. The users are the owner and his wife. Every namespace outside `kube-system` is under the egress default deny in `egress/baseline.yaml`.

## Goals / Non-Goals
- Goals:
  - Recipes, a meal plan and shopping lists for two users, reachable from their devices over the tailnet only
  - No public signup and no password in git
  - Egress no wider than recipe import needs
- Non-Goals:
  - Email, LLM or OIDC integrations
  - Off-box backups
  - A LAN hostname or Gateway route

## Decisions

### Image and runtime
- `ghcr.io/mealie-recipes/mealie:v3.31.0`, pinned by tag; Renovate proposes the next release.
- The image's `abc` user is uid/gid 911. The entrypoint (`docker/entry.sh`) only runs `usermod` and `chown` when it starts as root, so the pod starts as 911 directly with `runAsNonRoot`, `fsGroup: 911`, all capabilities dropped and no privilege escalation.
- Read-only root filesystem works: the image sets `PYTHONDONTWRITEBYTECODE=1`, the app writes under `DATA_DIR` (`/app/data`, the PVC) and creates staging directories with `tempfile` (backup import and export), so `/tmp` is an emptyDir. The NLTK data used by the ingredient parser is read-only in `/nltk_data`.
- Requests 50m / 256Mi, limits 1 CPU / 1Gi. Probes use `/api/app/about`, the path of the image's own healthcheck.
- One replica with `Recreate`: SQLite on a ReadWriteOnce volume cannot be shared by two pods.

### Storage
SQLite (the default `DB_ENGINE`) on a 5Gi local-path PVC. A household's recipes, images and backup archives are small.

### Settings
- `ALLOW_SIGNUP=false` (also Mealie's default) so only users an admin creates can sign in.
- `BASE_URL=https://mealie.tailb4b203.ts.net`, the address the Tailscale Ingress serves; `TZ=America/New_York`.
- `API_DOCS=false` removes the interactive API documentation pages.
- No `SMTP_*` and no `OPENAI_*` variables, so email, password reset by email and LLM features stay off.

### Initial admin
Mealie seeds `changeme@example.com` with the password `MyPassword` on the first start with an empty database. The values are internal constants (`_DEFAULT_EMAIL` and `_DEFAULT_PASSWORD` in `core/settings/settings.py`, marked as not for end users to set), so no environment variable or Secret can replace them and the repo holds no password. The owner logs in once and changes the email and password immediately (Migration Plan). Until then the instance is reachable only from the tailnet, and `SECURITY_MAX_LOGIN_ATTEMPTS` locks an account after 5 bad passwords.

### Access
A Tailscale Ingress `mealie` (hostname `mealie`, so `mealie.tailb4b203.ts.net`) in front of the Service on port 80, which targets container port 9000. The ingress proxies open their own connections to the backend pod, so `egress-tailscale.yaml` lists Mealie on 9000.

### Egress trade-off
Importing a recipe from a URL makes the pod fetch an arbitrary website the user pastes, so a fixed FQDN allowlist is not possible. The Mealie pod may reach `world` on TCP 80 and 443 and nothing else; the baseline still provides DNS. Mealie is the one app whose job is fetching arbitrary URLs.
- It is reachable only from the tailnet, by two known users, with signup off.
- Mealie's scraper itself refuses requests that resolve to private or internal addresses (`HTTP_ALLOW_LIST` and `HTTP_DISALLOW_LIST` adjust that; neither is set).
- The pod stays visible to Hubble, Suricata and the egress metrics and alerts, so unexpected destinations still show up.
- Nothing else is allowed: no other ports, no cluster services, no LAN.

### Phone-home
The only non-recipe request Mealie makes is the release check: the admin About page calls `https://api.github.com/repos/mealie-recipes/mealie/releases/latest` (`core/release_checker.py`, cached until Mealie restarts). It has no environment switch; it covers itself under the 443 rule and sends nothing about the install. Mealie has no telemetry or analytics calls (`services/analytics` only computes counts for the admin page).

### Backups
Mealie v3.31.0 has no scheduled backup; backups are created and restored by hand from the admin page (Backups) and are written to `/app/data/backups` on the same volume. Nothing is scheduled by this change. A backup archive therefore protects against an app-level mistake (a bad import, a deleted recipe), not against loss of the disk or the PVC. Off-box copies wait for the homelab backup work.

### Namespace
`mealie` enforces Pod Security `baseline` and audits and warns at `restricted`; the pod meets `restricted`.

## Risks / Trade-offs
- Open egress on 80 and 443 lets a compromised Mealie reach any website → tailnet-only access, two users, Hubble and Suricata visibility; accepted for this app only.
- The default admin exists until the owner changes it → tailnet-only access and login lockout; the PR and Migration Plan call it out.
- The read-only root filesystem is untested against a live pod until the first rollout; if Mealie needs another writable path, it fails at startup or on a specific feature and gets an emptyDir.
- Data lives on one local-path volume with the `Retain` policy and no off-box copy → export from the admin page before risky changes.

## Migration Plan
1. Merge this change. Argo CD creates `mealie`, the volume, the pod and the Tailscale device `mealie`.
2. On a tailnet device open `https://mealie.tailb4b203.ts.net` and log in with Mealie's documented default admin (`changeme@example.com`, `MyPassword`).
3. Immediately change the email and password (user profile), then create the second user under Admin, Users.
4. Rollback: delete the Application. The PVC uses the `Retain` reclaim policy, so the data stays on the node until removed by hand.

## Open Questions
- Should Mealie later use the host's off-box backup target once the homelab backup work lands?
