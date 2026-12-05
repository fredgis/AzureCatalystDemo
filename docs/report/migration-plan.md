# Contoso Orders: partner migration plan

*Global project migration plan and delivery handover for the partner that executes the SQL Server 2014 to Azure PaaS migration of Contoso Orders. Five weeks, four phases, one Sunday offline window of up to 1 hour.*

| Source | Target | Method | Delivery |
|---|---|---|---|
| `CONTOSO-SQL14`: Windows Server 2019, SQL Server 2014 SP3 Express, IIS 10, ASP.NET MVC 5 | Azure SQL Managed Instance (Entra only, private) and Azure App Service (Entra Easy Auth, managed identity), Sweden Central | Azure DMS offline, path `P23`, control plane `azure-migrate` | 5 weeks and 4 phases. The Contoso migration lead signs the Go. Issued 5 December 2026 |

## 1. Executive mandate

This plan hands the delivery of the Contoso Orders migration to an integrator. Contoso Orders is an ASP.NET MVC 5 website and two SQL Server 2014 Express databases on one private Windows Server 2019 machine. SQL Server 2014 left extended support in July 2024. The partner moves the databases to Azure SQL Managed Instance and the website to Azure App Service, owns every task from discovery to hypercare, and hands each phase back with evidence. The Contoso migration lead keeps one decision the partner cannot take: Go or No-Go.

Everything below comes from the recommendation, the prerequisite plans, the code assessment and the architecture decisions of a reference run. That run was the live cutover of 5 December 2026 on the demo estate, and every figure marked benchmark comes from it. The partner's rehearsals in phase 3 replace the benchmarks with measurements of the production estate.

| Delivery target | Value |
|---|---|
| Offline window | Sunday, up to 1 hour. Benchmark: 8 min 47 s of downtime and 12 min 45 s from freeze to validated. Plan target: under 15 minutes from freeze to validated |
| RPO | 0. The source is frozen before the final backup, so no order is lost |
| RTO | 1 hour, on Azure or back on the old server after a rollback |
| Rollback deadline | 30 minutes into the window. Restore or validation not green means roll back |
| Secrets | Zero passwords, storage keys or SAS tokens in code, configuration or storage |
| Network | Private VNets. No public endpoint on SQL Managed Instance, storage reached through a private endpoint, Microsoft Entra authentication only |
| Schedule | 5 weeks, 4 phases. The cutover is the Sunday that closes week 4, and week 5 is validation sign-off and hypercare |

The scope covers discovery and assessment with Azure Catalyst, the code work with Modernize CLI, the decision and the prerequisite gate with the SQL skills, the Azure landing zone, the move of `ContosoOrders` and `ContosoArchive` together to one Managed Instance, the move of the website to App Service, rehearsals, the cutover, validation and hypercare. It leaves out a framework upgrade (ASP.NET MVC 5 stays on .NET Framework 4.7.2 in this wave, although Modernize CLI proposes .NET 10) and a price estimate (the recommendation offers cost levers only until the tier is sized).

Three tools share the work, and each one documents itself.

| Tool | Role in this plan | Documentation |
|---|---|---|
| Azure Catalyst (Azure Migrate) | Discovery, Azure SQL and IIS assessments, migration waves, Azure DMS offline | <https://learn.microsoft.com/en-us/azure/migrate/migrate-services-overview?view=migrate> |
| GitHub Copilot Modernize CLI | Reads the website code and changes it for the Azure target | <https://learn.microsoft.com/en-us/azure/developer/github-copilot-app-modernization/overview> |
| Microsoft SQL migration skills (`microsoft-sql-migration`) | Pick the target and method, gate the Go, validate the data after cutover | <https://github.com/microsoft/microsoft-sql/tree/main/plugins/microsoft-sql-migration> |

> [!IMPORTANT]
> **Three rules the partner never bends.** A rehearsal wave is never signed off. Go/No-Go is a human decision recorded by the Contoso migration lead. Validation runs before write traffic opens on Azure, with two passes.

## 2. Workload baseline and architecture

Contoso Orders takes its orders on one private server. The databases are small and still busy: 130 new orders arrived in 24 hours, as measured on the reference estate.

| Layer | What runs today |
|---|---|
| Server | `CONTOSO-SQL14`: Windows Server 2019 Datacenter (10.0.17763), 2 cores, 3.9 GB of memory, 19 software items |
| SQL Server | Instance `MSSQLSERVER`, SQL Server 2014 SP3 Express, build 12.3.6024.0, out of support since July 2024, ESU status unknown. 2 user databases, 17 logins, not clustered, `SIMPLE` recovery, no TDE, mixed authentication |
| Databases | `ContosoOrders` and `ContosoArchive`, 6 MB each, compatibility level 120 |
| Website | IIS 10 serves `ContosoOrders` and Default Web Site, both .NET 4.7.03190. ASP.NET MVC 5 on .NET Framework 4.7.2 |
| Hidden dependencies | The view `dbo.vCustomerHistory` reads `ContosoArchive.dbo.ArchivedOrders` with a three-part name. Service Broker is enabled on both databases, inside the one instance |
| Credential | The website signs in as the SQL login `contoso_app`. The repository holds the placeholder `__APP_PASSWORD__`, and the real password sits in `Web.config` on the server |

