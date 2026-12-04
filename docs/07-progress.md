# Progress

In short: what is built and tested, what is left, and the open risks. Updated at each working session.

Last update: December 4, 2026.

## Built and tested

| Part | State | How it was checked |
|---|---|---|
| Resource group, providers | Done | `Bootstrap` phase |
| Networks, private storage, App Service, Bastion Developer | Done | `Infra` phase, run several times: no change on re-run |
| SQL Managed Instance (free offer, Microsoft Entra only) | Creating | Takes up to a few hours the first time |
| Customer server: SQL Server 2014 SP3 Express, IIS, 2 databases, discovery accounts, background activity | Done | `Source` phase, re-run: every step reports `OK` |
| Original website on IIS (SQL Server 2014) | Done | `App` phase; home and history pages render, `/Home/Health` shows SQL Server 2014 |
| Original code in the private `contoso-orders` GitHub repository | Done | `App` phase, re-run: no new commit |
| Catalyst appliance software | Done | `Appliance` phase; configuration manager listens on port 44368 |
| Cockpit | Done | Local test: pages, API, traversal and cross-origin protections |
| Modernize CLI and Build Tools on the PC | Done | `modernize --version`, the website builds with MSBuild |

## Next, in order

1. **Manual, portal**: create the Catalyst project and generate the appliance key ([06-preparation.md](06-preparation.md), step 6).
2. **Script**: `Appliance` phase again, for the private access to the Catalyst Key Vault.
3. **Manual, Bastion**: register the appliance and start the discovery (step 8).
4. **Migration engine**: backups to the private storage, restore on SQL MI, switch-over of the website, `Reset` phase.
5. **Skills**: run the two decision skills on the Catalyst data, keep their output in `artifacts/`.
6. **Modernize CLI**: code insights for Catalyst, then the plan and its execution, with a pull request in `contoso-orders`.
7. **Catalyst wave**: build it, run a full rehearsal, then `Reset`.
8. **Validation skill**: prepare the customer server to run it, keep its output in `artifacts/`.

## Open risks

| Risk | Impact | Fallback |
|---|---|---|
| The Key Vault created by Catalyst becomes private (tenant policy) during key generation | Key generation or appliance registration could fail | Private endpoint added by the `Appliance` phase; if the portal itself needs the vault, see with the tenant admins |
| Catalyst wave and DMS with a private, keyless storage account | The wave migration step could fail | Same engine as DMS: the Log Replay Service with the instance managed identity, driven by the `sql-server-to-sql-mi-lrs-migration` skill, with the wave keeping the approvals |
| Appliance below the recommended size (4 vCPU, 16 GB instead of 8 and 32) | Slow or failing discovery | Recreate the VM with 8 vCPU and 32 GB |
| SQL MI free offer not available | The instance becomes paid | Keep it stopped outside the demo |
