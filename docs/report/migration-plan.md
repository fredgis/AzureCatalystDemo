# Contoso Orders: Azure SQL & Application Migration Project Plan

Delivery Blueprint, Schedule, Prerequisite Gate & Cutover Runbook (Project CONTOSO-AZMIG-2026)

## Document control

| Field | Value |
|---|---|
| Project ID | CONTOSO-AZMIG-2026 |
| Version | 1.0 (Ready for Kickoff) |
| Date | December 2026 |
| Customer | Contoso Ltd |
| Delivery Partner | Microsoft Solutions Partner, Data & App Modernization Practice |
| Customer Sponsor | IT Director, Contoso Ltd |
| Delivery Lead | Partner Engagement Manager |
| Lead Architect | Principal Cloud Solution Architect |
| Classification | Customer Confidential |

| Version | Date | Change | Author |
|---|---|---|---|
| 0.9 | December 2026 | Draft issued for Contoso review | Partner Engagement Manager |
| 1.0 | December 2026 | Scope, schedule, gates and runbook baselined for kickoff | Principal Cloud Solution Architect |

## 1. Executive summary and engagement scope

### Business drivers

Contoso Orders is the order entry and customer history portal used by Contoso sales staff. It runs on one Windows Server, `CONTOSO-SQL14`, that hosts both IIS and SQL Server 2014 Express. Three conditions make that platform a risk Contoso wants to close in one planned change:

- SQL Server 2014 left extended support in July 2024. The server receives no security patches, and enrollment in Extended Security Updates (ESU) is unconfirmed.
- The website signs in to the database with the SQL login `contoso_app`, and its password sits in plain text in `Web.config`. The application also carries two known CVEs in `System.Security.Cryptography.Pkcs` 8.0.1.
- IIS and SQL Server share a 2 vCPU, 4 GB machine with no high availability and no offsite backup schedule. One fault stops both the website and the data.

### Target state

The Partner moves both databases to Azure SQL Managed Instance (General Purpose, Microsoft Entra authentication only) and the website to Azure App Service on Windows, both in Sweden Central and reachable only over private networking. The website reaches the database with its system-assigned managed identity, and Contoso staff sign in through Microsoft Entra ID with App Service authentication (Easy Auth). The website stays on ASP.NET MVC 5 and .NET Framework 4.7.2 in this wave. One Sunday offline window moves the data. `CONTOSO-SQL14` stays untouched for rollback, then remains stopped for 30 days.

### Engagement SLA and delivery targets

| Measure | Target | Basis |
|---|---|---|
| Planned downtime | 1 hour maximum in a Sunday offline window. Plan target under 15 minutes | Cutover acceptance criteria (COM-008) |
| RPO | 0. The application is frozen before the final backup, so no order is lost | COM-008 |
| RTO | 1 hour. Service is back on Azure or, after a rollback, on `CONTOSO-SQL14` | COM-008 |
| Rollback trigger | Decision point at T+30 minutes. If restore or validation is not green, the Partner reverts | COM-011 |
| Secrets | No password, storage key, SAS token or SQL login in code, configuration or pipelines | Contoso requirement |
| Network exposure | No public database endpoint. Private endpoints only. Storage has `publicNetworkAccess: Disabled` and `allowSharedKeyAccess: false` | Contoso requirement |
| Identity | Microsoft Entra authentication only on Azure SQL Managed Instance and on App Service | Contoso requirement |
| Region | Sweden Central | Contoso requirement |

### Scope and assumptions

| In scope | Out of scope | Delivery assumptions |
|---|---|---|
| Discovery and assessment of `CONTOSO-SQL14` with Azure Catalyst, including a 7-day performance baseline | Upgrade from .NET Framework 4.7.2 to .NET 10 or any framework rewrite | Contoso provides an Azure subscription with Sweden Central quota for one General Purpose SQL Managed Instance before kickoff |
| Azure landing zone in Sweden Central: networks, private DNS, SQL Managed Instance, App Service, storage, DMS, Bastion | Schema redesign or removal of the cross-database view | Contoso provides sysadmin on SQL Server, administrator access to `CONTOSO-SQL14` and the application repository by Day 2 |
| Migration of `ContosoOrders` and `ContosoArchive` to one SQL Managed Instance with Azure DMS offline | Commercial licensing and pricing (Azure Hybrid Benefit, reservations) until the 7-day sizing closes | A private network path (peering, VPN or ExpressRoute) joins the Contoso network and Azure |
| Website remediation: managed identity, `Microsoft.Data.SqlClient`, CVE fix, Easy Auth, deployment | Other Contoso workloads and the Contoso datacenter network | Contoso business owners accept one Sunday window of up to 1 hour |
| Dress rehearsal, rollback test, CAB approval, Sunday cutover and validation | Deleting `CONTOSO-SQL14` before the 30-day retention ends | The Contoso Change Authority meets on Thursday of Week 3 |
| Five-day hypercare, operations handover and decommission schedule | ESU enrollment, unless the cutover slips beyond plan | Contoso accepts preview features in Azure Catalyst and the Modernize CLI |

## 2. Project governance, team organization and RACI

### Delivery organization