![Before: one server with IIS and SQL Server 2014 Express](../media/architecture-before.svg)

*Figure 1. Before: everything on one private server, with a plaintext password in `Web.config`.*

Three problems match the red markers in the diagram. SQL Server 2014 SP3 Express no longer receives security patches. The website carries a SQL password in a file. One server hosts IIS and SQL Server together, and a view joins the two databases.

> [!WARNING]
> **The trap.** Two dependencies decide the target, and a code scan reports neither: the three-part-name view and Service Broker. Together they block Azure SQL Database as the workload stands. Catalyst rates it `ConditionallySuitable`, and the recommendation rules it `unsupported`. Both databases must land on the same Managed Instance.

Contoso set the terms of the move in an interview with its IT manager and DBA. The answers live in `config/customer-answers.json`.

| Topic | Contoso's answer |
|---|---|
| Outage | One planned offline window of up to 1 hour, on a Sunday |
| Data loss | RPO 0: the source is frozen before the last backup |
| Recovery | RTO 1 hour |
| Platform | Fully managed PaaS for the database and the website, in Sweden Central. No Kubernetes or VMware requirement |
| Identity | Microsoft Entra authentication only on the target, so the website must stop using a SQL login |
| Scope | ASP.NET MVC 5 on .NET Framework 4.7.2 stays. No framework upgrade |
| Network | A private high-bandwidth link to Azure |
| Go owner | The migration lead decides the Go and runs the switch-over. Preview features and standard commercial compliance are accepted |

### During and after

![During the migration: appliance, Catalyst, backups and code, step by step](../media/architecture-during.svg)

*Figure 2. During: both networks stay private. The appliance and Catalyst discover, backups travel over a private path, and Azure DMS restores into the Managed Instance.*

![After: App Service and SQL Managed Instance on a private network](../media/architecture-after.svg)

*Figure 3. After: App Service with a managed identity reaches SQL Managed Instance over a private network.*

| Target resource | Role | Reference size and rule |
|---|---|---|
| SQL Managed Instance | Holds both databases, Entra only, no public endpoint | General Purpose, 4 vCores, 64 GB on the reference estate. Production tier and vCores come from the 7-day baseline (`COM-003`, `COM-007`) |
| App Service (Windows) | Runs the website with Entra Easy Auth and a system-assigned managed identity | B1 plan on the reference estate, integrated with the Azure network |
| Storage account | Stages the backups | Standard LRS, Entra only, `publicNetworkAccess: Disabled`, `allowSharedKeyAccess: false`, private endpoint and private DNS zone |
| Azure DMS | Runs the offline migration into the Managed Instance | Created through ARM. `Microsoft.DataMigration` registered on the subscription |
| Catalyst project and appliance | Discovery, assessments, waves | Physical appliance, no Azure guest agent. Recommended size: 8 vCPU and 32 GB |
| Entra app registration | Sign-in for the website | Tenant accounts only, no secret |

Every page of the new website requires a Microsoft Entra sign-in, except the anonymous status page `/Home/Health`. Before the cutover the site shows a waiting page. The appliance reaches the server over WinRM (5985 and 5986) and SQL (1433), and reaches Catalyst over outbound HTTPS. The website reaches the Managed Instance through network integration, and both the server and the instance reach the storage account through its private endpoint.

## 3. Target and method decision

`recommend-migration-path` (knowledge base v3.15) evaluated the estate on 5 December 2026. Its input was the Catalyst discovery and Azure SQL assessment (`contoso-orders-sql-sql`), the Modernize CLI code report and the customer's answers. The card is `artifacts/03-recommendation.md`, and its status is `provisional` with confidence `low`, because no performance baseline exists, the upload path was untested and the window was unrehearsed. The partner re-runs the skill at the end of phase 1 on production inputs.

| Question | Decision | Why |
|---|---|---|
| Target | Azure SQL Managed Instance, General Purpose indicated | Managed PaaS is the stated model, and Managed Instance supports the three-part view and same-instance Service Broker |
| Method | Azure DMS offline, path `P23` | Fits the Sunday window. Offline needs no `FULL` recovery model and no log chain |
| Control plane | `azure-migrate` | Catalyst waves orchestrate Azure DMS and the application switch |
| Tier | Indicated, not certified | `MI-TIER`: the performance baseline is missing |
| Best alternative | SQL Server on Azure VM, native backup and restore | Wins if the Blob upload path is blocked and no other route to Managed Instance is proven, or if the managed PaaS requirement is withdrawn |

Catalyst agrees with the skill: it recommends Managed Instance for the `PaaSPreferred` and `PaaSCentric` strategies. Managed Instance and SQL Server on Azure VM separate at step 2 of `RANK-ORDER`, the managed PaaS answer.

### Phase A eligibility

