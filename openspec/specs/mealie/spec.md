# mealie Specification

## Purpose
Runs Mealie for the household's recipes, meal plans and shopping lists, reachable only on the tailnet.

## Requirements

### Requirement: Mealie Service
The cluster SHALL run Mealie from a pinned version tag as an Argo CD managed Deployment of one replica with the `Recreate` strategy in the `mealie` namespace, storing its SQLite database and recipe data on a local-path PersistentVolumeClaim.

#### Scenario: Restart
- **WHEN** the Mealie pod is replaced
- **THEN** recipes, users and shopping lists written before SHALL still be there

#### Scenario: Rollout
- **WHEN** the Deployment changes
- **THEN** the old pod SHALL stop before the new pod starts, so two pods never mount the volume

### Requirement: Mealie Access
Mealie SHALL be reachable only through a Tailscale Ingress named `mealie` at `mealie.tailb4b203.ts.net`, with `BASE_URL` set to that address, and public signup SHALL be disabled.

#### Scenario: Tailnet device
- **WHEN** a tailnet device opens `https://mealie.tailb4b203.ts.net`
- **THEN** the Mealie login page SHALL load

#### Scenario: Signup
- **WHEN** an unauthenticated visitor tries to register
- **THEN** Mealie SHALL refuse the registration

### Requirement: Mealie Credentials
The repository SHALL NOT contain any Mealie password. The initial admin SHALL be Mealie's documented default account, and the owner SHALL change its email and password at first login.

#### Scenario: Committed files
- **WHEN** the Mealie manifests are committed
- **THEN** they SHALL contain no password, token or API key

### Requirement: Mealie Integrations
Mealie SHALL run without SMTP. Its AI provider SHALL be configured only in Mealie's group settings, so no AI endpoint or key is in the repository or the Deployment.

#### Scenario: Environment
- **WHEN** the Deployment is rendered
- **THEN** it SHALL set no `SMTP_*` or `OPENAI_*` variable

### Requirement: Mealie Egress
The Mealie pod SHALL have egress only to destinations outside the cluster (Cilium `world`) on TCP 80 and 443, for recipe import, and to cluster DNS. The Tailscale ingress proxies SHALL be allowed to reach the Mealie pod on TCP 9000.

#### Scenario: Recipe import
- **WHEN** a user imports a recipe from a public URL
- **THEN** the pod SHALL fetch the page over TCP 80 or 443

#### Scenario: Other traffic
- **WHEN** the Mealie pod opens a connection on any other port or to a cluster service
- **THEN** the connection SHALL be dropped

### Requirement: Mealie Backups
Mealie backups SHALL be described as stored on the same volume as the data, protecting against application-level mistakes and not against loss of the disk.

#### Scenario: Backup location
- **WHEN** an admin creates a backup
- **THEN** the archive SHALL be written to `/app/data/backups` on the `mealie-data` volume

### Requirement: Mealie Pod Hardening
The `mealie` namespace SHALL enforce Pod Security `baseline` and warn at `restricted`. The container SHALL run as a non-root user with a read-only root filesystem, no privilege escalation, all capabilities dropped, and CPU and memory requests and limits.

#### Scenario: Server-side dry run
- **WHEN** the Deployment is dry-run against the API server
- **THEN** no Pod Security `restricted` warning SHALL be reported