| Team | Role | Responsibility |
|---|---|---|
| Contoso | IT Director (Customer Sponsor) | Approves scope and gates G1, G2 and G4. Resolves escalations |
| Contoso | DBA and Operations Lead | Source access, login audit, cutover witness, operations handover owner |
| Contoso | Change Authority (CAB) | Approves the change request and signs gate G3 |
| Partner | Engagement Manager | Plan, RAID log, steering, CAB package, cutover coordination |
| Partner | Lead Architect (Principal Cloud Solution Architect) | Design authority, decision log, technical sign-off at each gate |
| Partner | Data Modernization Lead (DBA) | Catalyst, assessments, SQL Managed Instance, DMS, backups, validation, rollback execution |
| Partner | Application Modernization Engineer | Modernize CLI, pull request, App Service deployment, smoke tests |
| Partner | Azure Cloud and Network Architect | Bicep landing zone, private endpoints, DNS, connectivity, appliance network |
| Partner | Security and IAM Reviewer | Role assignments, Entra-only controls, Easy Auth, pull request security review |

### Governance cadence

| Forum | When | Participants | Output |
|---|---|---|---|
| Kickoff | Mon 11 Jan (Week 1) | Sponsor, Contoso DBA, Partner leads | Scope, access and calendar confirmed. This plan baselined |
| Steering Committee | Weekly, Friday | Sponsor, Engagement Manager, Lead Architect | Gate decisions G1 and G2, RAID review, change control |
| Technical stand-up | Tuesday and Thursday, 30 min | Partner pod leads, Contoso DBA | Progress, blockers, evidence collected |
| CAB change approval | Thu 28 Jan (Week 3) | Change Authority, Engagement Manager | Approval of the Sunday change request |
| T-48h Go/No-Go board | Fri 29 Jan (Week 3) | Sponsor, Change Authority, Contoso DBA, Partner leads | Gate G3 decision, recorded in the change record |
| Hypercare check-in | Daily, Mon 1 to Fri 5 Feb (Week 4), 15 min | Operations Lead, Data Modernization Lead, Application Modernization Engineer | Health, incidents, handover progress |

### RACI by deliverable

| Deliverable | SPN | DBA | CAB | EM | LA | DML | AME | CNA | SIR |
|---|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|
| Project plan and governance | A | C | I | R | C | I | I | I | I |
| Access, IAM and network readiness | I | C | I | A | C | I | I | R | R |
| Catalyst appliance, discovery and baseline | I | C | | I | A | R | | R | |
| Code assessment report | | I | | I | A | C | R | | C |
| Target sizing and recommendation record | C | C | | I | A | R | I | C | C |
| Landing zone, SQL MI and private endpoints | I | I | | I | A | C | | R | C |
| Modernized application and peer-reviewed pull request | | C | | I | A | C | R | | C |
| App Service deployment and connectivity proof | | C | | I | A | C | R | R | C |
| Prerequisite readiness register | I | C | I | A | C | R | R | R | R |
| Dress rehearsal and rollback test report | I | C | I | I | A | R | R | C | I |
| CAB change request and Go/No-Go decision | C | C | A | R | C | I | I | I | I |
| Production cutover and validation record | I | C | I | A | C | R | R | R | I |
| Hypercare report and operations handover | I | A | I | R | C | R | R | C | C |

SPN Contoso Sponsor, DBA Contoso DBA and Operations Lead, CAB Contoso Change Authority, EM Engagement Manager, LA Lead Architect, DML Data Modernization Lead, AME Application Modernization Engineer, CNA Cloud and Network Architect, SIR Security and IAM Reviewer. R Responsible, A Accountable, C Consulted, I Informed.

## 3. Current state assessment and target architecture

### As-is workload inventory

The inventory comes from the pre-engagement discovery and the DBA interview. Phase 1 re-validates each item with the Catalyst appliance and the Modernize CLI scan, and the readiness register in section 6 tracks the evidence.

| Component | Current state | Migration impact |
|---|---|---|
| Host | `CONTOSO-SQL14`, Windows Server 2019 Datacenter, 2 vCPU, 4 GB RAM, private address `10.10.1.10`, no public IP | Single server for IIS and SQL. No high availability |
| SQL Server | SQL Server 2014 SP3 Express, build `12.3.6024.0`, TCP 1433, mixed authentication, 17 logins | Support ended July 2024, ESU unconfirmed. Express edition rules out MI Link |
| Databases | `ContosoOrders` (4 tables, `dbo.usp_CreateOrder`) and `ContosoArchive` (1 table), about 12 MB combined, compatibility level 120 | Small data set. Both databases land on one instance |
| Recovery and encryption | `SIMPLE` recovery, no continuous log chain, no TDE | Offline migration only. No certificate to move |
| Cross-database view | `dbo.vCustomerHistory` reads `ContosoArchive.dbo.ArchivedOrders` by a three-part name | Rules out Azure SQL Database and Fabric SQL. Supported on SQL Managed Instance |
| Service Broker | Enabled on both databases, same instance only, no cross-instance messaging | Supported on SQL Managed Instance. Blocks Azure SQL Database |
| Web tier | IIS 10, ASP.NET MVC 5 on .NET Framework 4.7.2, ADO.NET in `OrdersRepository.cs` with 31 `System.Data.SqlClient` references | Move to `Microsoft.Data.SqlClient` 6.0.2 |
| Credentials and dependencies | SQL login `contoso_app` with a plaintext password in `Web.config`. 2 NuGet CVEs in `System.Security.Cryptography.Pkcs` 8.0.1 | A managed identity replaces the login, because the Entra-only target refuses SQL logins. The CVEs clear with 8.0.2 |
| Usage and absent features | Light workload, about 130 new orders per 24 hours, no latency, IOPS or read-scale requirement. FILESTREAM, FileTable, PolyBase, MSDTC, CLR, linked servers, SQL Agent jobs, SSIS, SSRS and SSAS are absent | General Purpose tier, certified by the 7-day baseline. No object remediation beyond logins |