| Target | Status | Rule | Reason |
|---|---|---|---|
| Azure SQL Managed Instance | `eligible_with_remediation` | `DEPENDENCY-INVENTORY` | Supports cross-database queries and same-instance Service Broker. Remediation: the website SQL login moves to managed identity, and the Catalyst `TraceFlags` warning gets a review |
| SQL Server on Azure VM | `eligible` | `MANAGEMENT-MODEL` | Nothing eliminates it. Ranked below Managed Instance because it contradicts the managed PaaS answer |
| Azure SQL Database | `unsupported` | `DEPENDENCY-INVENTORY` | The three-part-name view and Service Broker on both databases block it. A refactor would reopen it |
| SQL database in Fabric | `unsupported` | `FABRIC-TARGET` | Service Broker is not supported on that surface, and the workload uses it |
| Azure VMware Solution | `excluded_by_preference` | `MANAGEMENT-MODEL` | No VMware requirement was stated |
| Arc-enabled SQL MI | `excluded_by_preference` | `MANAGEMENT-MODEL` | Managed PaaS was chosen and no Kubernetes model exists |
| SQL Server container | `excluded_by_preference` | `MANAGEMENT-MODEL` | A customer-operated engine conflicts with managed PaaS |
| Arc in place | `excluded_by_preference` | `ARC-IN-PLACE` | The intent is to migrate now |

### Methods weighed

| Method | Path | Status | Reason |
|---|---|---|---|
| Azure DMS offline | `P23` | Selected, `unknown_requires_assessment` at evaluation | Held until the Blob upload path is tested and the `P23` prerequisites are in place (`DMS-MODE`, `BACKUP-BLOB-PATH`) |
| Azure DMS online | `P24` | `unavailable` | Needs the `FULL` recovery model and an unbroken log chain. Both databases are `SIMPLE` (`DMS-MODE`) |
| MI Link | `P08` | `unavailable` | SQL Server 2014 is below the 2016 floor (`MI-LINK-VERSION`), and Express is outside Enterprise, Standard and Developer (`MI-LINK-HOST`) |
| Log Replay Service | `P09` | `unavailable` | Needs `FULL` recovery and a continuous log chain |
| Transactional replication | `P13` | `unavailable` | The publisher must be SQL Server 2016 or later (`REPL-PUBLISHER`) |
| Native backup and restore | `P10` | `unknown_requires_assessment`, not chosen | Simple and offline, but the stated orchestration is DMS |
| BACPAC and SqlPackage | `P11` | `unknown_requires_assessment`, fallback | Transport not stated, and a full-size import is untested |

### Unknowns the partner must resolve

| Unknown | Why it matters | Closed by | When |
|---|---|---|---|
| Performance baseline not measured | The tier and vCores cannot be certified (`MI-TIER`) | `COM-003`, `COM-007`: 7-day baseline and an approved sizing record | Week 2 |
| Blob upload path untested | Holds the DMS staging route, native restore and BACPAC (`BACKUP-BLOB-PATH`) | `P23-004`: HTTPS upload test at the largest database size, transfer speed recorded | Week 2 |
| Fit inside the 1 hour window | Unproven | `P23-008`, `COM-008`: timed rehearsals | Week 4 |
| `TraceFlags` warning | Could block Managed Instance if a flag is unsupported | `P23-002`: list the flags and check support | Week 2 |
| 17 logins, types not stated | DMS may skip Windows logins unless enabled | `COM-002`, `COM-004`: inventory by type, with remediation scripts | Week 2 |
| Entra support in the data-access stack | `System.Data.SqlClient` appears 31 times and sets the size of the website change | `COM-009`: Modernize CLI plan and execution | Weeks 2 and 3 |
| Express as a DMS backup source | The knowledge base does not address it. The reference run restored Express backups through DMS offline | `COM-001`, `P23-002`: confirm in the first rehearsal | Week 4 |
| SQL Server 2014 ESU enrolment | Catalyst reports the status as `Unknown`. ESU needs Azure Arc and runs to 13 July 2027 if the cutover slips | `COM-001`: Contoso confirms cover until the cutover | Week 1 |
| Website hosting target | The recommendation covers the database only | Closed here: App Service (Windows), kept on .NET Framework 4.7.2 | Week 1 |
| Managed Instance and DMS in Sweden Central | Availability not verified for the production subscription | `COM-003`: confirm and record | Week 1 |
| Local OS environment access in `OrdersRepository.cs` | Flagged by the code scan, not tied to SQL Server | `COM-009`: the partner App Dev reads it during the Modernize CLI work | Week 2 |

The recommendation rests on eight assumptions, and the partner challenges any that production data contradicts.

- Both databases move together to one Managed Instance, so the cross-database view still resolves.
- "No continuous log chain" under `SIMPLE` recovery counts as `CHAIN_BROKEN`.
- Scope and size come from the discovery counts: 2 user databases, the largest 6 MB.
- No CLR assemblies exist, so the CLR permission set does not apply.
- The website stays on ASP.NET MVC 5 and .NET Framework 4.7.2 in this wave.
- The Entra-only Managed Instance policy is firm, so the website moves to managed identity.
- The Catalyst `ConditionallySuitable` rating for Azure SQL Database does not override the rules.
- No cost estimate exists. Azure Hybrid Benefit applies only if Software Assurance is held, which is not stated.

