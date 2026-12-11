# host-tailscale-exit-node Specification

## Purpose
Lets the owner's devices use the home connection, and AdGuard through the router, from anywhere by advertising crete as an exit node on the owner's tailnet.

## Requirements

### Requirement: Tailscale Installation
Crete SHALL run `tailscaled`, installed from the official Tailscale apt repo at `pkgs.tailscale.com` with a signed-by keyring, enabled at boot, by the Ansible role `tailscale_exit_node`.

#### Scenario: Role applied
- **WHEN** the role runs
- **THEN** the `tailscale` package SHALL be installed and `tailscaled.service` SHALL be enabled and active

#### Scenario: Role applied again
- **WHEN** the role runs a second time
- **THEN** it SHALL report no changes

### Requirement: Packet Forwarding
Crete SHALL persist IPv4 and IPv6 forwarding in `/etc/sysctl.d/99-tailscale-exit-node.conf`, SHALL NOT add a firewall, and SHALL leave the Talos VMs' bridged traffic unaffected.

#### Scenario: After reboot
- **WHEN** crete has rebooted
- **THEN** `net.ipv4.ip_forward` and `net.ipv6.conf.all.forwarding` SHALL both be 1

#### Scenario: Bridged VM traffic
- **WHEN** forwarding is enabled and the Talos VMs are running on `br0`
- **THEN** both nodes SHALL still reach the LAN and the internet

#### Scenario: Bridge traffic sent through iptables
- **WHEN** `bridge-nf-call-iptables` is 1 during a role run
- **THEN** the role SHALL print a warning naming it

### Requirement: Exit Node Advertisement
The role SHALL store no Tailscale auth key. When crete is logged in to the tailnet it SHALL run `tailscale set --advertise-exit-node` if the exit node is not already advertised. Tailscale SSH and subnet routes SHALL stay off.

#### Scenario: Not logged in
- **WHEN** the role runs and crete is not logged in
- **THEN** it SHALL skip advertising and print that the owner must run `sudo tailscale up --advertise-exit-node` once and approve the exit node in the Tailscale admin console

#### Scenario: Logged in
- **WHEN** the role runs and crete is logged in without the exit node advertised
- **THEN** it SHALL run `tailscale set --advertise-exit-node` and report a change

#### Scenario: Already advertised
- **WHEN** the role runs and the exit node is already advertised
- **THEN** it SHALL change nothing
