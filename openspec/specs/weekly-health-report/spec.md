# weekly-health-report Specification

## Purpose

Gives the owner a weekly view of crete, the cluster and security, and a Monday email whose absence shows the alert path is down.

## Requirements

### Requirement: Weekly Health Dashboard
Grafana SHALL have a "Homelab weekly" dashboard, provisioned from git, showing the last seven days next to the seven before (where retention allows) for crete, the cluster, security and the watchers. Prometheus SHALL keep at least 15 days of data so the comparison is possible.

#### Scenario: Crete and cluster panels
- **WHEN** the owner opens the dashboard
- **THEN** it SHALL show crete's CPU, memory, disk use and growth, temperature, reboots, pending security updates and hardening index
- **AND** the cluster's nodes, Argo CD app health, pod restarts, unbound PVCs and Prometheus storage size

#### Scenario: Security and watcher panels
- **WHEN** the owner opens the dashboard
- **THEN** it SHALL show blocked egress by workload and destination, Suricata hits, open fixable critical and high findings, accepted host findings, the count of new names observed from crete, and AdGuard's blocked queries
- **AND** stale scanners and firing alerts

#### Scenario: Week-over-week view
- **WHEN** the owner opens the dashboard
- **THEN** each panel except the list of alerts firing now SHALL show this week's data with last week's alongside

### Requirement: Monday Reminder Email
A CronJob in the `monitoring` namespace SHALL email the owner every Monday morning (America/New_York) a short summary of headline figures, each with last week's, and a link to Grafana. It SHALL reach only Prometheus and `smtp.gmail.com:587`, and SHALL read its Gmail app password from its own SOPS-encrypted Secret.

#### Scenario: Contents
- **WHEN** the reminder is sent
- **THEN** it SHALL cover blocked egress, Suricata hits, open fixable findings, stale scanners, firing alerts and crete's disk use
- **AND** whether Alertmanager's email notifications succeeded during the week and whether every scrape target is up

#### Scenario: Normal week
- **WHEN** the cluster, Prometheus and the Gmail path are working on Monday morning
- **THEN** the owner SHALL receive the reminder with this week's and last week's figures and the Grafana link

#### Scenario: Missing reminder
- **WHEN** crete, the cluster or the mail path is down at reminder time
- **THEN** no email SHALL arrive, and its absence SHALL be the signal that the alert path needs checking

#### Scenario: Data gap
- **WHEN** a figure has no data for part of the week
- **THEN** the email SHALL mark it incomplete instead of showing a misleading number

#### Scenario: Prometheus down
- **WHEN** Prometheus refuses queries at reminder time
- **THEN** the email SHALL show "no data" for every figure

#### Scenario: Gmail credential revoked
- **WHEN** the Gmail app password shared by Alertmanager and the reminder is revoked
- **THEN** no reminder SHALL arrive that Monday, and the missing email is the signal