> [!WARNING]
> **Largest risk.** The backup staging route to Azure Blob is untested and the one-hour Sunday window is unrehearsed. A failed upload or a long rehearsal would push the cutover past its window. Weeks 2 and 4 retire both.

## 4. Master schedule

Weeks run Monday to Sunday and count from kickoff. The durations are planning proposals sized for a two-database estate of 12 MB, and Contoso and the partner confirm them at kickoff.

![Partner delivery schedule: 5 weeks, 4 phases](../media/migration-gantt.svg)

*Figure 4. Five weeks in four phases. The cutover is the Sunday that closes week 4, and week 5 holds validation sign-off and hypercare.*

| ID | When | Milestone | Depends on | Owner | Exit criteria |
|---|---|---|---|---|---|
| `M1` | W1 Fri | Assessment pack accepted | Kickoff, access | Partner DBA | Azure SQL assessment rated, code report filed, recommendation re-run, baseline plan issued |
| `M2` | W2 Fri | Landing zone ready | `M1` | Partner Cloud/Net | Managed Instance `Succeeded`, private, Entra only. Private storage up. `Microsoft.DataMigration` registered. Upload test recorded with speed |
| `M3` | W3 Wed | Application ready on Azure | `M2` | Partner App Dev | Pull request approved by a second reviewer, build green, deployed behind the waiting page, Easy Auth sign-in works |
| `M4` | W3 Fri | Register ready for rehearsal | `M1` to `M3` | Partner DBA | Every blocking item confirmed with production evidence, or owned with a date before `M7` |
| `M5` | W4 Wed | Timed rehearsals pass | `M2` to `M4` | Partner DBA | Two rehearsals under 15 minutes from freeze to validated. Rehearsal wave cancelled, not signed off |
| `M6` | W4 Thu | Rollback dry run accepted | `M5` | Partner Cloud/Net | Old site answers again on SQL Server 2014, migrated databases and DMS tracking removed, time recorded |
| `M7` | W4 Fri | Go/No-Go | `M4` to `M6` | Contoso Migration Lead | Human sign-off recorded, with the re-run register attached |
| `M8` | W4 Sun | Cutover | `M7` | Partner DBA | Freeze to validated under 15 minutes, write traffic opened after a clean pass B |
| `M9` | W5 Mon | Validation signed off | `M8` | Contoso Migration Lead | Two-pass `RowCount` verdict `Passed`, wave signed off once |
| `M10` | W5 Fri | Hypercare exit | `M9` | Contoso Migration Lead | Open items handed to Contoso operations, old server stopped and kept for 30 days |

RACI: R responsible, A accountable, C consulted, I informed.

| Activity | Partner DBA | Partner App Dev | Partner Cloud/Net | Security/IAM | Contoso Migration Lead |
|---|---|---|---|---|---|
| Discovery and assessments | R | C | A/R | C | I |
| Code assessment, plan, execution, review | C | A/R | I | C | I |
| Target and method decision | R | C | C | I | A |
| Landing zone and identities | C | C | A/R | R | I |
| Prerequisite register and evidence | R | R | R | R | A |
| Rehearsals and rollback dry run | A/R | R | R | I | C |
| Go/No-Go | C | C | C | C | A/R |
| Cutover and validation | R | R | R | I | A |
| Hypercare and handover | R | R | R | C | A |

## 5. Prerequisite register and Go/No-Go gate

`generate-migration-prerequisite-plan` (knowledge base v1.11, path `P23`) lists 21 prerequisites: 12 common (`COM-001` to `COM-012`) and 9 for the path (`P23-001` to `P23-009`). It ran twice. The baseline plan on 5 December 2026 had 0 confirmed, 20 unknown and 1 not applicable. The plan with evidence had 8 confirmed, 10 unknown, 3 not applicable and 0 missing, after 20 evidence records (18 verified, 2 reported), each with a sha256. All of those records come from the demo environment, so they prove the rehearsal and not production. The partner collects the same evidence from production.

Owners use the roles of this plan: DBA is Partner DBA, App is Partner App Dev, Cloud is Partner Cloud/Net, Sec is Security/IAM, and Lead is the Contoso Migration Lead.

### Common prerequisites