### Architecture views

![Figure 1. Current state: one server hosts IIS and SQL Server 2014 Express](../media/architecture-before.svg)

![Figure 2. Migration flow: assessment, modernization, backup, restore and validation. The delivery workstation runs the Modernize CLI and the SQL migration skills](../media/architecture-during.svg)

![Figure 3. Target state: App Service and SQL Managed Instance in Sweden Central, private and Entra only](../media/architecture-after.svg)

### Target Azure landing zone, bill of materials

| Component | Specification | Purpose |
|---|---|---|
| Virtual networks, peering and private DNS | Contoso source network `10.10.0.0/16` (servers and appliance subnets). Azure target network `10.20.0.0/16` (SQL Managed Instance, App Service integration and private endpoint subnets). VNet peering joins them. Private DNS zone `privatelink.blob.core.windows.net` is linked to both networks | Private path between source and target. Resolves the storage private endpoint from `CONTOSO-SQL14` and SQL Managed Instance |
| Azure SQL Managed Instance | General Purpose (`GP_Gen5`), 4 vCores, 64 GB storage, delegated subnet with NSG and route table, public endpoint disabled, TLS 1.2, Microsoft Entra only, system-assigned identity | Target for both databases. Tier certified by the 7-day baseline |
| App Service | Windows plan, regional VNet integration, HTTPS only, Entra Easy Auth (`/Home/Health` excluded), system-assigned managed identity, basic publishing credentials disabled | Hosts the modernized website |
| Private storage | Standard LRS, `publicNetworkAccess: Disabled`, `allowSharedKeyAccess: false`, Blob private endpoint, container `backups` | Backup staging with Entra tokens only, no keys or SAS |
| Azure Database Migration Service | `Microsoft.DataMigration/SqlMigrationServices` in Sweden Central | Offline restore to SQL Managed Instance |
| Azure Bastion | Developer SKU | Administrative access to the servers without a public IP |
| Azure Catalyst appliance | Physical appliance, Windows Server 2022, 8 vCPU, 32 GB RAM, subnet `10.10.2.0/24`. WinRM 5985 and 5986 and SQL 1433 allowed to `CONTOSO-SQL14` only. Outbound HTTPS to Azure | Discovery, assessments, baseline. Private endpoint to the Key Vault that Catalyst creates |
| Role assignments | SQL Managed Instance identity: Storage Blob Data Reader on `backups` and Directory Readers. Migration identity: Storage Blob Data Contributor, Contributor on the instance and storage, Reader on the resource group | Least privilege for restore and Entra login creation |

## 4. Migration strategy, target decision and tooling methodology

### How the three tools work together

