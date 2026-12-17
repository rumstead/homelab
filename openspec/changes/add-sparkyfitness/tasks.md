## 1. Manifests
- [x] 1.1 Add the namespace, database, server, frontend, Garmin service, volumes and Ingress under `kubernetes/manifests/sparkyfitness/`
- [x] 1.2 Add `sparkyfitness.sops.yaml` (database password, API encryption key, auth secret) and the KSOPS generator
- [x] 1.3 Add `kubernetes/argocd-apps/sparkyfitness/sparkyfitness-app.yaml`
- [x] 1.4 Add `egress-sparkyfitness.yaml` and the frontend backend in `egress-tailscale.yaml`
- [x] 1.5 Group the three app images in Renovate with `minimumGroupSize: 3` and hold PostgreSQL majors
- [x] 1.6 Update `AGENTS.md`
- [x] 1.7 Server-side dry run of every manifest with no Pod Security `restricted` warning

## 2. Rollout
- [ ] 2.1 Argo CD `sparkyfitness` is Synced and Healthy with every pod Ready
- [ ] 2.2 `https://fitness.tailb4b203.ts.net` loads on a tailnet device
- [ ] 2.3 Owner creates the account; signup is turned off and a registration attempt is refused
- [ ] 2.4 Turn off the GitHub release check; add the USDA key; Hubble shows no unexpected drops

## 3. Backups
- [ ] 3.1 Owner creates the B2 bucket and its application key and puts them in `sparkyfitness-backup.sops.yaml`, and confirms the age key exists somewhere other than crete
- [x] 3.2 Add the backup CronJob, its SOPS secret and the backup alert
- [ ] 3.3 A run succeeds and the snapshot is in the bucket
- [ ] 3.4 On crete, restore a snapshot from B2 into an empty PostgreSQL and SparkyFitness server in containers, log in, see the diary and an uploaded image, then remove them
- [ ] 3.5 Fire the backup alert once and receive the email

## 4. Calories
- [ ] 4.1 Owner signs in to Garmin in SparkyFitness; an hourly sync succeeds
- [ ] 4.2 Set Device Projection and the iPhone app's Apple Health settings
- [ ] 4.3 On a lifting day and a rest day, the completed day's Projected TDEE matches Garmin Connect's total calories and its source reads **Device total calories**
- [ ] 4.4 `garmin-fetch` and the garmin MCP still work after a week

## 5. Claude
- [ ] 5.1 Create an API key and add the MCP server to Claude Code at user scope
- [ ] 5.2 From the owner's phone, a label photo becomes a diary entry that shows in the iPhone app
- [ ] 5.3 Correct and delete an entry by message

## 6. Switch over
- [ ] 6.1 Scan 20 barcodes from the owner's kitchen and record how many are found
- [ ] 6.2 Disconnect MyFitnessPal from Garmin and Apple Health and turn on the nutrition write