| ID | Prerequisite | Owner | Required evidence and sha256 | Baseline | Reference run | Close before production Go |
|---|---|---|---|---|---|---|
| `COM-001` | Exact source version, build, edition, OS, location | DBA | Sanitized inventory export and version and build query | unknown | unknown | Record exact build, edition and OS. Confirm Express as a DMS backup source and the ESU status |
| `COM-002` | Feature and instance-object inventory | DBA | Assessment export plus signed exception list. `EV-001`, `EV-002` `f1482910e8f6` | unknown | confirmed | Re-run on production, add 17 logins by type. The signed exception list stays open |
| `COM-003` | Region, tier, sizing, capacity | Cloud | Approved sizing record and quota evidence. `EV-004` `701570164050` | unknown | unknown | Size the General Purpose tier from the 7-day baseline. Confirm region availability |
| `COM-004` | Least-privilege source, target and Azure roles | Sec | Sanitized role export. `EV-005` `eda66162bef6`, `EV-006` `33254b5bbb3f` | unknown | unknown | Export database permissions, finish the least-privilege review, type the target permissions |
| `COM-005` | Routing, DNS and firewall validation | Cloud | Timestamped tests from each hop. `EV-007` `612fb1431996`, `EV-008` `e4708d996583`, `EV-015`, `EV-016` | unknown | confirmed | Repeat from the production appliance, the DMS path and App Service |
| `COM-006` | Encryption and key inventory | Sec and DBA | Certificate metadata, escrow reference, test restore, never private keys. `EV-010` | unknown | unknown | Record backup encryption and Always Encrypted status. TDE is off |
| `COM-007` | Performance baseline and change rate | DBA | Query Store or DMV baseline and a measured transfer test. `EV-011`, `EV-014`, `EV-015` | unknown | unknown | 7-day baseline in Catalyst and a true peak change rate. The 130 orders in 24 hours is a daily total |
| `COM-008` | Downtime, RPO, RTO, go/no-go authority | Lead | Approved cutover acceptance criteria. `EV-013` `dc6f5368cc99`, `EV-020` `de6e715ca5a1` (reported) | unknown | unknown | Restate RPO as a duration. Approve acceptance criteria and the Go/No-Go authority |
| `COM-009` | Connection, driver and application dependencies | App | Dependency map and owner-approved switch plan. `EV-003` `2d6668f966ac`, `EV-006`, `EV-016` `bf1283a97bde`, `EV-019` `3c86c3713f4b` (reported) | unknown | unknown | Type the authentication model, finish the map, approve the switch plan, move the login to managed identity |
| `COM-010` | Technical and business validation | DBA | Approved test plan, expected results, sign-off roles. `EV-017` `1e274e786d45`, `EV-020` | unknown | confirmed | The approved test plan stays open. Re-run on production data |
| `COM-011` | Rollback method and decision point | Lead | Rehearsed rollback runbook and signed decision matrix. `EV-018` `c947f6453077`, `EV-020` | unknown | confirmed | The signed decision matrix stays open. Rehearse again in week 4 |
| `COM-012` | Owners and evidence register (not blocking) | Lead | Action register and evidence index. `EV-020` | unknown | confirmed | Keep the register current through hypercare |

### Path prerequisites for `P23`

| ID | Prerequisite | Owner | Required evidence and sha256 | Baseline | Reference run | Close before production Go |
|---|---|---|---|---|---|---|
| `P23-001` | Provision the target instance with tier, vCores, subnet | Cloud | `az sql mi show` returning `Succeeded`, with tier, vCores and subnet. `EV-004` | unknown | confirmed | Provision production. The first instance in a subnet needs about 2 hours |
| `P23-002` | Compatibility assessment, zero blocking findings | DBA | Report with zero blocking findings, instance-level T-SQL applied to the target. `EV-001`, `EV-002` | unknown | unknown | Resolve the `TraceFlags` warning, record zero blocking findings, apply the instance-level T-SQL |
| `P23-003` | Source sysadmin and migration-account roles | Sec | `IS_SRVROLEMEMBER('sysadmin')` returning 1, `az role assignment list`. `EV-005`, `EV-009` | unknown | confirmed | Repeat on production. `EV-005` covers the migration identity only |
| `P23-004` | One backup per file, Blob or SMB grant | Cloud | `RESTORE HEADERONLY` with one backup set per file, storage IAM export. `EV-005`, `EV-010`, `EV-014` `6037f418cce1` | unknown | unknown | Export the storage grant for the SQL Server service account. Run the HTTPS upload test |
| `P23-005` | Self-hosted integration runtime for SMB | Cloud | Runtime Running, `Test-NetConnection` on TCP 443 and 445 | unknown | not applicable | Applies only if SMB staging replaces Blob |
| `P23-006` | Register `Microsoft.DataMigration` | Cloud | `az provider show` returning `Registered`. `EV-012` `282306fa63c9` | unknown | confirmed | Register on the production subscription |
| `P23-007` | TDE certificate migration | DBA | `sys.certificates` on the target before the migration starts | not applicable | not applicable | Reopen only if TDE is enabled |
| `P23-008` | Outage window counted from migration start | Lead | Signed change request, restore duration from a dry run. `EV-015` `025f23ae955e` | unknown | unknown | Sign the change request, sized from the timed rehearsals |
| `P23-009` | Integration runtime auto-update (not blocking) | Cloud | Auto-update setting export | unknown | not applicable | Applies only with a self-hosted runtime |

