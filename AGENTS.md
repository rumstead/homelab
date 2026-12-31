<!-- OPENSPEC:START -->
# OpenSpec Instructions

These instructions are for AI assistants working in this project.

Always open `@/openspec/AGENTS.md` when the request:
- Mentions planning or proposals (words like proposal, spec, change, plan)
- Introduces new capabilities, breaking changes, architecture shifts, or big performance/security work
- Sounds ambiguous and you need the authoritative spec before coding

Use `@/openspec/AGENTS.md` to learn:
- How to create and apply change proposals
- Spec format and conventions
- Project structure and guidelines

Keep this managed block so 'openspec update' can refresh the instructions.

<!-- OPENSPEC:END -->

# Agent Operating Reference

Use this file as the operational context for repository changes.

## Scope and intent

- This repository manages a Talos-based Kubernetes homelab on an Ubuntu host.
- Infrastructure and workloads are managed through Argo CD GitOps.
- Prefer updating manifests and automation scripts over ad-hoc manual instructions.

## Environment baseline

- Host: Lenovo ThinkCentre M70q Gen 3 Tiny (hostname `crete`)
- CPU: Intel Core i7-12700T (12C/20T)
- Memory: 32GB DDR4
- Storage: 512GB NVMe SSD
- NIC: Intel I219-LM (`eno2`)
- Host OS: Ubuntu Server 26.04 (`sudo` is sudo-rs)

### Cluster topology

- Talos VM names:
  - `talos-controlplane`
  - `talos-worker`
- Node roles: 1 control plane, 1 worker

## Key provisioning and bootstrap paths

Run every playbook from the repo root (`ansible.cfg` lives there). Each role is idempotent and tagged with its name; `--check --diff` previews a role against the live host.

