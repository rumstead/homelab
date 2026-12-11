## Context
- crete's default route is via `br0`, which has `eno2` and the Talos VMs' `vnet` ports as members. Exit-node traffic is routed from `tailscale0` out through `br0`; VM traffic is bridged and never reaches IP forwarding.
- Measured on crete: `net.ipv4.ip_forward=1` (set at runtime by libvirt's NAT network, not persisted), `net.ipv6.conf.all.forwarding=0`, `br_netfilter` not loaded (no `bridge-nf-call-iptables`), ufw inactive, no host firewall. The only nftables rules are libvirt's iptables-nft tables with an accept-policy `FORWARD` chain.
- `br0` takes its IPv6 address from router advertisements through systemd-networkd (kernel `accept_ra=0`), so enabling IPv6 forwarding does not drop it.

## Decisions
- **Forwarding file.** A dedicated sysctl.d file persists what libvirt only sets at runtime, and adds IPv6.
- **br_netfilter.** It is not loaded, so bridged VM traffic does not touch iptables `FORWARD`. The role warns instead of forcing the value, because changing it is not part of this change. Tailscale's own `ts-forward` rules only accept and mark exit-node traffic.
- **No firewall.** crete has none today; adding one is a separate change.
- **No auth key.** Joining needs one interactive login by the owner, so no secret is stored. The role reads `tailscale status --json` and advertises only after login.
- **GRO forwarding left out.** Tailscale suggests `ethtool -K <iface> rx-udp-gro-forwarding on rx-gro-list off` on the default-route interface. The uplink `eno2` is a `br0` member where Suricata turns GRO off, and `rx-udp-gro-forwarding` has no effect with GRO off, so the setting would need its own persistence mechanism (a networkd dispatcher or udev rule) and would work against Suricata's offload handling. Revisit if exit-node throughput proves low.