> [!IMPORTANT]
> **Go/No-Go is a human sign-off.** The skill reports readiness, and a person says Go. The Contoso migration lead records the decision with the plan verdict beside it. The reference run recorded `go: human decision` in `05-freeze.json` with the verdict `unknown_requires_assessment` and 10 unknown items, because it was a demonstration. Production does not go that way.

The migration lead signs a Go only when five conditions hold.

1. No blocking prerequisite is `missing`.
2. Every blocking `unknown` is closed with production evidence, or the migration lead accepts it in writing with a reason.
3. The register is re-run with production evidence, and the output is attached to the decision.
4. Two timed rehearsals under 15 minutes and one rollback dry run sit in the register.
5. The signed change request counts the outage from the start of the migration (`P23-008`).

## 6. Workstream playbooks

### Azure Catalyst and discovery

Catalyst owns what runs in production: servers, SQL Server, databases, IIS and the waves. It does not read what the code does with its connection.

| Step | What the partner does | Exit evidence |
|---|---|---|
| Appliance | Install the appliance with the Physical scenario at the recommended 8 vCPU and 32 GB. The reference ran 4 vCPU and 16 GB and treats that as a risk. The installer turns off the Azure guest agent and blocks the metadata endpoint on purpose, so manage the appliance like an on-premises machine | Appliance heartbeat in Catalyst |
| Registration | Generate the key in the portal and register through the appliance configuration manager. One device-code sign-in by a person is required. The reference run scripted this through calls internal to Azure Migrate. They are not a supported interface, so the partner uses the documented portal path unless Contoso accepts the scripts | Appliance registered |
| Guest discovery | Add a Windows (non-domain) credential to the guest discovery list, then a SQL credential. Leave the guest discovery switch on Manual, as a physical appliance expects. Automatic belongs to VMware and Hyper-V, and on a physical appliance it raised error 952 on dependency analysis | Software inventory, SQL Server with both databases, IIS sites |
| Private Key Vault | Catalyst creates a Key Vault that tenant policy turns private. Add a private endpoint from the appliance network | Registration completes |
| Assessments | Run the Azure SQL assessment and the web app (IIS) assessment. Expected readings: Managed Instance `Suitable` with a `TraceFlags` warning, SQL Database `ConditionallySuitable` (`CrossDatabaseReferences`, `ServiceBroker`), SQL Server on Azure VM `Suitable`. Re-run sizing on the 7-day baseline, because the first assessment is sized `AsOnPremises` | Assessment rated, baseline filed |
| Wave plan | Generate the `PaaSPreferred` wave plan. The reference wave is `Wave1-WavePlan_contoso-orders-sql_PaaSPreferred`, `ReadyForExecution` | Wave ready |

The wave has seven steps: Go decision (approval), Freeze (manual), Backup (manual), Migrate the databases (Catalyst and Azure DMS), Switch over (manual), Validate (SQL skill), Close (approval).

> [!WARNING]
> **Never sign off a rehearsal wave.** A completed Catalyst wave run locks for good. In a rehearsal, stop before the final approval, cancel the run (wave, Execution runs, Cancel) and reset the estate. Only the production run signs off.

### Modernize CLI and application

Modernize CLI reads the code, not the servers or anything inside SQL Server. It works in an isolated git worktree of the tag `legacy-2014`, never on `main`, through the launcher `scripts/modernize.ps1`. The launcher clears the `COPILOT_*` variables that cause an SDK protocol mismatch, and it installs .NET AppCAT from an internal NuGet feed when nuget.org is blocked. The build workstation needs the Visual Studio Build Tools with the web build tools and the .NET Framework 4.7.2 targeting pack.

| Step | Action | Result and gate |
|---|---|---|
| Assess | `modernize assess --source . --format markdown --no-tty` | 5 findings, 0 mandatory blockers, effort Medium. Occurrences: `System.Data.SqlClient` 31, SQL connection 1, local OS access 1, connection strings without configuration builders 1, static content 1 |
| Plan | `modernize plan create` with a prompt built from the Step 3 recommendation, `--plan-name to-azure --language dotnet --assess-file-path` the aggregate report | Targets Managed Instance. Without the recommendation, Modernize CLI defaults to Azure SQL Database, the target the rules rule out |
| Baseline | Task `000-setup-baseline` freezes 19 test cases | The reference run stopped here: no unit test project exists, so `passUnitTests` stays false. Add a test project or accept the frozen cases in writing |
| Execute | `modernize plan execute --plan-name to-azure` on a branch `modernize/to-azure-<date>` | `Microsoft.Data.SqlClient` 6.0.2 and `Azure.Identity` replace `System.Data.SqlClient`. The SQL login and password leave `Web.config`. The connection string uses `Authentication=Active Directory Managed Identity` |
| CVE remediation | Task `003-security-cve-remediation` | `System.Security.Cryptography.Pkcs` 8.0.1 moves to 8.0.2, which clears 2 CVEs. The reference run scanned 41 packages and left 0 |
| Easy Auth fix | One line in `Global.cs` | Entra Easy Auth gives `NameIdentifier` but not the legacy ACS claim, so `@Html.AntiForgeryToken()` throws on the home page without it |
| Review | Pull request from `modernize/to-azure` into `main` | Reference pull request #3: 15 files, 524 lines added, 70 removed. A second reviewer approves it, because GitHub does not let an author approve their own pull request |
| Deploy | Kudu zip deploy with a Microsoft Entra token, not a publishing password | The site stays behind the waiting page until the cutover. Easy Auth guards every page except `/Home/Health` |

