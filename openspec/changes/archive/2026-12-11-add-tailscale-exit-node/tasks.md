## 1. Role
- [x] 1.1 Add the `tailscale_exit_node` role: apt repo and keyring, package, `tailscaled` enabled and started
- [x] 1.2 Persist IPv4 and IPv6 forwarding in `/etc/sysctl.d/99-tailscale-exit-node.conf` and warn when `br_netfilter` is active
- [x] 1.3 Advertise the exit node when logged in; otherwise print the one-time login and approval steps
- [x] 1.4 Add the role to the host play in `ansible/site.yml` with the `tailscale_exit_node` tag
- [x] 1.5 Update `AGENTS.md` and `README.md`

## 2. Verify
- [x] 2.1 `ansible-lint` passes on the role
- [x] 2.2 `ansible-playbook ansible/site.yml --tags tailscale_exit_node --check --diff` shows the expected changes and the login message
- [x] 2.3 Apply the role on crete, then confirm `tailscaled` is active and both forwarding sysctls read 1
- [x] 2.4 Confirm both Talos nodes still answer and reach the internet after the apply
- [x] 2.5 Run `sudo tailscale up --advertise-exit-node`, approve the exit node in the admin console, rerun the role and confirm it reports no change
- [x] 2.6 From a tailnet device, select crete as the exit node and confirm its public address is the home address and that Suricata sees the traffic on `eno2`