| Tool | Role in this project | Hands off to |
|---|---|---|
| [Azure Catalyst](https://learn.microsoft.com/en-us/azure/migrate/migrate-services-overview?view=migrate) | Discovery, Azure SQL and IIS assessments, 7-day performance baseline, `PaaSPreferred` wave plan, and orchestration of Azure DMS offline through a seven-step wave | Assessment facts feed the SQL migration skills. The wave plan becomes the cutover runbook |
| [GitHub Copilot Modernize CLI](https://learn.microsoft.com/en-us/azure/developer/github-copilot-app-modernization/overview) | .NET code assessment, modernization plan, managed identity transformation for SQL Managed Instance, CVE remediation, pull request. It reads code, not servers | Takes the target decision from the SQL skills so the plan aims at SQL Managed Instance. Delivers a reviewed pull request to the deployment step |
| [Microsoft SQL migration skills](https://github.com/microsoft/microsoft-sql/tree/main/plugins/microsoft-sql-migration) | `recommend-migration-path` selects target and method. `generate-migration-prerequisite-plan` builds the readiness register. `validate-post-migration-data` runs the quiesced validation | Recommendation drives the Catalyst wave and the Modernize plan. The prerequisite plan feeds gate G3. The validation report feeds the wave approval |

The order is fixed: Catalyst facts, then the recommendation, then the code plan, then the wave. The Modernize CLI defaults to Azure SQL Database and a .NET 10 upgrade. The Partner overrides both: the first is excluded by the workload, and Contoso declined the second for this wave.

### Target and method recommendation

The selected path is Azure SQL Managed Instance with Azure DMS offline (method `P23`, control plane `azure-migrate`), General Purpose tier, certified after the 7-day baseline. The contingency path is SQL Server on Azure VM with native backup and restore, used if the Blob upload path cannot be proven or if Contoso withdraws the managed PaaS requirement. Gate G1 confirms this as the working path. It stays provisional, with confidence low, until the baseline and the upload test close at gate G2.

#### Target eligibility matrix

| Target | Result | Reason |
|---|---|---|
| Azure SQL Managed Instance | `eligible_with_remediation` | Cross-database queries and same-instance Service Broker are supported. Remediation: website login moves to managed identity, and the Catalyst `TraceFlags` warning is reviewed |
| SQL Server on Azure VM | `eligible` | Nothing eliminates it. Ranked below Managed Instance because it contradicts the managed PaaS requirement |
| Azure SQL Database | `unsupported` | `CrossDatabaseReferences` (three-part-name view) and `ServiceBroker`. Catalyst rates it `ConditionallySuitable`, but the rules govern and a refactor would reopen it |
| Fabric SQL database | `unsupported` | Service Broker is not supported and the workload uses it |
| Azure VMware Solution, Arc-enabled SQL MI, SQL Server container, Arc in-place | `excluded_by_preference` | Managed PaaS is required. No VMware or Kubernetes requirement. Intent is to migrate now |

#### Migration methods evaluated

| Code | Method | Verdict | Reason |
|---|---|---|---|
| `P23` | Azure DMS offline | Selected | Fits the Sunday offline window. One full backup per database. Works with `SIMPLE` recovery |
| `P24` | Azure DMS online | Ruled out | Needs `FULL` recovery and an unbroken log chain. Both databases are `SIMPLE` |
| `P08` | Managed Instance link | Ruled out | SQL Server 2014 is below the 2016 minimum, and Express edition is not supported |
| `P09` | Log Replay Service | Ruled out | Needs `FULL` recovery and a continuous log chain |
| `P13` | Transactional replication | Ruled out | The publisher must be SQL Server 2016 or later |
| `P10` | Native backup and restore | Held in reserve | Uses the same Blob route. Not chosen because DMS is the orchestration standard |

### Open discovery items to close in Phases 1 and 2

| # | Item | Why it matters | Closes in |
|---|---|---|---|
| 1 | 7-day Catalyst performance baseline: CPU, memory, IOPS, storage latency, log rate, with 20% headroom | Certifies the Managed Instance tier and vCores. The first assessment is sized as on-premises | 2.4 (G2) |
| 2 | HTTPS upload test from the source network to private Blob storage, with transfer speed recorded | Proves the backup staging route that DMS and native restore depend on. The storage private endpoint exists only after 2.1 | 2.3 (G2) |
| 3 | `TraceFlags` warning from the Catalyst assessment | An unsupported trace flag could block Managed Instance | 1.2 |
| 4 | Audit of the 17 logins by type | DMS can skip Windows logins. Sizes the login remediation | 1.2 |
| 5 | SQL Server 2014 ESU status, reported as Unknown by Catalyst | Defines the exposure if the cutover slips. ESU needs Azure Arc and runs to 13 July 2027 | 1.1 |
| 6 | Managed Instance and DMS capacity in Sweden Central | Quota and regional availability are unverified | 1.4 (G1) |

### Key technical architecture decisions

| ID | Decision | Rationale and control |
|---|---|---|
| DEC-01 | Deploy everything in Sweden Central | Contoso requires an EU region. Quota and service availability are verified in 1.4 |
| DEC-02 | Target one General Purpose SQL Managed Instance for both databases | The cross-database view and Service Broker exclude Azure SQL Database and Fabric SQL. Both databases stay on one instance so `dbo.vCustomerHistory` resolves unchanged |
| DEC-03 | Private networking and Entra-only authentication throughout | No public database endpoint, storage public access disabled, shared keys off, Easy Auth on App Service. Removes every standing credential |
| DEC-04 | Use a physical Catalyst appliance, with guest discovery on `Manual` and a private endpoint to the Catalyst Key Vault | A physical appliance expects manual guest credentials. `Automatic` belongs to VMware and Hyper-V and returns error 952 during dependency analysis. Tenant policy makes the Key Vault private, so the appliance network needs a private endpoint |
| DEC-05 | Run Azure DMS offline through ARM with a managed identity | Private keyless storage blocks container browsing in the portal wizard. The ARM API `2025-06-30` with `authType: ManagedIdentity` needs no SAS, storage key or self-hosted integration runtime |
| DEC-06 | Fix the Easy Auth anti-forgery claim in `Global.cs` and ship binding redirects for `Azure.Core` and `Azure.Identity` | Easy Auth supplies `NameIdentifier` but not the legacy ACS claim, so `@Html.AntiForgeryToken()` fails on the home page. Without the redirects, first managed identity sign-in throws `FileLoadException` on .NET Framework |
| DEC-07 | Keep ASP.NET MVC 5 on .NET Framework 4.7.2 in Wave 1 | A .NET upgrade is out of scope and Contoso declined it. It stays a candidate for a later wave under a separate scope |

## 5. Work breakdown structure, four-week project plan and Gantt chart

The plan runs four weeks from the proposed start on Monday 11 January 2027, which Contoso confirms at kickoff. Four phases end in four gates. The Sunday cutover is on 31 January, and hypercare runs Monday to Friday of Week 4. The critical path runs through 1.1, 1.2, 1.4, 2.1, 2.3, 2.4, 3.1 to 3.3 and 4.1 to 4.4.

### Phases, gates and exit criteria

| Phase | Weeks | Gate | Exit criteria |
|---|---|---|---|
| 1. Discover, assess and finalize architecture | Week 1 (11 to 15 Jan) | G1, Fri 15 Jan | Appliance reporting, baseline running, code scan accepted, sizing and recommendation confirmed, Sponsor signs scope |
| 2. Build landing zone, modernize code and close prerequisites | Week 2 (18 to 22 Jan) | G2, Fri 22 Jan | Landing zone live, pull request merged, website on App Service behind the waiting page, Blob upload and connectivity proven, tier certified |
| 3. Dress rehearsal, rollback test and Go/No-Go | Week 3 (25 to 29 Jan) | G3 Go/No-Go, Fri 29 Jan | Rehearsal under 15 minutes, rollback proven, validation passed, CAB approved, Change Authority signs Go |
| 4. Production cutover, validation and hypercare | Sun 31 Jan and Week 4 (1 to 5 Feb) | G4 Closure, Fri 5 Feb | Cutover validated and signed off, five days without Severity 1 or 2 incidents, operations handover accepted |

![Figure 4. Four-week WBS Gantt chart with gates G1 to G4 and the critical path](../media/migration-gantt.svg)

### Work breakdown structure

| WBS | Activity | Owner | Dates | Deliverable and acceptance |
|---|---|---|---|---|
| 1.1 | Kickoff, IAM and network access | Engagement Manager, Security and IAM Reviewer | Mon 11 to Tue 12 Jan | Access granted to source, repository and subscription. ESU status confirmed |
| 1.2 | Catalyst appliance, discovery and 7-day baseline start | Data Modernization Lead, Cloud and Network Architect | Tue 12 to Thu 14 Jan. Baseline Fri 15 to Thu 21 Jan | Appliance registered, SQL and IIS assessments run, login audit, `TraceFlags` review |
| 1.3 | Modernize CLI code assessment | Application Modernization Engineer | Wed 13 to Thu 14 Jan | Assessment report accepted: 0 mandatory blockers, 2 potential issues |
| 1.4 | Target sizing and recommendation confirmation (**G1**) | Lead Architect | Thu 14 to Fri 15 Jan | Approved sizing record and `recommend-migration-path` output |
| 2.1 | Bicep landing zone, SQL Managed Instance (about 2 hours to build) and private endpoints | Cloud and Network Architect | Mon 18 to Wed 20 Jan | Resources deployed, instance `Ready`, private DNS resolving, roles assigned |
| 2.2 | Modernize CLI transform and peer pull request review | Application Modernization Engineer | Mon 18 to Tue 19 Jan | `Microsoft.Data.SqlClient` 6.0.2, managed identity, CVE fix, Easy Auth fix, second reviewer approval |
| 2.3 | App Service deployment behind the waiting page, connectivity and Blob upload proof | Application Modernization Engineer, Cloud and Network Architect | Thu 21 to Fri 22 Jan | Website deployed, health check passes, upload through the private endpoint timed |
| 2.4 | Prerequisite closure and tier certification (**G2**) | Engagement Manager | Thu 21 to Fri 22 Jan | All G1 and G2 items in section 6 closed with evidence |
| 3.1 | End-to-end cutover dress rehearsal, timed under 15 minutes. Wave cancelled, never signed off | Data Modernization Lead | Mon 25 to Tue 26 Jan | Timed run recorded, both databases online, validation passed |
| 3.2 | Rollback dry run and recovery verification | Data Modernization Lead | Wed 27 Jan | Old website answers on SQL Server 2014, target reset to clean |
| 3.3 | CAB change request and Go/No-Go board (**G3**) | Engagement Manager | Wed 27 to Fri 29 Jan | Approved change record and signed Go decision |
| 4.1 | Sunday production cutover and two-pass quiesced validation | Data Modernization Lead | Sun 31 Jan | Validation `Passed` before write traffic opens |
| 4.2 | Wave sign-off and go-live | Engagement Manager | Sun 31 Jan to Mon 1 Feb | Catalyst wave approved. First business day confirmed |
| 4.3 | Five-day hypercare and monitoring | Operations Lead, Data Modernization Lead | Mon 1 to Fri 5 Feb | Daily check-in record, no Severity 1 or 2 incident |
| 4.4 | Operations handover and 30-day decommission schedule (**G4**) | Engagement Manager | Thu 4 to Fri 5 Feb | Handover accepted. Decommission date set for Tue 2 Mar 2027 |

## 6. Prerequisite readiness register and Go/No-Go gate

The register holds the 21 prerequisites generated by `generate-migration-prerequisite-plan` for the selected path: 12 common items (`COM`) and 9 items for the DMS offline method (`P23`). Status at the issue of this plan: 9 In Progress, 9 Open, 3 N/A. Each item closes only when its verification evidence is filed, and the Engagement Manager reports the count at every Steering Committee.

| ID | Requirement | Owner role | Required verification evidence | Gate | Status |
|---|---|---|---|---|---|
| COM-001 | Establish exact source version, build, edition, OS and hosting, and check them against the support floor of the selected path | Data Modernization Lead | Version and build query output, Catalyst inventory export | G1 | In Progress |
| COM-002 | Complete the feature and instance-object inventory: blockers, 17 logins by type, jobs, linked servers, configuration, trace flags | Data Modernization Lead | Catalyst assessment export, signed exception list | G1 | In Progress |
| COM-003 | Confirm subscription, region, tier, compute, storage, database limits, HA design and capacity headroom | Cloud and Network Architect | Approved sizing record, quota evidence for Sweden Central | G1 | Open |
| COM-004 | Assign least-privilege roles on source, target, Azure and Entra, including Directory Readers for the instance identity | Security and IAM Reviewer | Sanitized role assignment export, database permission export | G2 | Open |
| COM-005 | Validate routing, DNS, NSG rules and endpoints from each runtime: source to Blob, App Service to SQL on 1433, appliance to Catalyst | Cloud and Network Architect | Timestamped connectivity test from each hop | G2 | Open |
| COM-006 | Inventory TDE, backup encryption, Always Encrypted and key dependencies | Data Modernization Lead | Query output confirming no TDE and unencrypted backups | G1 | In Progress |
| COM-007 | Capture the 7-day baseline, backup and network throughput, and peak change rate to size the tier | Data Modernization Lead | Catalyst baseline report, measured upload test | G2 | Open |
| COM-008 | Agree downtime, RPO, RTO, freeze window and Go/No-Go authority | Engagement Manager | Acceptance criteria signed by the Sponsor | G1 | In Progress |
| COM-009 | Inventory connection strings, drivers, certificates, DNS aliases and integration endpoints. Define the traffic switch sequence | Application Modernization Engineer | Dependency map, owner-approved switch plan | G1 | In Progress |
| COM-010 | Define technical and business validation: row counts, cross-database view, sign-in, absence of secrets | Data Modernization Lead | Approved test plan with expected results | G2 | In Progress |
| COM-011 | Define the rollback method, last reversible point, decision deadline, retention and owner | Engagement Manager | Rehearsed rollback runbook, signed decision matrix | G3 | In Progress |
| COM-012 | Assign an owner to every open item and keep a dated evidence register | Engagement Manager | Action register, evidence index | G1 | In Progress |
| P23-001 | Provision the SQL Managed Instance with tier, vCores and dedicated subnet before creating the migration | Cloud and Network Architect | `az sql mi show` returns `provisioningState: Succeeded` with tier, vCores and subnet recorded | G2 | Open |
| P23-002 | Run a compatibility assessment on the source and resolve every blocking finding before the migration backup | Data Modernization Lead | Report with zero blocking findings, instance-level scripts applied on the target | G2 | In Progress |
| P23-003 | Grant `sysadmin` on the source. Grant the migration account Contributor on the instance and storage and Reader on the resource group | Security and IAM Reviewer | `IS_SRVROLEMEMBER('sysadmin')` returns 1, `az role assignment list` for the migration identity | G2 | Open |
| P23-004 | Stage each backup as its own file in Blob storage, never appending full and log backups to one media set | Data Modernization Lead | `RESTORE HEADERONLY` shows one backup set per file, storage IAM export | G2 | Open |
| P23-005 | Self-hosted integration runtime for backups on an on-premises SMB share | Cloud and Network Architect | Not applicable: backups stage in Azure Blob, so no runtime or share is used | None | N/A |
| P23-006 | Register the `Microsoft.DataMigration` resource provider | Cloud and Network Architect | `az provider show` returns `Registered` | G2 | Open |
| P23-007 | Migrate the TDE certificate if a source database is TDE protected | Data Modernization Lead | Not applicable: TDE is not enabled on either database | None | N/A |
| P23-008 | Size the outage window from migration start, because in an offline migration downtime starts when the migration starts | Engagement Manager | Signed change request that records migration start as outage start, with restore time from the dress rehearsal | G3 | Open |
| P23-009 | Enable auto-update on the self-hosted integration runtime | Cloud and Network Architect | Not applicable: no self-hosted integration runtime | None | N/A |

### Go/No-Go gate G3, entry criteria

The board meets 48 hours before the window opens. It votes Go only when all five conditions hold, and the Contoso Change Authority then records the decision.

| # | Condition | Evidence |
|---|---|---|
| 1 | Every blocking prerequisite in the register is closed with evidence | Register at 100% for all G1, G2 and G3 items |
| 2 | The dress rehearsal finished in under 15 minutes with both databases online | Timed run record from 3.1 |
| 3 | The rollback dry run restored the old website within the 1-hour RTO | Rollback record from 3.2 |
| 4 | The two-pass quiesced validation returned `Passed` in the rehearsal | `validate-post-migration-data` report |
| 5 | The pull request is merged, the CVE scan shows 0 findings, and the Easy Auth smoke tests are green on App Service | Merge record, scan output, test log |

**Human sign-off.** The Contoso Change Authority approves the change request and signs Go. Without that signature the Sunday window does not open.

## 7. Technical execution playbooks and Sunday cutover runbook

### Azure Catalyst and wave management

| Step | Action | Result and gate |
|---|---|---|
| Project and appliance | Create the Azure Catalyst project in Sweden Central. Deploy the physical appliance (Windows Server 2022, 8 vCPU, 32 GB) in the appliance subnet. Outbound HTTPS to Azure, WinRM and SQL to `CONTOSO-SQL14` only | Appliance registered, heartbeat visible |
| Guest discovery | Add a Windows (non-domain) credential, then a SQL credential. Leave guest discovery on `Manual` | Software inventory, SQL Server with both databases, IIS sites |
| Private Key Vault | Add a private endpoint from the appliance network to the Key Vault that Catalyst creates | Registration completes |
| Assessments | Run the Azure SQL and IIS assessments. Expected: SQL Managed Instance `Suitable` with a `TraceFlags` warning, SQL Database `ConditionallySuitable`, SQL Server on Azure VM `Suitable`. Re-run sizing on the 7-day baseline | Assessment rated, baseline filed |
| Wave plan | Generate the `PaaSPreferred` wave plan for the Orders workload | Wave `ReadyForExecution` |
| Wave steps | Seven steps: Go decision (approval), Freeze (manual), Backup (manual), Migrate databases (Catalyst and Azure DMS), Switch over (manual), Validate (SQL skill), Close (approval) | Production run signed off at T+15 |

> [!WARNING]
> A completed Catalyst wave run locks permanently. The rehearsal wave is cancelled before its final approval (Wave, Execution runs, Cancel) and the target is reset. Only the production run is signed off.

### Application code modernization and deployment

| Step | Action | Result and gate |
|---|---|---|
| Assess | `modernize assess` on an isolated git worktree of the production tag | 5 findings (0 mandatory, 2 potential, 3 optional), effort medium |
| Plan | `modernize plan create` with a prompt built from the target recommendation | Plan targets SQL Managed Instance, not the default Azure SQL Database |
| Baseline | Freeze 19 web behavior test cases. No unit test project exists, so Contoso accepts the frozen cases in writing as the regression baseline | Written acceptance |
| Execute | `modernize plan execute` on branch `modernize/to-azure-<date>` | `Microsoft.Data.SqlClient` 6.0.2 and `Azure.Identity` replace `System.Data.SqlClient`. Login and password leave `Web.config`. Connection string uses `Authentication=Active Directory Managed Identity` |
| CVE fix | Dependency scan and remediation | `System.Security.Cryptography.Pkcs` 8.0.1 to 8.0.2, 0 findings left |
| Easy Auth fix | One line in `Global.cs`, plus `Azure.Core` and `Azure.Identity` binding redirects | Home page loads for a signed-in user |
| Review | Pull request into `main`, approved by a second reviewer and the Security and IAM Reviewer | Merge record |
| Deploy | MSBuild package from the Contoso pipeline, zip deploy with a Microsoft Entra token. Basic publishing credentials stay disabled | Site stays behind the waiting page until cutover. Easy Auth guards every page except `/Home/Health` |

```diff
 protected void Application_Start()
 {
+    // App Service Entra Easy Auth provides NameIdentifier without the legacy ACS identityprovider claim.
+    AntiForgeryConfig.UniqueClaimTypeIdentifier = ClaimTypes.NameIdentifier;
+
     ViewEngines.Engines.Clear();
```

### Sunday production cutover runbook (31 January 2027)

T+00 is the start of the freeze. The Engagement Manager is the cutover lead. The Data Modernization Lead runs the data steps, the Application Modernization Engineer runs the application steps, and the Contoso DBA and Operations Lead witnesses.

| Time | Step | Actions | Exit condition |
|---|---|---|---|
| T-30 | Pre-flight | Bastion access confirmed. SQL Managed Instance `Ready`. DMS service ready. Waiting page active on App Service. Go recorded in the Catalyst wave | All checks green, else no start |
| T+00 | Application freeze | IIS maintenance page on `CONTOSO-SQL14`. Background jobs disabled. Active user sessions on the databases counted | 0 sessions. RPO 0 |
| T+02 | Final backups | Full backup of each database `WITH CHECKSUM`, then `RESTORE VERIFYONLY`. One file per database. Upload through the private endpoint with a Microsoft Entra token | `RESTORE HEADERONLY` shows one backup set per file |
| T+05 | DMS offline restore | Start `Microsoft.DataMigration/databaseMigrations` through ARM (API `2025-06-30`, `authType: ManagedIdentity`, no SAS, no keys, no SHIR) for each database | Both databases `Online` on SQL Managed Instance |
| T+08 | Access and connection | Grant the website identity read, write and execute on `ContosoOrders` and read on `ContosoArchive`. Set the App Service connection string. Check `/Home/Health` | Health page reports Azure SQL Managed Instance |
| T+10 | Two-pass quiesced validation | `validate-post-migration-data`, `RowCount` profile. Pass A, then pass B, on source and target while the waiting page stays up | Verdict `Passed`: same tables, same counts, no drift between passes |
| T+14 | Open to users | Remove the waiting page. Smoke tests on `/`, `/Home/History` and `/Home/Health`. Open live traffic | Smoke tests green. Point of no return passed |
| T+15 | Sign-off | Approve the Close step in the Catalyst wave. Start hypercare | Wave signed off |

Validation runs before write traffic opens. A single comparison cannot show that the target stayed unchanged, so the second pass is mandatory. The ARM request is one `PUT` per database on `Microsoft.DataMigration/databaseMigrations`, with `offlineConfiguration.offline: true`, `lastBackupName` set to that database's backup file, and a `backupConfiguration` that points to the private Blob container with `authType: ManagedIdentity` and the `SystemAssigned` identity of the instance.

## 8. Risk register, rollback plan, hypercare and project sign-off

### Risk register

| ID | Risk | P / I | Preventive mitigation | Contingency | Owner |
|---|---|---|---|---|---|
| R-01 | The private Blob upload path is unproven, so backups cannot reach SQL Managed Instance | M / H | Upload test in 2.3, once the private endpoint exists. Timed again in the dress rehearsal | Fall back to SQL Server on Azure VM with native restore | Cloud and Network Architect |
| R-02 | SQL Managed Instance build is delayed by subnet, quota or provisioning time | L / H | Quota check in 1.4. Build starts Monday of Week 2 with a one-day buffer | Escalate to Microsoft support. Move to the contingency path at G2 | Cloud and Network Architect |
| R-03 | The website cannot connect with its managed identity (login, Directory Readers, binding redirects) | M / H | Modernize transform, access grants scripted, integration test in 2.3 and the rehearsal | Keep the waiting page up and roll back at T+30 | Application Modernization Engineer |
| R-04 | Easy Auth anti-forgery claim fault returns HTTP 500 on the home page | M / M | `Global.cs` fix in the pull request. Smoke test on `/` at T+14 | Hotfix by zip deploy within the window, otherwise roll back | Application Modernization Engineer |
| R-05 | The cutover overruns the 1-hour window | L / H | Timed dress rehearsal under 15 minutes. Hard rollback decision at T+30 | Roll back to `CONTOSO-SQL14` and reschedule through CAB | Engagement Manager |
| R-06 | Data drift or loss breaks RPO 0 | L / H | Freeze with 0 sessions, backups `WITH CHECKSUM`, two-pass validation before write traffic | Roll back. The source is unchanged | Data Modernization Lead |
| R-07 | An unsupported trace flag or an unmapped login surfaces late | M / M | `TraceFlags` review and 17-login audit in 1.2, closed at G1 | Script logins after restore. Use SQL Server on Azure VM if a trace flag blocks | Data Modernization Lead |
| R-08 | A schedule slip prolongs production on unsupported SQL Server 2014 | M / M | Fixed four-week plan, weekly Steering Committee, early CAB booking | Enroll in ESU through Azure Arc. ESU runs to 13 July 2027 | Sponsor and Engagement Manager |

P is probability and I is impact: L low, M medium, H high.

### Rollback trigger and procedure (COM-011)

The rollback decision deadline is **T+30 minutes**. If both databases are not online and validated by then, the Engagement Manager calls a rollback and notifies the Sponsor. `CONTOSO-SQL14` is frozen but unchanged until write traffic opens on Azure, so the 1-hour RTO holds.

> [!IMPORTANT]
> Point of no return: the moment live traffic opens on Azure after validation (T+14). From then on orders are written to SQL Managed Instance and the old server is stale. After that point the Partner fixes forward and does not roll back.

| Step | Action | Owner |
|---|---|---|
| 1 | Call the rollback at or before T+30 and record the time and reason | Engagement Manager |
| 2 | Keep the waiting page on App Service. No user traffic reaches Azure | Application Modernization Engineer |
| 3 | On `CONTOSO-SQL14`: remove the maintenance page, re-enable background jobs, confirm the `contoso_app` login works | Data Modernization Lead |
| 4 | Cancel the DMS migrations and delete the migrated databases and DMS tracking resources from SQL Managed Instance | Data Modernization Lead |
| 5 | Run the old-website smoke tests, including an order creation, and confirm `/Home/Health` reports `ok` | Contoso DBA and Operations Lead |
| 6 | Report to the Sponsor and book a new window through CAB | Engagement Manager |

After a successful cutover, `CONTOSO-SQL14` stays stopped with its databases intact for 30 days. The CAB reviews the decommission request after Tuesday 2 March 2027.

### Hypercare plan (Week 4, Monday to Friday)

| Day | Focus | Exit check |
|---|---|---|
| Mon 1 Feb | First business day: Entra sign-ins, `/Home/Health`, order creation, instance CPU and storage | No Severity 1 or 2 incident |
| Tue 2 Feb | Review sign-in, SQL error and HTTP 5xx logs. Confirm automated backups | Logs clean, backups present |
| Wed 3 Feb | Compare real load with the 7-day baseline. Confirm the tier | Tier confirmed or change raised |
| Thu 4 Feb | Handover walk-through: runbooks, alerts, access model, decommission schedule | Runbooks accepted by Operations |
| Fri 5 Feb | Closure review, lessons learned, register closed (G4) | Sign-off table completed |

### Project approval sign-off

| Role | Approves | Name | Signature | Date |
|---|---|---|---|---|
| Contoso IT Sponsor | Scope, schedule and gates | | | |
| Contoso DBA and Operations Lead | Runbooks, validation plan, handover | | | |
| Partner Engagement Manager | Plan, RAID and delivery commitments | | | |
| Partner Lead Architect | Architecture, decisions DEC-01 to DEC-07 | | | |