```diff
 protected void Application_Start()
 {
+    // App Service Entra Easy Auth provides NameIdentifier without the legacy ACS identityprovider claim.
+    AntiForgeryConfig.UniqueClaimTypeIdentifier = ClaimTypes.NameIdentifier;
+
     ViewEngines.Engines.Clear();
```

> [!NOTE]
> **Two defaults the partner overrides.** The Modernize CLI dashboard recommends Azure SQL Database and an upgrade to .NET 10. The first is wrong for this workload, and Contoso declined the second for this wave. A first managed identity sign-in also needs binding redirects for `Azure.Core` and `Azure.Identity` on .NET Framework, or it throws a `FileLoadException`. The redirects ship in the pull request.

### Azure DMS offline cutover and validation runbook

The benchmark column comes from the reference run of 5 December 2026. T+0 is the freeze.

| Step | What happens | Gate | Benchmark |
|---|---|---|---|
| 0. Go confirmed | The Contoso migration lead confirms the Go and records it with the plan verdict | Recorded before the freeze | Before T+0 |
| 1. Freeze | Maintenance page on the old IIS site, background activity stopped, no user session on the databases | 0 open sessions | T+0 |
| 2. Backups | Full backup of each database `WITH CHECKSUM`, then `RESTORE VERIFYONLY`. One file per database, each in its own folder | `RESTORE HEADERONLY` shows one backup set per file | T+2 min 34 s, upload included |
| 3. Private upload | Upload with a Microsoft Entra token over the private endpoint. Public access is disabled and shared keys are off, so no key or SAS token exists | Both folders readable by the instance | Inside step 2 |
| 4. Azure DMS offline | Start the migration through ARM, `Microsoft.DataMigration/databaseMigrations`, API `2025-06-30`, `authType: ManagedIdentity`. The Managed Instance reads each folder with its system-assigned identity | Both databases `Online` | T+5 min 34 s, restore 3 min 00 s |
| 5. Roles and switch-over | Give the website identity read, write and execute on `ContosoOrders` and read on `ContosoArchive`. Set the connection string. Keep the waiting page up | Health page answers | T+8 min 47 s |
| 6. Validate | `validate-post-migration-data`, `RowCount` profile, quiesced. Pass A and pass B on source and target | Verdict `Passed` | T+12 min 45 s, one pass |
| 7. Open | Remove the waiting page and record the time | Health page shows Azure SQL Managed Instance | Plan target under 15 min |

The restore step uses the ARM request body below. The `lastBackupName` field names one backup file per database.

```json
{
  "properties": {
    "kind": "SqlMi",
    "sourceDatabaseName": "ContosoOrders",
    "offlineConfiguration": { "offline": true, "lastBackupName": "<backup file>" },
    "backupConfiguration": { "sourceLocation": { "fileStorageType": "AzureBlob", "azureBlob": {
      "authType": "ManagedIdentity",
      "identity": { "type": "SystemAssigned" },
      "blobContainerName": "backups/ContosoOrders",
      "storageAccountResourceId": "<storage account resource id>" } } }
  }
}
```

> [!NOTE]
> **Why the portal wizard fails.** The wizard runs in a browser outside the VNet. A storage account with `publicNetworkAccess: Disabled` and `allowSharedKeyAccess: false` gives that browser no way to list containers. The ARM call with a managed identity needs no SAS token, no storage key and no self-hosted integration runtime.

> [!IMPORTANT]
> **Validate before you open.** In the reference run the website went live at T+8 min 47 s and the single validation snapshot came 3 min 58 s later. All 23,814 rows in 5 tables matched with 0 difference, yet `validate-post-migration-data` reported the wave as not signed off: the target had accepted writes, and one capture cannot show that it stayed unchanged. The partner reverses the order. With the waiting page up, the target takes no writes, so pass A and pass B on source and target prove stability. Opening write traffic waits for a clean pass B.

## 7. Decisions, risks and rollback

### Architecture decisions

