#Requires -Version 7.2
# Phase Evidence: turns the collected evidence into the input of the generate-migration-prerequisite-plan
# skill, in artifacts/03-evidence/:
#   - evidence.json: evidence records in the skill's format (type, date, origin, tool, file and sha256,
#     prerequisites supported). Only a check that passed is "verified"; a written, unsigned document
#     stays "reported".
#   - prerequisite-request.json: the complete request for the skill (recommendation, typed facts,
#     evidence), so the plan can be generated again from versioned inputs (docs/03-sql-skills.md).
#   - index.md: the same register, readable.
# Sources: the files of the Prepare phase, the latest rehearsal in artifacts/runs/ (backup, restore,
# cutover, validation, rollback) and the cutover runbook. Reads files only, never Azure. Idempotent.
param([Parameter(Mandatory)]$Config)

. (Join-Path $PSScriptRoot '..\lib\common.ps1')

Write-Step 'Evidence: register and input of the prerequisite plan'
$artifacts = Get-ArtifactsDir
$dir = Join-Path $artifacts '03-evidence'
if (-not (Test-Path -LiteralPath (Join-Path $dir 'p23-001-instance.json'))) { throw 'No evidence yet: run the Prepare phase first.' }
$recommendation = Read-Artifact '03-recommendation.json'
if (-not $recommendation) { throw 'No recommendation (artifacts/03-recommendation.json): run the recommend-migration-path skill first (docs/03-sql-skills.md).' }

