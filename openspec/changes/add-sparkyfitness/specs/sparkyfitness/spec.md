## ADDED Requirements

### Requirement: SparkyFitness Service
The cluster SHALL run PostgreSQL and the SparkyFitness server, frontend and Garmin service from pinned version tags as Argo CD managed Deployments of one replica in the `sparkyfitness` namespace, with the database and uploads on local-path PersistentVolumeClaims. The three SparkyFitness images SHALL use the same version.

#### Scenario: Restart
- **WHEN** any of the pods is replaced
- **THEN** accounts, foods and diary entries written before SHALL still be there

#### Scenario: Update
- **WHEN** Renovate proposes a new SparkyFitness version
- **THEN** one PR SHALL update all three images and no other application, and only once all three have that version

### Requirement: SparkyFitness Access
SparkyFitness SHALL be reachable only through a Tailscale Ingress named `fitness` at `https://fitness.tailb4b203.ts.net`. Public signup SHALL be disabled once the owner's account exists.

#### Scenario: Tailnet device
- **WHEN** a tailnet device opens `https://fitness.tailb4b203.ts.net`
- **THEN** the login page SHALL load over a valid certificate

#### Scenario: Signup
- **WHEN** a visitor tries to register after the owner's account exists
- **THEN** SparkyFitness SHALL refuse the registration

### Requirement: Single Source of Calories Burned
The owner's account SHALL use Device Projection with Garmin as the only source of calories burned. The iPhone app SHALL NOT send workouts, active energy, total calories or steps from Apple Health.

#### Scenario: Workout in Garmin and Apple Health
- **WHEN** a lifting session reaches Garmin through the watch and Apple Health through Hevy
- **THEN** the completed day's calorie target SHALL be based on Garmin's total calories for that day, with no workout added

#### Scenario: Garmin total missing
- **WHEN** SparkyFitness has no Garmin total for the day
- **THEN** its estimate SHALL include no activity from Apple Health

### Requirement: Food Logging by Claude
Claude Code on crete SHALL reach the SparkyFitness MCP server over the tailnet with an API key of the owner's account. The key SHALL NOT be stored in git, and SparkyFitness's developer tools SHALL stay off.

#### Scenario: Label photo
- **WHEN** the owner sends a photo of a nutrition label and says how much they ate
- **THEN** Claude SHALL add the food to that day's diary and reply with the amount and calories logged

#### Scenario: Estimate
- **WHEN** the nutrition comes from neither a label nor a food database
- **THEN** Claude SHALL say that the logged figures are an estimate

#### Scenario: Tool list
- **WHEN** Claude lists the MCP server's tools
- **THEN** no admin or developer tool SHALL be offered

### Requirement: SparkyFitness Backups
A daily CronJob SHALL store an encrypted copy of the database and uploads outside the homelab, and an alert SHALL fire when the last successful backup is older than 36 hours or there has never been one.

#### Scenario: Restore
- **WHEN** an archive is restored into an empty installation
- **THEN** the owner SHALL be able to log in and see the diary and uploads from the time of the backup

#### Scenario: Backup stops
- **WHEN** the cluster is running and no backup has succeeded for 36 hours
- **THEN** the owner SHALL get an email

### Requirement: SparkyFitness Secrets
Passwords, encryption keys and backup credentials SHALL be stored in git only as SOPS-encrypted `*.sops.yaml` files rendered by KSOPS. Garmin credentials SHALL NOT be stored in git.

#### Scenario: Committed files
- **WHEN** the manifests are committed
- **THEN** they SHALL contain no plaintext password, token or key

### Requirement: SparkyFitness Egress
Each workload in the `sparkyfitness` namespace SHALL reach only its listed peers and hosts and cluster DNS: the server its database, Garmin service, food databases and `raw.githubusercontent.com`; the frontend the server; the Garmin service Garmin's hosts; the backup job the database and its storage endpoint.

#### Scenario: Barcode lookup
- **WHEN** a user scans a barcode that is not saved yet
- **THEN** the server SHALL reach Open Food Facts over TCP 443

#### Scenario: Other traffic
- **WHEN** a pod connects to any other destination
- **THEN** the connection SHALL be dropped

### Requirement: SparkyFitness Pod Hardening
The namespace SHALL enforce Pod Security `baseline` and warn at `restricted`. Every container SHALL run as a non-root user with a read-only root filesystem, no privilege escalation, all capabilities dropped, and CPU and memory requests and limits.

#### Scenario: Server-side dry run
- **WHEN** the manifests are dry-run against the API server
- **THEN** no Pod Security `restricted` warning SHALL be reported