| ADR | Decision | What it means for the partner |
|---|---|---|
| 0001 | All resources in Sweden Central | Confirm Managed Instance and DMS availability on the production subscription |
| 0002 | Smallest VMs: server 2 vCPU and 4 GB, appliance 4 vCPU and 16 GB, auto-shutdown at 20:00 | Reference sizes. Size the appliance at 8 vCPU and 32 GB |
| 0003 | Private network: no public IP, inbound Internet denied, Bastion Developer, Managed Instance Entra only, storage private endpoint, no IP filtering on App Service | Keep the same private design in production |
| 0004 | Managed Instance on the free offer: 4 vCores, 64 GB, 720 vCore-hours a month for 12 months, Entra only | A reference cost lever, not a production size. The baseline sets the tier |
| 0005 | Modernize CLI runs on a workstation, with no developer VM | Provide a build workstation and use `scripts/modernize.ps1` |
| 0006 | Follow the tenant governance, never bypass it | No opt-out tags. Storage and Key Vault stay private. No secret in any file |
| 0007 | The appliance runs without the Azure guest agent | Run Command and extensions do not work on it. Manage it through the console |
| 0008 | Website code lives in `app/ContosoOrders` and in the customer repository `contoso-orders`, tagged `legacy-2014` | Modernize CLI works in a worktree of the tag, never on `main` |
| 0009 | Catalyst project and appliance registration by script | The calls are not a supported interface. The portal path stays the fallback |

### Risk register

| Risk | Impact | Mitigation | Owner |
|---|---|---|---|
| Tenant governance deletes the Bastion RDP rule for platform address 168.63.129.16 | No console access to the VMs | Re-apply the rule (the reference `Start` phase does it) and check it before each rehearsal. Script through Run Command | Partner Cloud/Net |
| Key Vault and storage turn private by policy | The portal DMS wizard cannot list containers. Appliance registration could fail on the private vault | DMS through ARM with a managed identity, Entra tokens for uploads, private endpoint to the vault. Never use the opt-out tag | Partner Cloud/Net, Security/IAM |
| Appliance below the recommended size | Slow or failing discovery | Size it at 8 vCPU and 32 GB from day 1 | Partner Cloud/Net |
| DMS offline runs through the API, and preview features are accepted | Behaviour tied to API `2025-06-30`, no portal fallback | Pin the version, keep the request body under change control, rehearse twice | Partner DBA |
| Managed Instance provisioning | The first instance in a subnet took 1 h 58 min for the virtual cluster. Creation is denied unless Entra-only at creation. The service manages the subnet NSG and route table | Start on the first day of week 2, create Entra-only, never redeploy the subnet rules | Partner Cloud/Net |
| Easy Auth claim and binding redirects | HTTP 500 on the home page, or `FileLoadException` on `Azure.Core` at first sign-in | `Global.cs` line and redirects in the pull request. Integration test on App Service in the rehearsal. Event log in Kudu: `LogFiles/eventlog.xml` | Partner App Dev |
| Upload path untested, window unrehearsed | The largest risk of the recommendation: the cutover passes its window | Upload test in week 2, timed rehearsals in week 4, fallback to SQL Server on Azure VM | Partner DBA |
| 17 logins of unknown type, `TraceFlags` warning | DMS may skip Windows logins. An unsupported flag could block the target | Inventory by type and list the flags in weeks 1 and 2 | Partner DBA |
| SQL Server 2014 ESU unknown | If the cutover slips, ESU needs Azure Arc and runs to 13 July 2027 | Contoso confirms the status in week 1 and holds the date | Contoso Migration Lead |

### Rollback plan

Before the website switches to Azure, the old server stays untouched and frozen. If restore or validation is not green 30 minutes into the window, the partner rolls back, which leaves 30 minutes of the 1 hour RTO to bring the old site back. The reference implementation is `demo.ps1 -Phase Reset`, about 2 minutes on the reference estate. It returns the old website online with its SQL login on SQL Server 2014, puts the new website back on its waiting page, deletes the migrated databases and the DMS tracking resources from the Managed Instance, checks that the old website answers, and keeps the evidence in `07-rollback.json`. The reference run rolled back on 4 December and the old website answered again.

The last reversible point is the moment write traffic opens on Azure. Before it, the source holds every order. After it, a rollback would discard orders written on the Managed Instance, which is why validation comes first. After a successful cutover, the old server stays stopped, not deleted, for 30 days.

### Partner handover sign-off

| Deliverable | Accepted by | Name | Date |
|---|---|---|---|
| Landing zone and private networking (`M2`) | Partner Cloud/Net | | |
| Assessment pack, recommendation, prerequisite register (`M1`, `M4`) | Partner DBA | | |
| Application pull request and deployment (`M3`) | Partner App Dev | | |
| Identities, roles and policy evidence (`COM-004`, `P23-003`) | Security/IAM | | |
| Rehearsals and rollback dry run (`M5`, `M6`) | Partner DBA | | |
| Go/No-Go decision (`M7`) | Contoso Migration Lead | | |
| Cutover and validation sign-off (`M8`, `M9`) | Contoso Migration Lead | | |
| Hypercare exit and handover (`M10`) | Contoso Migration Lead | | |

The evidence behind each fact lives in the repository: [recommendation](../../artifacts/03-recommendation.md), [baseline prerequisite plan](../../artifacts/03-prerequisite-plan.md), [prerequisite plan with evidence](../../artifacts/03-prerequisite-plan-with-evidence.md), [evidence register](../../artifacts/03-evidence/index.md), [code insights](../../artifacts/02-code-insights/index.md), [modernization plan](../../artifacts/04-modernization-plan/plan.md) and the [cutover runbook](../08-cutover-runbook.md).