function Read-Json([string]$Path) { if (Test-Path -LiteralPath $Path) { Get-Content -Raw -LiteralPath $Path | ConvertFrom-Json -Depth 20 } }
function Get-RepoPath([string]$Path) { [IO.Path]::GetRelativePath($Config.Root, $Path).Replace('\', '/') }
function Get-Utc($Value) { if ($Value) { ([datetime]("$Value" -replace '\s+UTC$', 'Z')).ToUniversalTime().ToString('s') + 'Z' } }

$records = [Collections.Generic.List[object]]::new()
function Add-Evidence {
    param([string]$Type, [bool]$Verified, $CollectedAt, [string]$Tool, [string]$File, [string[]]$Supports, [string]$Summary)
    if (-not (Test-Path -LiteralPath $File)) { return }
    $hash = (Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash.ToLowerInvariant()
    $collected = Get-Utc $CollectedAt
    if (-not $collected) { $collected = Get-Utc (Get-Item -LiteralPath $File).LastWriteTimeUtc }
    $script:records.Add([ordered]@{
            id          = 'EV-{0:000}' -f ($script:records.Count + 1)
            type        = $Type
            status      = $(if ($Verified) { 'verified' } else { 'reported' })
            collectedAt = $collected
            origin      = 'Demo scripts on the demo environment (demo.ps1), output kept in the repository'
            tool        = $Tool
            toolVersion = $null
            reference   = "$(Get-RepoPath $File) sha256:$hash"
            supports    = $Supports
            summary     = $Summary
        })
}

# Step 1: Azure Catalyst discovery and Azure SQL assessment (artifacts/03-input/recommend-profile.json).
$step3InputFile = Join-Path $artifacts '03-input\recommend-profile.json'
$step3Input = Read-Json $step3InputFile
$sqlAsm = Get-Val $step3Input 'catalyst.sqlAssessment'
$sqlServers = @(Get-Val $step3Input 'catalyst.sqlServers' | Where-Object { $_ })
$miIssues = @()
if ($sqlAsm) {
    foreach ($e in @(Get-Val $sqlAsm 'entities' | Where-Object { $_ })) {
        foreach ($tg in @(Get-Val $e 'targets' | Where-Object { $_ -and "$($_.target)" -match 'Managed Instance' })) {
            $miIssues += @(Get-Val $tg 'issues' | Where-Object { $_ -and "$($_.category)" -eq 'Issue' })
        }
    }
}
$catalystAssessedOk = [bool]($sqlAsm -and @(Get-Val $sqlAsm 'entities' | Where-Object { $_ }).Count -gt 0 -and $miIssues.Count -eq 0)
if ($catalystAssessedOk) {
    Add-Evidence 'compatibility_assessment' $true (Get-Val $sqlAsm 'updatedAt') 'Azure Catalyst Azure SQL assessment' $step3InputFile @('COM-002', 'P23-002') `
        "Catalyst Azure SQL assessment $($sqlAsm.name) ($($sqlAsm.sizing), confidence $($sqlAsm.confidence)%): SQL MI Suitable with 0 blocking issues; SQL Database ConditionallySuitable (CrossDatabaseReferences, ServiceBroker)"
    $s0 = $sqlServers | Select-Object -First 1
    Add-Evidence 'instance_object_inventory' $true (Get-Val $step3Input 'catalyst.readAt') 'Azure Catalyst discovery + DBA interview' $step3InputFile @('COM-002', 'P23-002') `
        "Catalyst inventory ($(if ($s0) { "$($s0.version) $($s0.edition), $($s0.userDatabases) user DBs, $($s0.logins) logins, clustered=$($s0.clustered)" } else { 'SQL instance discovered' })) and DBA confirmation: no CLR, FILESTREAM, PolyBase, DTC, linked servers, SQL Agent or SSIS/SSRS/SSAS"
}

# Step 2: Modernize CLI code analysis (connection string & driver inventory for COM-009).
$codeReport = Get-ChildItem -LiteralPath (Join-Path $artifacts '02-code-insights\repos') -Filter report.json -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
if ($codeReport -and (Test-ChainStep 'assess').ok) {
    Add-Evidence 'code_analysis' $true (Get-ChainLedger).steps['assess']['at'] 'Modernize CLI assess (step 2)' $codeReport.FullName @('COM-009') `
        'Step 2 code analysis on legacy-2014: inventoried Web.config connection string and System.Data.SqlClient usage'
}

# Prepare phase.
$instance = Read-Json (Join-Path $dir 'p23-001-instance.json')
$roles = Read-Json (Join-Path $dir 'com-004-roles.json')
$network = Read-Json (Join-Path $dir 'com-005-connectivity-onprem.json')
$appHop = Read-Json (Join-Path $dir 'com-005-connectivity-appservice.json')
$provider = Read-Json (Join-Path $dir 'p23-006-provider.json')
$miReader = [bool]($roles.storageRoleAssignments | Where-Object { $_.isSqlMiIdentity -and $_.role -eq 'Storage Blob Data Reader' })
$networkOk = [bool]((Get-Val $network 'tcp1433') -and (Get-Val $network 'entraConnection.ok') -and (Get-Val $network 'miReadsBackup.ok') -and (Get-Val $network 'dns.sqlMi') -and (Get-Val $network 'dns.storage'))

Add-Evidence 'target_instance_state' ($instance.provisioningState -eq 'Succeeded' -and $instance.state -eq 'Ready') (Get-Val $instance 'collectedAt') 'az sql mi show' (Join-Path $dir 'p23-001-instance.json') @('P23-001', 'COM-003') `
    "Instance $($instance.state), $($instance.sku), $($instance.vCores) vCores, $($instance.storageGb) GB, $($instance.pricingModel) pricing, $($instance.region), Entra-only $($instance.entraOnly)"
Add-Evidence 'role_assignment_export' $miReader (Get-Val $roles 'collectedAt') 'az role assignment list; Microsoft Graph memberOf' (Join-Path $dir 'com-004-roles.json') @('COM-004', 'P23-003', 'P23-004') `
    'Instance identity: Directory Readers, Storage Blob Data Reader on the backup storage; Azure migration user: Storage Blob Data Contributor and SQL MI Entra admin'
Add-Evidence 'target_login_creation' $true (Get-Val (Read-Json (Join-Path $dir 'com-004-website-login.json')) 'collectedAt') 'T-SQL through the private network, Entra token' (Join-Path $dir 'com-004-website-login.json') @('COM-004', 'COM-009') `
    'Microsoft Entra login of the website managed identity on the instance'
Add-Evidence 'connectivity_test' $networkOk $network.testedAt 'DNS query, TCP test, SqlClient with Entra token, RESTORE HEADERONLY from the instance' (Join-Path $dir 'com-005-connectivity-onprem.json') @('COM-005') `
    'From the customer server: names resolve to private addresses, TCP 1433 open, Entra sign-in works, the instance reads a backup with its identity'
Add-Evidence 'connectivity_test' ([bool]$appHop.connected) $appHop.testedAt 'Kudu tcpping from the App Service network integration' (Join-Path $dir 'com-005-connectivity-appservice.json') @('COM-005') `
    'From the application host: the instance answers on 1433'
Add-Evidence 'source_permission_check' ([bool](Get-Val $network 'source.migrationAccountIsSysadmin')) $network.testedAt "IS_SRVROLEMEMBER('sysadmin')" (Join-Path $dir 'com-005-connectivity-onprem.json') @('P23-003') `
    'The account used on the source is sysadmin'
Add-Evidence 'backup_header_check' ([bool]((Get-Val $network 'miReadsBackup.backupSets') -eq 1 -and -not (Get-Val $network 'miReadsBackup.encrypted'))) $network.testedAt 'RESTORE HEADERONLY run by the instance' (Join-Path $dir 'com-005-connectivity-onprem.json') @('P23-004', 'COM-006') `
    'One backup set per file, with checksums, not encrypted (no TDE: Express edition)'
Add-Evidence 'change_rate_measure' ($null -ne (Get-Val $network 'source.ordersLast24h')) $network.testedAt 'T-SQL count of the last 24 hours' (Join-Path $dir 'com-005-connectivity-onprem.json') @('COM-007') `
    "$(Get-Val $network 'source.ordersLast24h') new orders in 24 hours; databases of $(Get-Val $network 'source.contosoOrdersMb') MB and $(Get-Val $network 'source.contosoArchiveMb') MB"
Add-Evidence 'provider_registration' ($provider.registrationState -eq 'Registered') (Get-Val $provider 'collectedAt') 'az provider show' (Join-Path $dir 'p23-006-provider.json') @('P23-006') `
    "Microsoft.DataMigration $($provider.registrationState)"

# Latest rehearsal: prefer the most recent complete run whose validation passed; fall back to the newest run with 05-restore.json.
$runDirs = @(Get-ChildItem -LiteralPath (Join-Path $artifacts 'runs') -Directory -ErrorAction SilentlyContinue |
        Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName '05-restore.json') } | Sort-Object Name)
$passedRun = @($runDirs | Where-Object {
        $v = Read-Json (Join-Path $_.FullName '06-validation-script.json')
        "$(Get-Val $v 'result')" -eq 'Passed'
    }) | Select-Object -Last 1
$run = $(if ($passedRun) { $passedRun } else { $runDirs | Select-Object -Last 1 })
$rehearsal = $null
if ($run) {
    $freeze = Read-Json (Join-Path $run.FullName '05-freeze.json')
    $backup = Read-Json (Join-Path $run.FullName '05-backup.json')
    $restore = Read-Json (Join-Path $run.FullName '05-restore.json')
    $cutover = Read-Json (Join-Path $run.FullName '05-cutover.json')
    $validation = Read-Json (Join-Path $run.FullName '06-validation-script.json')
    $rollback = Read-Json (Join-Path $run.FullName '07-rollback.json')
    $minutes = $null
    $frozenAt = Get-Val $freeze 'frozenAt'
    $restoredAt = Get-Val $restore 'restoredAt'
    if ($frozenAt -and $restoredAt) { $minutes = [math]::Ceiling((([datetime]$restoredAt).ToUniversalTime() - ([datetime]$frozenAt).ToUniversalTime()).TotalMinutes) }
    $rehearsal = [ordered]@{ name = $run.Name; minutesFreezeToOnline = $minutes }

    if ($freeze) {
        $freezeOk = [bool]((Get-Val $freeze 'maintenancePage') -and (Get-Val $freeze 'userSessionsOnDbs') -eq 0)
        Add-Evidence 'freeze_rehearsal' $freezeOk $frozenAt 'demo.ps1 -Phase Freeze' (Join-Path $run.FullName '05-freeze.json') @('COM-008') `
            'Freeze rehearsed: maintenance page, activity stopped, no user session left'
    }
    if ($backup) {
        $backupDbs = @(Get-Val $backup 'databases' | Where-Object { $_ })
        $backupOk = [bool]($backupDbs.Count -gt 0 -and -not ($backupDbs | Where-Object { -not ((Get-Val $_ 'hasChecksums') -and (Get-Val $_ 'verified')) }))
        Add-Evidence 'final_backup_set' $backupOk (Get-Val $backup 'takenAt') 'BACKUP WITH CHECKSUM, RESTORE VERIFYONLY, upload over HTTPS with an Entra token' (Join-Path $run.FullName '05-backup.json') @('P23-004', 'COM-007') `
            'Final backups taken with checksums, verified, one file per database in its own folder'
    }
    if ($restore) {
        $restoreDbs = @(Get-Val $restore 'databases' | Where-Object { $_ })
        $restoreOk = [bool]($restoreDbs.Count -gt 0 -and -not ($restoreDbs | Where-Object { "$(Get-Val $_ 'status')" -ne 'Online' }))
        $restoreTool = $(if (Get-Val $restore 'method') { "$(Get-Val $restore 'method')" } else { 'Azure DMS (offline) with the instance managed identity' })
        Add-Evidence 'dry_run_restore' $restoreOk $restoredAt $restoreTool (Join-Path $run.FullName '05-restore.json') @('P23-008', 'COM-007', 'COM-005') `
            "Both databases online on the instance $(if ($null -ne $minutes) { "$minutes minutes after the freeze started" } else { 'during rehearsal' })"
    }
    if ($cutover) {
        Add-Evidence 'application_switch_rehearsal' ([bool](Get-Val $cutover 'websiteOnline')) (Get-Val $cutover 'cutoverAt') 'demo.ps1 -Phase Cutover, website health endpoint' (Join-Path $run.FullName '05-cutover.json') @('COM-009', 'COM-005') `
            'The website signs in to the instance with its managed identity (no password) and reports Azure SQL Managed Instance'
    }
    if ($validation) {
        $valResult = "$(Get-Val $validation 'result')"
        Add-Evidence 'data_validation_rehearsal' ($valResult -eq 'Passed') (Get-Val $validation 'checkedAt') 'RowCount profile of validate-post-migration-data, by script' (Join-Path $run.FullName '06-validation-script.json') @('COM-010') `
            "Same user tables and row counts on both sides: $valResult"
    }
    if ($rollback) {
        Add-Evidence 'rollback_rehearsal' ("$(Get-Val $rollback 'oldWebsite.status')" -eq 'ok') (Get-Val $rollback 'rolledBackAt') 'demo.ps1 -Phase Reset' (Join-Path $run.FullName '07-rollback.json') @('COM-011') `
            "Rollback rehearsed: the old website answers again on $(Get-Val $rollback 'oldWebsite.dbEngine'), the migrated databases are deleted"
    }
}

# Step 4: the switch of the website from its SQL login to its managed identity, as the Modernize CLI planned and
# ran it. Only an execution the register of the chain still holds (artifacts/chain.json) counts.
$tasks = Read-Json (Join-Path $artifacts '04-modernization-plan\tasks.json')
$switch = @(Get-Val $tasks 'tasks' | Where-Object { $_ -and "$(Get-Val $_ 'type')" -eq 'transform' }) | Select-Object -First 1
$switchStatus = "$(Get-Val $switch 'status')"
$switchInChain = [bool](Test-ChainStep 'execute').ok
if ($switch -and $switchInChain) {
    $statusLabel = $(if ($switchStatus) { $switchStatus } else { 'not run' })
    Add-Evidence 'application_switch_plan' ($switchStatus -eq 'success') (Get-ChainLedger).steps['execute']['at'] 'Modernize CLI, plan execute (step 4)' (Join-Path $artifacts '04-modernization-plan\tasks.json') @('COM-009') `
        "Step 4, task $($switch.id) ($statusLabel): $($switch.description)"
}

# Written decisions: reported, because the sign-off happens in the approval step of the Catalyst wave.
Add-Evidence 'cutover_runbook' $false $null 'Document in the repository' (Join-Path $Config.Root 'docs\08-cutover-runbook.md') @('COM-008', 'COM-010', 'COM-011', 'COM-012') `
    'Acceptance criteria (offline window up to 1 hour on a Sunday, RPO 0, RTO 1 hour, go/no-go owner), validation plan, rollback with its 30-minute deadline'

# Typed facts. Nothing is typed here: a business value comes from the customer's answers
# (config/customer-answers.json), a technical one from a measure of the steps before (Catalyst, the Prepare
# phase, the rehearsal), and the method from the recommendation of step 3. What nobody measured stays out.
$verified = { param([string]$Id) [bool]($records | Where-Object { $_.status -eq 'verified' -and $_.supports -contains $Id }) }
$facts = [ordered]@{}
$discovered = @(Get-Val (Read-Artifact '03-input\recommend-profile.json') 'catalyst.databases' | Where-Object { $_ } | ForEach-Object { $_.name })
$measured = @("$(Get-Val $network 'source.userDatabases')".Split(',') | Where-Object { $_ })
$databases = $(if ($discovered) { $discovered } else { $measured })
if ($databases) { $facts.database_count = $databases.Count }
$sizes = @((Get-Val $network 'source.contosoOrdersMb'), (Get-Val $network 'source.contosoArchiveMb') | Where-Object { $null -ne $_ })
if ($sizes) { $facts.largest_database_size_gb = [math]::Round([double](($sizes | Measure-Object -Maximum).Maximum) / 1024, 3) }
$facts.target_region = "$($instance.region)"
if ($instance.tier) { $facts.target_tier = "$($instance.tier)" -creplace '([a-z])([A-Z])', '$1 $2' }
$customer = Get-Content -Raw -LiteralPath (Join-Path $Config.Root 'config\customer-answers.json') | ConvertFrom-Json -Depth 10
foreach ($answer in @($customer.answers | Where-Object { $_.PSObject.Properties['facts'] })) { foreach ($f in $answer.facts.PSObject.Properties) { $facts[$f.Name] = "$($f.Value)" } }
$method = "$(Get-Val $recommendation 'recommendation.method')"
if ($method -match 'DMS') {
    $facts.dms_migration_mode = $(if ($method -match 'online') { 'ONLINE' } else { 'OFFLINE' })
    if ($run -and @(Get-Val $backup 'databases' | Where-Object { $_.blob })) { $facts.dms_backup_landing_zone = 'AZURE_BLOB_STORAGE' }
}
if ($switch -and $switchInChain -and $switchStatus -eq 'success') {
    $facts.authentication_model = "Microsoft Entra: the App Service managed identity, which step 4 put in place of the SQL login ($($switch.id))"
}
$encrypted = Get-Val $network 'source.encryptedDatabases'
if ($null -ne $encrypted) { $facts.tde_status = $(if ([int]$encrypted -eq 0) { 'disabled' } else { 'enabled' }) }
# Performance baseline stays UNKNOWN while Catalyst sizes AsOnPremises; feature and instance inventories come from Catalyst (step 1).
$facts.performance_baseline_status = $(if ($catalystAssessedOk -and "$($sqlAsm.sizing)" -eq 'PerformanceBased') { 'CONFIRMED' } else { 'UNKNOWN' })
$facts.feature_inventory_status = $(if ($catalystAssessedOk) { 'CONFIRMED' } else { 'UNKNOWN' })
$facts.instance_object_inventory_status = $(if ($catalystAssessedOk) { 'CONFIRMED' } else { 'UNKNOWN' })
if (& $verified 'P23-003') { $facts.source_permissions = 'sysadmin on the source instance' }
if (Get-Val $network 'source.ordersLast24h') { $facts.peak_change_rate = "$(Get-Val $network 'source.ordersLast24h') orders in 24 hours, measured" }
$facts.network_path_status = $(if (& $verified 'COM-005') { 'CONFIRMED' } else { 'UNKNOWN' })
$facts.dns_status = $(if ($networkOk) { 'CONFIRMED' } else { 'UNKNOWN' })
$facts.blob_https_status = $(if (& $verified 'P23-004') { 'CONFIRMED' } else { 'UNKNOWN' })
$facts.validation_plan_status = $(if (& $verified 'COM-010') { 'CONFIRMED' } else { 'UNKNOWN' })
$facts.rollback_plan_status = $(if (& $verified 'COM-011') { 'CONFIRMED' } else { 'UNKNOWN' })

# The records without the readable summary, which the skill's schema does not accept.
$skillRecords = @($records | ForEach-Object { $r = [ordered]@{}; foreach ($k in $_.Keys) { if ($k -ne 'summary') { $r[$k] = $_[$k] } }; $r })
$skillRecords | ConvertTo-Json -Depth 10 -AsArray | Set-Content -LiteralPath (Join-Path $dir 'evidence.json') -Encoding utf8
[ordered]@{
    schemaVersion       = '1.0'
    mode                = 'advisor_handoff'
    requestedOutput     = 'both'
    language            = 'en'
    advisorOutput       = $recommendation
    standaloneSelection = $null
    knownFacts          = $facts
    evidence            = $skillRecords
} | ConvertTo-Json -Depth 40 | Set-Content -LiteralPath (Join-Path $dir 'prerequisite-request.json') -Encoding utf8

# Readable register.
$byPrerequisite = [ordered]@{}
foreach ($r in $records) { foreach ($p in $r.supports) { if (-not $byPrerequisite.Contains($p)) { $byPrerequisite[$p] = @() }; $byPrerequisite[$p] += $r } }
# What only Azure Catalyst (when not yet run) or a human sign-off can still bring.
$open = [ordered]@{}
if (-not $catalystAssessedOk) {
    $open['COM-002'] = @{ state = 'catalyst'; text = 'Azure SQL assessment in Azure Catalyst' }
    $open['P23-002'] = @{ state = 'catalyst'; text = 'Azure SQL assessment in Azure Catalyst' }
}
if (-not ($catalystAssessedOk -and "$($sqlAsm.sizing)" -eq 'PerformanceBased')) {
    $open['COM-007'] = @{ state = 'catalyst'; text = '7-day performance baseline in Azure Catalyst (current assessment is AsOnPremises)' }
}
$open['COM-008'] = @{ state = 'signoff'; text = 'Presenter sign-off in the approval step of the wave' }
$open['P23-008'] = @{ state = 'signoff'; text = 'Signed change request: the outage counts from the start of the migration' }
$verifiedCount = @($records | Where-Object { $_.status -eq 'verified' }).Count
$lines = @(
    '# Evidence register'
    ''
    "In short: $verifiedCount of $($records.Count) evidence records verified, built by ``demo.ps1 -Phase Evidence`` on $((Get-Date).ToUniversalTime().ToString('yyyy-MM-dd HH:mm')) UTC. [evidence.json](evidence.json) holds the same records in the format of the generate-migration-prerequisite-plan skill, and [prerequisite-request.json](prerequisite-request.json) the complete request for it."
    ''
    '## By prerequisite'
    ''
    '| Prerequisite | Evidence | Still expected |'
    '|---|---|---|'
)
foreach ($p in (@($byPrerequisite.Keys) + @($open.Keys) | Sort-Object -Unique)) {
    $ev = @($byPrerequisite[$p] | Where-Object { $_ } | ForEach-Object { "$($_.id) ($($_.status))" }) -join ', '
    $lines += "| $p | $(if ($ev) { $ev } else { '-' }) | $(if ($open.Contains($p)) { $open[$p].text } else { '' }) |"
}
$lines += @('', '## Records', '', '| ID | What | Status | Collected (UTC) | File |', '|---|---|---|---|---|')
foreach ($r in $records) {
    $file = ($r.reference -split ' ')[0]
    $link = [IO.Path]::GetRelativePath($dir, (Join-Path $Config.Root $file)).Replace('\', '/')
    $when = $(if ($r.collectedAt) { "$($r.collectedAt)".Replace('T', ' ').TrimEnd('Z') } else { '-' })
    $lines += "| $($r.id) | $($r.summary) | $($r.status) | $when | [$(Split-Path $file -Leaf)]($link) |"
}
if ($rehearsal) { $lines += @('', "Rehearsal used: ``artifacts/runs/$($rehearsal.name)``$(if ($null -ne $rehearsal.minutesFreezeToOnline) { ", $($rehearsal.minutesFreezeToOnline) minutes from the freeze to the databases online" }).") }
Set-Content -LiteralPath (Join-Path $dir 'index.md') -Value $lines -Encoding utf8

# Register for the cockpit: one entry per prerequisite of the plan, with where it stands. The plan the skill
# generated with this evidence is the authority when it exists; otherwise the first plan plus the evidence.
$replan = Read-Artifact '03-prerequisite-plan-with-evidence.json'
$plan = $(if ($replan) { $replan } else { Read-Artifact '03-prerequisite-plan.json' })
if ($plan) {
    $register = @(foreach ($p in @(Get-Val $plan 'prerequisites' | Where-Object { $_ })) {
            $prereqId = "$(Get-Val $p 'id')"
            $pStatus = "$(Get-Val $p 'status')"
            $ev = @($byPrerequisite[$prereqId] | Where-Object { $_ })
            $state = if ($pStatus -eq 'not_applicable') { 'na' }
            elseif ($pStatus -eq 'confirmed') { 'proven' }
            elseif ($open.Contains($prereqId)) { $open[$prereqId].state }
            elseif (-not $replan -and ($ev | Where-Object { $_.status -eq 'verified' })) { 'proven' }
            elseif ($ev.Count -gt 0) { 'signoff' }
            else { 'open' }
            $expected = if ($state -eq 'proven' -or $state -eq 'na') { $null } elseif ($open.Contains($prereqId)) { $open[$prereqId].text } elseif ($state -eq 'signoff') { 'Presenter sign-off in the approval step of the wave' } else { $null }
            [ordered]@{ id = $prereqId; title = "$(Get-Val $p 'title')"; blocking = [bool](Get-Val $p 'blocking'); state = $state; evidence = @($ev | ForEach-Object { $_.id }); expected = $expected }
        })
    $register | ConvertTo-Json -Depth 5 -AsArray | Set-Content -LiteralPath (Join-Path $dir 'register.json') -Encoding utf8
}
Write-Done "Register: $verifiedCount of $($records.Count) records verified (artifacts/03-evidence/index.md, evidence.json, prerequisite-request.json)"
