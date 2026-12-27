# Homelab

Kubernetes homelab on an Ubuntu mini PC using Talos Linux VMs, Argo CD GitOps, Cilium networking, Gateway API ingress, cert-manager PKI, AdGuard DNS, and Prometheus/Grafana monitoring.

Last updated: 2026-12-11

## Overview

- Host: Lenovo ThinkCentre M70q Gen 3 Tiny (Core i7-12700T, 32GB RAM, 512GB NVMe SSD)
- OS: Ubuntu Server 26.04
- Cluster: 2-node Talos Kubernetes
  - `talos-controlplane`
  - `talos-worker`
- Domain: `acemagic.lab`

## What this repo manages

- Host setup, VM provisioning, Talos bootstrap and upgrades with Ansible
- Argo CD app-of-apps GitOps structure
- Cilium networking with L2 announcements and LB IP pool
- Gateway API gateway and routes
- cert-manager CA and service certificates
- DNS stack (AdGuard Home + external-dns)
- Monitoring stack (kube-prometheus-stack + dashboards + service monitors)
- Egress allowlists, image and host scanning, and intrusion detection on crete

## Core platform components

- Argo CD
- Cilium
- Gateway API
- cert-manager
- external-dns
- AdGuard Home
- metrics-server
- local-path-provisioner
- kube-prometheus-stack

Argo CD `Application` manifests are located in [kubernetes/argocd-apps](kubernetes/argocd-apps).

## Access endpoints

- Argo CD: `argocd.acemagic.lab`
- Grafana: `grafana.acemagic.lab`
- AdGuard: `adguard.acemagic.lab`

Gateway configuration: [kubernetes/manifests/gateway/homelab-gateway.yaml](kubernetes/manifests/gateway/homelab-gateway.yaml)

## Repository layout

- Bootstrap resources: [bootstrap](bootstrap)
- Argo CD applications: [kubernetes/argocd-apps](kubernetes/argocd-apps)
- Kubernetes manifests: [kubernetes/manifests](kubernetes/manifests)
- Ansible playbooks and roles: [ansible](ansible)
- Talos secrets bundle (sops) and machine config patches: [talos](talos)
- Operational scripts: [scripts](scripts)
- OpenSpec docs: [openspec](openspec)

## Set up or rebuild the host

[ansible/site.yml](ansible/site.yml) configures the host, creates the Talos VMs, bootstraps the cluster and installs Cilium and Argo CD. Every step checks the current state first, so running it against a working host changes nothing. Run it from the repo root.

1. Install Ubuntu Server 26.04 over Ethernet with the OpenSSH server. In the storage step, grow `ubuntu-lv` to the whole disk: the installer leaves most of it unallocated.
2. Restore `~/.config/sops/age/keys.txt` and `~/.ssh` from the backup. The age key decrypts [talos/secrets.sops.yaml](talos/secrets.sops.yaml) and every `*.sops.yaml` secret.
3. Check DNS with `resolvectl query github.com`. The router forwards DNS to AdGuard, which runs in the cluster, and falls back to its public secondary while AdGuard is down. If the lookup fails, use `sudo resolvectl dns <nic> 1.1.1.1` until the cluster is up.
4. Install Ansible, clone the repo and run the playbook in `tmux`:

   ```bash
   sudo apt install -y ansible git
   git clone git@github.com:rumstead/homelab.git && cd homelab
   ansible-playbook ansible/site.yml -K
   ```

5. If the run stops naming an installer netplan file (such as `/etc/netplan/00-installer-config.yaml`) that also configures the NIC or hands networking to NetworkManager, delete that file and run it again. The run then writes the `br0` bridge to netplan and stops. Make sure no other machine holds `192.168.1.234`, reboot, then run the playbook again.
6. Log the VS Code tunnel in once: `code tunnel user login`.
7. xrdp listens on loopback only: connect with `ssh -L 3389:127.0.0.1:3389 acemagic` and point the RDP client at `localhost`.
8. The `tailscale_exit_node` role installs Tailscale and enables IP forwarding, but crete joins the tailnet once by hand: run `sudo tailscale up --advertise-exit-node`, approve the exit node for crete in the Tailscale admin console, then run the playbook again (or `--tags tailscale_exit_node`) so the role confirms it is advertised.

