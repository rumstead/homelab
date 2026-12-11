## 1. Research
- [x] 1.1 Confirm the latest release (v3.31.0), its data directory, user id, environment variables and writable paths
- [x] 1.2 Confirm how the initial admin is created and whether it can be set through the environment (it cannot)
- [x] 1.3 Find what Mealie contacts besides recipe sites, and whether it has scheduled backups

## 2. Manifests
- [x] 2.1 Add `kubernetes/manifests/mealie/namespace.yaml` with Pod Security labels
- [x] 2.2 Add `mealie.yaml` (PVC, Deployment, Service) and `ingress.yaml`
- [x] 2.3 Add `kustomization.yaml`
- [x] 2.4 Add `kubernetes/argocd-apps/mealie/mealie-app.yaml`
- [x] 2.5 Add `egress/egress-mealie.yaml` and the Mealie backend in `egress-tailscale.yaml`
- [x] 2.6 Update `AGENTS.md` managed applications and tailnet hostnames
- [x] 2.7 Server-side dry run of every manifest and yamllint

## 3. Rollout
- [x] 3.1 Argo CD `mealie` is Synced and Healthy and the pod is Ready on the read-only root filesystem
- [x] 3.2 `https://mealie.tailb4b203.ts.net` loads from a tailnet device
- [x] 3.3 The owner logs in with the default admin and changes its email and password immediately, then creates his wife's user (the owner's wife shares his account instead of a second user)
- [x] 3.4 A pasted recipe URL imports; Hubble shows no dropped egress from `mealie` other than non-80/443 attempts