- Host, VMs and cluster bootstrap: [ansible/site.yml](ansible/site.yml)
  - Host roles: `base` (apt repos, packages, snaps, cluster CLIs), `ubuntu_pro` (attaches with the token in `ansible/secrets.sops.yaml`, enables ESM and Livepatch), `ssh` (key-only logins, no root, sshd running from boot), `crash_recovery` (kdump, the chipset watchdog on AMD or Intel, lockup panics, AMD reset-reason logging), `exporters`, `tailscale_exit_node` (Tailscale from the official apt repo, persistent IPv4/IPv6 forwarding, advertises crete as an exit node once the owner has logged in with `sudo tailscale up --advertise-exit-node` and approved it in the admin console; no auth key; rejects QUIC from exit node clients to Apple so they use TCP; a minutely timer exports crete's tailnet state for `TailscaleHostOffline`), `auto_updates` (daily non-interactive apt and snap updates that keep locally changed config files, Sunday 09:00 UTC reboot when an update needs one), `host_scanning` (daily Trivy over local binaries, weekly Lynis, hourly update health), `host_ids` (Suricata on the host NIC in IDS mode, rule updates, first-seen names), `desktop`, `network` (`br0` netplan, never applied live), `libvirt` (libvirt-guests, persistent disks, Talos VMs created only when missing)
  - Cluster roles: `talos_config` (generates machine configs from the secrets bundle, fails on drift unless `-e talos_config_apply=true`), `cluster_bootstrap` (tag `cluster`), `apps_bootstrap` (tag `apps`: Cilium and Argo CD on a fresh cluster)
- Talos/Kubernetes in-place upgrade: [ansible/upgrade.yml](ansible/upgrade.yml) (`-e plan_only=true` previews)
- Pinned versions, IPs, MACs and VM sizes: [ansible/group_vars/all.yml](ansible/group_vars/all.yml)
- Talos secrets bundle (sops) and machine config patch: [talos/secrets.sops.yaml](talos/secrets.sops.yaml), [talos/patches/common.yaml](talos/patches/common.yaml). The `talos_config` role decrypts it and generates the machine configs on tmpfs (`$XDG_RUNTIME_DIR/talos-<cluster>`) on every run; they are never written to the repo.
- Prometheus cleanup helper: [scripts/cleanup-prometheus.sh](scripts/cleanup-prometheus.sh)

## Canonical configuration values

### Versions

- Talos, Kubernetes and host CLIs: [ansible/group_vars/all.yml](ansible/group_vars/all.yml)
- Workload images and charts: the manifests and Argo CD apps under [kubernetes](kubernetes)

### Network and node identity

- Bridge name: `br0`
- Host NIC: found by the `network` role (the only wired PCI Ethernet NIC); `host_nic` in `ansible/group_vars/all.yml` overrides it
- Control plane IP: `192.168.1.245`
- Worker IP: `192.168.1.222`
- Gateway IP: `192.168.1.1`
- Domain: `acemagic.lab`

### VM resources

- Control plane: 2 vCPU, 6144 MiB RAM, 10GB primary disk + 50GB persistent disk
- Worker: 6 vCPU, 10240 MiB RAM, 150GB primary disk + 100GB persistent disk
- Persistent host path default: `/mnt/persistent`
- Persistent guest path default: `/var/lib/persistent`

### Talos machine patch behavior

- Install disk: `/dev/vda`
- Secondary disk: `/dev/vdb`
- Secondary disk mount path: `/var/lib/persistent`
- CNI is disabled in Talos machine config (`none`) to allow Cilium installation
- kube-proxy is disabled (`cluster.proxy.disabled: true`); Cilium runs with `kubeProxyReplacement: true`

## GitOps layout

- App-of-apps root: [kubernetes/argocd-apps/argocd/app-of-apps.yaml](kubernetes/argocd-apps/argocd/app-of-apps.yaml)
- Argo CD app definitions: [kubernetes/argocd-apps](kubernetes/argocd-apps)
- Workload/platform manifests: [kubernetes/manifests](kubernetes/manifests)
- Argo CD bootstrap overlay: [bootstrap/argocd](bootstrap/argocd)

### Managed Argo CD applications

- `argocd`
- `app-of-apps`
- `cilium`
- `cilium-l2-config`
- `gateway-api`
- `homelab-gateway`
- `cert-manager`
- `cert-manager-config`
- `metrics-server`
- `local-path-provisioner`
- `external-dns`
- `adguard-home`
- `egress` (egress allowlists; see [kubernetes/manifests/egress](kubernetes/manifests/egress))
- `trivy-operator`
- `kube-prometheus-stack`
- `golf-etl`
- `lifting-data`
- `garmin` (Garmin health data in InfluxDB, shown in Grafana; see [kubernetes/manifests/garmin](kubernetes/manifests/garmin))
- `mealie` (recipes, meal plans and shopping lists on SQLite, tailnet only; see [kubernetes/manifests/mealie](kubernetes/manifests/mealie))
- `sparkyfitness` (calorie tracker on PostgreSQL, tailnet only, daily encrypted backup to Backblaze B2; see [kubernetes/manifests/sparkyfitness](kubernetes/manifests/sparkyfitness))
- `tailscale-operator`

## Networking and ingress details

- Gateway object: [kubernetes/manifests/gateway/homelab-gateway.yaml](kubernetes/manifests/gateway/homelab-gateway.yaml)
  - HTTP listener on `80`
  - TLS passthrough listener on `443`
- Cilium L2/LB policy: [kubernetes/manifests/cilium/l2-config.yaml](kubernetes/manifests/cilium/l2-config.yaml)
  - `loadBalancerIPs: true`
  - `externalIPs: true`
  - LB pool range: `192.168.1.246`-`192.168.1.254` (excludes control plane node IP `192.168.1.245`)

## TLS, DNS, and endpoints

- CA and issuers: [kubernetes/manifests/cert-manager/self-signed-ca.yaml](kubernetes/manifests/cert-manager/self-signed-ca.yaml)
- Gateway wildcard certificate: [kubernetes/manifests/cert-manager/gateway-cert.yaml](kubernetes/manifests/cert-manager/gateway-cert.yaml)
- Argo CD certificate: [kubernetes/manifests/cert-manager/argocd-cert.yaml](kubernetes/manifests/cert-manager/argocd-cert.yaml)
- Exposed hostnames:
  - `argocd.acemagic.lab`
  - `grafana.acemagic.lab`
  - `adguard.acemagic.lab`
  - `hubble.acemagic.lab` (Hubble UI, no auth)
- Tailnet hostnames (Tailscale Ingress, tailnet devices only):
  - `argocd.tailb4b203.ts.net`
  - `grafana.tailb4b203.ts.net`
  - `lifts.tailb4b203.ts.net`
  - `golf-upload.tailb4b203.ts.net`
  - `adguard.tailb4b203.ts.net`
  - `mealie.tailb4b203.ts.net`
  - `fitness.tailb4b203.ts.net` (SparkyFitness)
  - `hubble.tailb4b203.ts.net` (Hubble UI, no auth)

## Secrets (SOPS)

- Never commit plaintext Secrets. Encrypt them as `*.sops.yaml` with `sops encrypt -i <file>`; rules live in [.sops.yaml](.sops.yaml) (age; Kubernetes files encrypt `data`/`stringData` only, `talos/*.sops.yaml` and `ansible/*.sops.yaml` encrypt every value).
- Argo CD decrypts at render time with KSOPS: [bootstrap/argocd/argocd-repo-server-ksops-patch.yaml](bootstrap/argocd/argocd-repo-server-ksops-patch.yaml).
- A directory with encrypted files needs a `kustomization.yaml` that lists a `ksops-generator.yaml` under `generators`. See [kubernetes/manifests/external-dns](kubernetes/manifests/external-dns).
- age private key: `~/.config/sops/age/keys.txt` on the host, and the `argocd/sops-age` Secret in the cluster (created by the `apps_bootstrap` role). Keep an offline backup; losing it means re-creating every secret.

## Host desktop environment

- Desktop: XFCE4 (lightweight)
- Display manager: LightDM
- Remote desktop: xrdp on `127.0.0.1:3389`, reached through `ssh -L 3389:127.0.0.1:3389`
- SSH X11 forwarding: enabled
- Ansible role: `desktop`

## VM lifecycle management

- Graceful shutdown: `libvirt-guests` service with `ON_SHUTDOWN=shutdown` and 120s timeout
- Ansible role: `libvirt`
- VMs autostart after host reboot via libvirt autostart

## Network observability

- Hubble Relay and UI run in `kube-system`; Hubble TLS certificates come from cert-manager (`homelab-ca-issuer`)
- Hubble metrics (`flows-to-world`, `dns`, `drop`, `flow`, `tcp`, `port-distribution`) are labeled by workload and scraped through ServiceMonitors
- DNS visibility policy (no enforcement): [kubernetes/manifests/cilium/dns-visibility-policy.yaml](kubernetes/manifests/cilium/dns-visibility-policy.yaml)
- Egress dashboard: [kubernetes/manifests/monitoring/dashboard-egress.yaml](kubernetes/manifests/monitoring/dashboard-egress.yaml)
- CLI: `hubble observe` (port-forward relay with `kubectl -n kube-system port-forward svc/hubble-relay 4245:80`)

## Egress control

- Baseline default deny for every namespace except `kube-system` (DNS to kube-dns allowed): [kubernetes/manifests/egress/baseline.yaml](kubernetes/manifests/egress/baseline.yaml). Each namespace's allows: `egress-<namespace>.yaml` in the same directory, one spec per workload.
- Add a destination to the workload's spec there; `toCIDR` where the client resolves names itself. A new namespace needs its own file before its pods can reach anything but DNS.
- Break-glass: `cilium-dbg config PolicyAuditMode=Enabled` in each Cilium agent (forwards would-be drops, logged to `/var/run/cilium/hubble/audit.log`), fix in git, then `PolicyAuditMode=Disabled`.
- Alerts: [kubernetes/manifests/monitoring/egress-alerts.yaml](kubernetes/manifests/monitoring/egress-alerts.yaml) (Trivy scan jobs and golf-etl's MediaPipe telemetry are excluded on purpose).

## Monitoring and DNS workloads

- AdGuard Home manifest: [kubernetes/manifests/adguard-home/adguard-home.yaml](kubernetes/manifests/adguard-home/adguard-home.yaml)
  - Blocklists include HaGeZi's Threat Intelligence Feeds; the rate limit is off (set in AdGuard, not in git) because the router forwards the whole LAN as one client
  - DNS LoadBalancer requested IP: `192.168.1.246`
- AdGuard exporter manifest: [kubernetes/manifests/adguard-home/adguard-exporter.yaml](kubernetes/manifests/adguard-home/adguard-exporter.yaml)
  - Metrics port: `9618`
- Monitoring stack values: [kubernetes/argocd-apps/monitoring/kube-prometheus-stack-app.yaml](kubernetes/argocd-apps/monitoring/kube-prometheus-stack-app.yaml)
  - Prometheus retention: `15d` (time) / `9GB` (size)
  - Prometheus WAL compression: enabled
  - Prometheus PVC: `10Gi`
  - Grafana persistence: `1Gi`
  - AlertManager: emails warning and critical alerts through Gmail; full config is the SOPS secret [kubernetes/manifests/monitoring/sops/alertmanager-config.sops.yaml](kubernetes/manifests/monitoring/sops/alertmanager-config.sops.yaml)
  - Storage alerts: [kubernetes/manifests/monitoring/prometheus-alerts.yaml](kubernetes/manifests/monitoring/prometheus-alerts.yaml)
  - Scanning and detection alerts: `trivy-alerts.yaml`, `host-scanning-alerts.yaml`, `host-ids-alerts.yaml`, `host-tailscale-alerts.yaml` in [kubernetes/manifests/monitoring](kubernetes/manifests/monitoring)
  - Weekly reminder: a Monday email from the `weekly-reminder` CronJob; its absence means the alert path is down
  - Prometheus cleanup: [scripts/cleanup-prometheus.sh](scripts/cleanup-prometheus.sh)
  - Host scrape targets:
    - `192.168.1.234:9100`
    - `192.168.1.234:9256`

## Change guardrails for agents

- Keep OpenSpec managed block intact.
- Do not change hostnames, IP ranges, or node names unless explicitly requested.
- Preserve app-of-apps structure unless a migration is requested.
- Prefer minimal, scoped edits; avoid unrelated formatting churn.
- If a request involves architecture/spec/proposal work, consult [openspec/AGENTS.md](openspec/AGENTS.md) first.

## Live-state checks before declaring success

- Confirm host LAN IP currently used for host scrape targets.
- Confirm host interface naming matches configured bridge parent.
- Confirm Argo CD application sync and health status in the live cluster.