`ansible-playbook ansible/site.yml --tags <role> --check --diff` previews one role. Each role is tagged with its name; the cluster roles are `talos_config`, `cluster` and `apps`.

## Security and egress

**Egress allowlists** live in [kubernetes/manifests/egress](kubernetes/manifests/egress). [baseline.yaml](kubernetes/manifests/egress/baseline.yaml) denies egress for every pod outside `kube-system` except DNS to kube-dns; each `egress-<namespace>.yaml` adds that namespace's allows, one spec per workload. A new namespace is denied until its file exists.

- To allow a destination, add it to the workload's spec in `egress-<namespace>.yaml`: `toFQDNs` for names, `toCIDR` when the client resolves the name itself (AdGuard's upstreams, Tailscale's control plane). `EgressDropped` emails the blocked workload, destination and port.
- Break-glass, from crete: run `kubectl -n kube-system exec <cilium pod> -c cilium-agent -- cilium-dbg config PolicyAuditMode=Enabled` for each Cilium pod. Blocked traffic flows within seconds and is logged to `/var/run/cilium/hubble/audit.log`. Fix the allowlist in git, then set `PolicyAuditMode=Disabled` (an agent restart also resets it).
- Blocked on purpose and kept out of the drop alerts: Trivy scan jobs' version check, and golf-etl's MediaPipe telemetry to `play.googleapis.com` ([egress-alerts.yaml](kubernetes/manifests/monitoring/egress-alerts.yaml)).

**Image scanning:** the Trivy Operator (`trivy-operator` app) scans the images of running workloads (not images used only by CronJobs), their configuration and RBAC. Fixable critical and high findings in `ghcr.io/rumstead/*` images email; third-party images with fixable criticals arrive as a weekly digest; secrets found in any image email. Accepted findings go in `trivy.ignoreFile` in [trivy-operator-app.yaml](kubernetes/argocd-apps/trivy-operator/trivy-operator-app.yaml), each scoped to rule ID and path, or CVE and package version, with `expired_at` as a full timestamp (`2027-03-10T00:00:00Z`): a date-only value makes every scan job fail.

**Host scanning on crete** (`host_scanning` role): daily Trivy over the binaries in `/usr/local/bin`, `~/.local/bin` and `~/go/bin` (accepted findings, with expiries, in the role defaults), a weekly Lynis audit, and hourly update health.

**Intrusion detection** (`host_ids` role): Suricata watches `eno2` in IDS mode; alerts are logged to `/var/log/host-ids/eve.json`. Priority 1 alerts outside `host_ids_email_excluded_categories` and hits on the Spamhaus DROP list (`host_ids_email_signature_prefixes`) email, grouped per signature, with no resolved email. Everything else, and any signature in `host_ids_quiet_signatures`, only appears on the Suricata dashboard.

**DNS blocking:** AdGuard also uses HaGeZi's Threat Intelligence Feeds list. If it blocks something legitimate, allowlist the domain in AdGuard's custom rules (`@@||example.com^`), or turn the list off under Filters, DNS blocklists. AdGuard's rate limit is off (0): the whole house reaches it through the router as one client.

**Tailscale:** the `homelab` ProxyClass and the operator's settings turn off port mapping, which the node cannot provide. `TailscaleHostOffline` emails when crete drops off the tailnet for 10 minutes.

**Weekly reminder:** a Monday email summarises the week and links the "Homelab weekly" dashboard. No email on a Monday means crete, the cluster or the mail path is down. Figures that say "no data" mean Prometheus is.

## Upgrade Talos and Kubernetes

1. Set `talos_version` and `kubernetes_version` in [ansible/group_vars/all.yml](ansible/group_vars/all.yml) (Renovate opens these PRs).
2. `ansible-playbook ansible/site.yml --tags base` installs the matching `talosctl` and `kubectl`.
3. `ansible-playbook ansible/upgrade.yml -e plan_only=true` shows the plan.
4. `ansible-playbook ansible/upgrade.yml` upgrades the control plane, then the worker, then Kubernetes.

## Environment notes

- Local-path storage root in nodes: `/var/lib/persistent`
- Cilium LB IP pool: `192.168.1.246`-`192.168.1.254` (excludes control plane node IP `192.168.1.245`)