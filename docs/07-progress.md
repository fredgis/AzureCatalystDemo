# Progress

In short: what is built and tested, what is left, and the open risks. Updated at each working session.

Last update: December 4, 2026.

## Built and tested

| Part | State | How it was checked |
|---|---|---|
| Resource group, providers | Done | `Bootstrap` phase |
| Networks, private storage, App Service with Entra sign-in, Bastion Developer | Done | `Infra` phase, run several times: no change on re-run |
| SQL Managed Instance (free offer, Microsoft Entra only) | Creating | First instance in its subnet: several hours |
| Customer server: SQL Server 2014, IIS, 2 databases, discovery accounts, activity, validation tools | Done | `Source` phase, re-run: every step reports `OK` |
| Original website on IIS (SQL Server 2014) | Done | `App` phase; pages render, `/Home/Health` shows SQL Server 2014 |
| Customer repository `contoso-orders` | Done | Original code tagged `legacy-2014`; modernization merged ([PR #1](https://github.com/fredgis/contoso-orders/pull/1)) |
| Catalyst appliance software | Done | `Appliance` phase; configuration manager listens on 44368 |
| Step 2: Modernize CLI assessment | Done | `artifacts/02-code-insights/` |
| Step 3: SQL skills | Done | Recommendation: SQL MI via DMS offline. Prerequisite plan: `blocked`, as expected before the evidence |
| Step 4: Modernize CLI plan and execution, deployment to App Service | Done | `artifacts/04-*`; website behind the "coming soon" page |
| Freeze, Backup (private storage, Entra token), Reset | Done | Run and reverted |
| Cockpit | Done | Local test: pages, API, protections |

## Next, in order

1. **Manual, portal**: create the Catalyst project and generate the appliance key ([06-preparation.md](06-preparation.md), step 6).
2. **Script**: `Appliance` phase again, then **manual, Bastion**: register the appliance and start the discovery (step 8).
3. **Once SQL MI is Ready**: `Prepare` (evidence register in `artifacts/03-evidence/`), then a full test of `Backup`, `Restore` and `Cutover`.
4. **Skills**: run the prerequisite plan again with the evidence register, after the Catalyst assessment. The target verdict is `ready`.
5. **Catalyst wave**: build it with the approval and manual steps of [02-demo-flow.md](02-demo-flow.md), rehearse, then `Reset`.
6. **Validation skill**: manual sign-ins on the customer server ([06-preparation.md](06-preparation.md)), then a rehearsal of step 6.

## Open risks

| Risk | Impact | Fallback |
|---|---|---|
| The Key Vault created by Catalyst becomes private (tenant policy) during key generation | Key generation or appliance registration could fail | Private endpoint added by the `Appliance` phase; if the portal itself needs the vault, see with the tenant admins |
| Catalyst wave and DMS with a private, keyless storage account | The wave migration step could fail | Same engine as DMS: the Log Replay Service with the instance managed identity (`Restore` phase), with the wave keeping the approvals |
| Appliance below the recommended size (4 vCPU, 16 GB instead of 8 and 32) | Slow or failing discovery | Recreate the VM with 8 vCPU and 32 GB |
| SQL MI free offer not available | The instance becomes paid | Keep it stopped outside the demo |
