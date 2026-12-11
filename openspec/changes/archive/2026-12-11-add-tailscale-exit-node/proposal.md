# Change: Offer crete as a Tailscale exit node

## Why
Away from home, the owner's devices cannot use the home connection (and AdGuard through the router) without a VPN. crete is always on, has a wired uplink, and already sits behind Suricata, so it can serve as an exit node on the owner's tailnet.

## What Changes
- **New Ansible role `tailscale_exit_node`** installs Tailscale from the official apt repo (`pkgs.tailscale.com`, signed-by keyring) and enables `tailscaled`.
- **Forwarding** is made persistent with `/etc/sysctl.d/99-tailscale-exit-node.conf` (IPv4 and IPv6). The role warns if `br_netfilter` ever sends bridged VM traffic through iptables; no firewall is added.
- **Advertising** runs `tailscale set --advertise-exit-node` once crete is logged in. The role stores no auth key: the owner logs in once with `sudo tailscale up --advertise-exit-node` and approves the exit node in the Tailscale admin console. Until then the role prints those steps and skips advertising.
- **Docs** list the role in `AGENTS.md` and `README.md`.

## Impact
- New spec: `host-tailscale-exit-node`
- Affected code: `ansible/roles/tailscale_exit_node` (new), `ansible/site.yml`, `AGENTS.md`, `README.md`
- The Kubernetes Tailscale operator (`tailscale` spec) is unchanged.
- Out of scope: Tailscale SSH, subnet routes, auth keys or OAuth for the host, ACL changes, a host firewall, GRO forwarding tuning (see `design.md`).
