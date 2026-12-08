#Requires -Version 7.2
# Phase Status: checks everything and writes .state/status.json, read by the cockpit. Read-only.
# Fast checks use Azure Resource Manager only. With -Deep (DEMO_STATUS_DEEP=1), it also looks inside the
# VMs (SQL Server, legacy site, appliance) through Run Command, which takes about a minute.
param([Parameter(Mandatory)]$Config)

. (Join-Path $PSScriptRoot '..\lib\common.ps1')

$sub = $Config.SubscriptionId; $rg = $Config.ResourceGroup; $s = $Config.Settings
$deep = $env:DEMO_STATUS_DEEP -eq '1'
Write-Step ("Status: demo state" + $(if ($deep) { ' (deep check)' } else { '' }))

$infra = Read-State 'infra'
$previous = Read-State 'status'
$status = [ordered]@{
    generatedAt = (Get-Date).ToUniversalTime().ToString('s') + 'Z'
    deepCheckAt = $null
    azure       = [ordered]@{ signedIn = $false; resourceGroup = $false; portalRg = "https://portal.azure.com/#@$($Config.TenantId)/resource/subscriptions/$sub/resourceGroups/$rg/overview" }
    vms         = @()
    sqlmi       = $null
    appService  = $null
    legacy      = $null
    appliance   = $null
    catalyst    = $null
    github      = $null
    artifacts   = [ordered]@{}
    steps       = @()
    checks      = @()
    ready       = $false
}

$account = Invoke-Az @('account', 'show', '--subscription', $sub) -AllowFailure
$status.azure.signedIn = [bool]($account -and $account.tenantId -eq $Config.TenantId)
if ($status.azure.signedIn) {
    $status.azure.resourceGroup = (Invoke-Az @('group', 'exists', '-n', $rg, '--subscription', $sub) -NoJson -AllowFailure) -eq 'true'
}

if ($status.azure.resourceGroup) {
    # VMs
    foreach ($vm in @(Invoke-Az @('vm', 'list', '-g', $rg, '--subscription', $sub, '-d') -AllowFailure)) {
        if (-not $vm) { continue }
        $status.vms += [ordered]@{
            name  = $vm.name
            role  = $(if ($vm.name -eq $s.vm.sourceName) { 'source' } else { 'appliance' })
            power = "$(Get-Val $vm 'powerState')".Replace('VM ', '')
            size  = Get-Val $vm 'hardwareProfile.vmSize'
            ip    = Get-Val $vm 'privateIps'
        }
    }

    # SQL Managed Instance and its databases
    if ($infra) {
        $mi = Invoke-Az @('sql', 'mi', 'show', '-g', $rg, '-n', $infra.sqlMiName, '--subscription', $sub) -AllowFailure
        if ($mi) {
            $dbs = @()
            if ($mi.state -eq 'Ready') {
                $dbs = @(Invoke-Az @('sql', 'midb', 'list', '-g', $rg, '--mi', $infra.sqlMiName, '--subscription', $sub) -AllowFailure |
                        Where-Object { $_ } | ForEach-Object {
                            [ordered]@{ name = $_.name; status = $_.status; createdAt = $(if (Get-Val $_ 'creationDate') { ([datetime]$_.creationDate).ToUniversalTime().ToString('s') + 'Z' }) }
                        })
            }
            $status.sqlmi = [ordered]@{ name = $mi.name; state = $mi.state; fqdn = $mi.fullyQualifiedDomainName; databases = $dbs }
        }
        else { $status.sqlmi = [ordered]@{ name = $infra.sqlMiName; state = 'Absent'; databases = @() } }

        # App Service: the operator's IP is allowed, so the cockpit can call the health endpoint directly.
        $site = Invoke-Az @('webapp', 'show', '-g', $rg, '-n', $infra.siteName, '--subscription', $sub) -AllowFailure
        if ($site) {
            $url = "https://$($site.defaultHostName)"
            $health = $null; $healthError = $null
            try { $health = Invoke-RestMethod -Uri "$url/Home/Health" -TimeoutSec 20 }
            catch { $healthError = $_.Exception.Message }
            $status.appService = [ordered]@{ name = $site.name; state = $site.state; url = $url; health = $health; healthError = $healthError }
        }
    }

    # Azure Catalyst: project, appliance site, discovered servers, waves
    $projectsRaw = Invoke-Az @('resource', 'list', '-g', $rg, '--subscription', $sub, '--resource-type', 'Microsoft.Migrate/migrateProjects') -AllowFailure
    $projects = @($projectsRaw | Where-Object { $_ })
    if ($null -eq $projectsRaw -and (Get-Val $previous 'catalyst')) {
        # Transient ARM failure listing Catalyst projects: keep the last known state instead of resetting Step 1.
        $status.catalyst = Get-Val $previous 'catalyst'
        $status.appliance = Get-Val $previous 'appliance'
    }
    elseif ($projects.Count -gt 0) {
        $p = $projects[0]
        $prevCat = $(if ("$(Get-Val $previous 'catalyst.project')" -eq "$($p.name)") { Get-Val $previous 'catalyst' } else { $null })
        $machines = 0
        $heartbeat = $null
        foreach ($site in @(Invoke-Az @('resource', 'list', '-g', $rg, '--subscription', $sub, '--resource-type', 'Microsoft.OffAzure/serverSites') -AllowFailure | Where-Object { $_ })) {
            $siteUrl = "https://management.azure.com$($site.id)"
            $detail = Invoke-Az @('rest', '--method', 'get', '--url', "$($siteUrl)?api-version=2024-12-01-preview") -AllowFailure
            $hb = Get-Val $detail 'properties.agentDetails.lastHeartBeatUtc'
            if ($hb -and (-not $heartbeat -or [datetime]$hb -gt [datetime]$heartbeat)) { $heartbeat = $hb }
            $list = Invoke-Az @('rest', '--method', 'get', '--url', "$siteUrl/machines?api-version=2024-12-01-preview") -AllowFailure
            if (Get-Val $list 'value') { $machines += @($list.value).Count }
        }
        # Keep the last known Catalyst inventory if a periodic appliance sync or transient ARM error returns empty.
        if (-not $heartbeat -and (Get-Val $previous 'appliance.lastHeartbeat')) { $heartbeat = Get-Val $previous 'appliance.lastHeartbeat' }
        if ($machines -eq 0 -and [int](Get-Val $prevCat 'discovered') -gt 0) { $machines = [int](Get-Val $prevCat 'discovered') }
        # The appliance VM has no Azure guest agent once installed: its registration is read from Catalyst.
        $status.appliance = [ordered]@{ registered = [bool]$heartbeat; lastHeartbeat = $heartbeat }
        # Inside the server: SQL instances and databases, IIS websites (they come after the server itself).
        $sqlInstances = 0; $sqlDatabases = @(); $webApps = 0
        foreach ($ms in @(Invoke-Az @('resource', 'list', '-g', $rg, '--subscription', $sub, '--resource-type', 'Microsoft.OffAzure/masterSites') -AllowFailure | Where-Object { $_ })) {
            $msUrl = "https://management.azure.com$($ms.id)"
            foreach ($ss in @(Get-Val (Invoke-Az @('rest', '--method', 'get', '--url', "$msUrl/sqlSites?api-version=2024-12-01-preview") -AllowFailure) 'value' | Where-Object { $_ })) {
                $sqlInstances += @(Get-Val (Invoke-Az @('rest', '--method', 'get', '--url', "$msUrl/sqlSites/$($ss.name)/sqlServers?api-version=2024-12-01-preview") -AllowFailure) 'value' | Where-Object { $_ }).Count
                $sqlDatabases += @(Get-Val (Invoke-Az @('rest', '--method', 'get', '--url', "$msUrl/sqlSites/$($ss.name)/sqlDatabases?api-version=2024-12-01-preview") -AllowFailure) 'value' | Where-Object { $_ } | ForEach-Object { "$(Get-Val $_ 'properties.databaseName')" })
            }
            foreach ($ws in @(Get-Val (Invoke-Az @('rest', '--method', 'get', '--url', "$msUrl/webAppSites?api-version=2024-12-01-preview") -AllowFailure) 'value' | Where-Object { $_ })) {
                $webApps += @(Get-Val (Invoke-Az @('rest', '--method', 'get', '--url', "$msUrl/webAppSites/$($ws.name)/iisWebApplications?api-version=2024-12-01-preview") -AllowFailure) 'value' | Where-Object { $_ }).Count
            }
        }
        $sqlDatabases = @($sqlDatabases | Where-Object { $_ } | Sort-Object -Unique)
        if ($sqlInstances -eq 0 -and [int](Get-Val $prevCat 'sqlInstances') -gt 0) { $sqlInstances = [int](Get-Val $prevCat 'sqlInstances') }
        if ($sqlDatabases.Count -eq 0 -and @(Get-Val $prevCat 'sqlDatabases' | Where-Object { $_ }).Count -gt 0) { $sqlDatabases = @(Get-Val $prevCat 'sqlDatabases' | Where-Object { $_ }) }
        if ($webApps -eq 0 -and [int](Get-Val $prevCat 'webApps') -gt 0) { $webApps = [int](Get-Val $prevCat 'webApps') }

        $waves = Invoke-Az @('rest', '--method', 'get', '--url', "https://management.azure.com$($p.id)/waves?api-version=2026-09-01-preview") -AllowFailure
        # Step 1 ends with the Azure SQL assessment (Assess > Azure SQL in the portal): step 3 reads it.
        $assessment = Find-CatalystSqlAssessment $Config
        $sqlAssessmentOut = if ($assessment) {
            [ordered]@{ name = $assessment.name; group = $assessment.group; status = $assessment.status; updated = $assessment.updated; sizing = $assessment.sizing }
        }
        elseif (Get-Val $prevCat 'sqlAssessment') {
            $pa = Get-Val $prevCat 'sqlAssessment'
            [ordered]@{ name = "$(Get-Val $pa 'name')"; group = (Get-Val $pa 'group'); status = 'Syncing'; updated = (Get-Val $pa 'updated'); sizing = "$(Get-Val $pa 'sizing')" }
        }
        else { $null }
        $status.catalyst = [ordered]@{
            project    = $p.name
            portalUrl  = "https://portal.azure.com/#@$($Config.TenantId)/resource$($p.id)/overview"
            keyVaults  = @(Invoke-Az @('keyvault', 'list', '-g', $rg, '--subscription', $sub) -AllowFailure | Where-Object { $_ }).Count
            discovered = $machines
            sqlInstances = $sqlInstances
            sqlDatabases = $sqlDatabases
            webApps    = $webApps
            sqlAssessment = $sqlAssessmentOut
            waves      = @(if (Get-Val $waves 'value') { $waves.value | ForEach-Object { [ordered]@{ name = $_.name; state = "$(Get-Val $_ 'properties.provisioningState')" } } })
        }
    }
}

# Deep checks inside the VMs (Run Command), otherwise the last known result is kept.
$running = @($status.vms | Where-Object power -eq 'running' | ForEach-Object name)
if ($deep) {
    $status.deepCheckAt = $status.generatedAt
    if ($running -contains $s.vm.sourceName) {
        try {
            $out = Invoke-VmScript -Config $Config -VmName $s.vm.sourceName -Name 'health' -PassThru -TimeoutSeconds 300 `
                -ScriptPath (Join-Path $Config.Root 'scripts\vm\source\90-health.ps1') -Parameters @{ ApplianceIp = $s.vm.appliancePrivateIp }
            $status.legacy = ($out -split "`n" | Where-Object { $_.Trim().StartsWith('{') } | Select-Object -Last 1) | ConvertFrom-Json
        }
        catch { $status.legacy = [ordered]@{ error = $_.Exception.Message } }
    }
}
elseif ($previous) {
    $status.deepCheckAt = Get-Val $previous 'deepCheckAt'
    $status.legacy = Get-Val $previous 'legacy'
}

# The customer's code repository and the pull requests opened by the modernization.
$appState = Read-State 'app'
if (Get-Val $appState 'repo') {
    $fullName = "$($s.appRepo.owner)/$($s.appRepo.name)"
    $prs = @()
    $json = & gh pr list -R $fullName --state all --limit 5 --json number,title,url,headRefName,state 2>$null
    if ($LASTEXITCODE -eq 0 -and $json) { $prs = @($json | ConvertFrom-Json) }
    $status.github = [ordered]@{
        repoUrl      = $appState.repo
        pullRequests = @($prs | ForEach-Object { [ordered]@{ number = $_.number; title = $_.title; url = $_.url; branch = $_.headRefName; state = $_.state } })
    }
}

# Outputs of the demo steps kept in artifacts/ (skills, code insights).
$artifactsDir = Join-Path $Config.Root 'artifacts'
foreach ($a in @(
        @{ key = 'codeInsights'; path = '02-code-insights' },
        @{ key = 'recommendation'; path = '03-recommendation.md' },
        @{ key = 'prerequisites'; path = '03-prerequisite-plan.md' },
        @{ key = 'deploy'; path = '04-deploy.json' },
        @{ key = 'validation'; path = '06-validation.md' })) {
    $full = Join-Path $artifactsDir $a.path
    if (Test-Path -LiteralPath $full) {
        $item = Get-Item -LiteralPath $full
        $status.artifacts[$a.key] = [ordered]@{ path = "artifacts/$($a.path)"; updatedAt = $item.LastWriteTimeUtc.ToString('s') + 'Z' }
    }
}

# The register of the chain (artifacts/chain.json) combined with the current demo session (.state/session.json).
# After a Reset, steps 2-6 stay uncompleted (and Prerequisites + Migration run stay blank) until each step runs
# live or is replayed through "Replay the rehearsal".
$session = Read-State 'session'
$sessionResetAt = Get-Val $session 'resetAt'
$sessionResetUtc = $(if ($sessionResetAt) { ([datetime]$sessionResetAt).ToUniversalTime() } else { $null })
$sessionReplayed = Get-Val $session 'replayed'

$chain = [ordered]@{}
$rerun = @{}
foreach ($id in 'assess', 'recommend', 'prerequisites', 'prerequisites-evidence', 'plan', 'execute', 'validate') {
    $test = Test-ChainStep $id
    if ($sessionResetUtc) {
        $liveSinceReset = $test.ok -and $test.at -and (([datetime]$test.at).ToUniversalTime() -ge $sessionResetUtc)
        $replayedAt = Get-Val $sessionReplayed $id
        $replayedSinceReset = [bool]($replayedAt -and (([datetime]$replayedAt).ToUniversalTime() -ge $sessionResetUtc))
        $chain[$id] = [bool]($liveSinceReset -or $replayedSinceReset)
        $rerun[$id] = $false
    }
    else {
        $chain[$id] = $test.ok
        # Ran in the chain, but what it read or wrote has changed since: it must run again.
        $rerun[$id] = (-not $test.ok) -and [bool]$test.at
    }
}
$again = 'Input changed; re-run'
$status.chain = $chain

# Verdict of the prerequisite plan (generate-migration-prerequisite-plan), the go decision of the wave.
# After a Reset, stays blank until step 3 (prerequisites) runs live or is replayed in this session.
$planJson = $(if ($chain['prerequisites']) { Read-Artifact '03-prerequisite-plan.json' } else { $null })
$verdict = "$(Get-Val $planJson 'overallStatus')"
$status.prerequisites = [ordered]@{
    verdict         = $(if ($verdict) { $verdict } else { $null })
    blockingMissing = Get-Val $planJson 'summary.blockingMissing'
    blockingUnknown = Get-Val $planJson 'summary.blockingUnknown'
    evidence        = $(if ($chain['prerequisites-evidence'] -and (Test-Path -LiteralPath (Join-Path (Get-ArtifactsDir) '03-evidence\index.md'))) { 'artifacts/03-evidence/index.md' } else { $null })
}

# Only show the step 5 evidence-backed plan when it belongs to the current chain and session; otherwise keep
# step 3's baseline plan so the cockpit reflects the before/after jump once step 5 runs or replays.
$replan = $(if ($chain['prerequisites-evidence']) { Read-Artifact '03-prerequisite-plan-with-evidence.json' } else { $null })
$status.prerequisites.verdictWithEvidence = $(if (Get-Val $replan 'overallStatus') { "$($replan.overallStatus)" } else { $null })
$skillPlan = $(if ($replan) { $replan } else { $planJson })
$status.prerequisites.registerFrom = $(if ($replan) { 'artifacts/03-prerequisite-plan-with-evidence.json' } elseif ($planJson) { 'artifacts/03-prerequisite-plan.json' } else { $null })
$status.prerequisites.register = @(Get-Val $skillPlan 'prerequisites' | Where-Object { $_ } | ForEach-Object {
        $settled = @('confirmed', 'not_applicable') -contains "$($_.status)"
        $expected = "$($_.evidenceRequired)"
        if ($expected -match 'Still expected:\s*(.+)$') { $expected = $Matches[1] }
        [ordered]@{
            id       = "$($_.id)"
            title    = "$($_.title)"
            state    = "$($_.status)"
            blocking = [bool]$_.blocking
            owner    = "$($_.owner)"
            evidence = @($_.acceptedEvidence | Where-Object { $_ })
            expected = $(if ($settled) { $null } else { $expected })
        }
    })
# Step 3 ends with the first plan; the plan with the evidence is the go decision of step 5.
$verdictWords = @{ blocked = 'blocked'; unknown_requires_assessment = 'waits for the assessment'; ready_with_conditions = 'ready with conditions'; ready = 'ready' }
$verdictText = "checklist $(if ($verdictWords[$verdict]) { $verdictWords[$verdict] } else { $verdict })"
$goVerdict = "$($status.prerequisites.verdictWithEvidence)"
$goText = $(if ($chain['prerequisites-evidence'] -and $goVerdict) { "Go decision: $(if ($verdictWords[$goVerdict]) { $verdictWords[$goVerdict] } else { $goVerdict })" })

# Migration run, for the cockpit timeline: the run in progress (artifacts/05-*), otherwise the last rehearsal.
function ConvertTo-UtcText($Value) { if ($Value) { ([datetime]$Value).ToUniversalTime().ToString('s') + 'Z' } }
function Get-RunTimeline([string]$Dir, [string]$Source) {
    $read = { param([string]$Name) $p = Join-Path $Dir $Name; if (Test-Path -LiteralPath $p) { Get-Content -Raw -LiteralPath $p | ConvertFrom-Json -Depth 20 } }
    $restoredAt = Get-Val (& $read '05-restore.json') 'restoredAt'
    $restoreBy = 'Restore phase'
    $online = @(Get-Val $status 'sqlmi.databases' | Where-Object { $_ -and $_.status -eq 'Online' -and $_.createdAt })
    if (-not $restoredAt -and $Source -eq 'current' -and $online.Count -ge 2) {
        $restoredAt = ($online | ForEach-Object { [datetime]$_.createdAt } | Measure-Object -Maximum).Maximum
        $restoreBy = 'Catalyst wave'
    }
    $checkedAt = Get-Val (& $read '06-validation-script.json') 'checkedAt'
    if (-not $checkedAt -and (Test-Path -LiteralPath (Join-Path $Dir '06-validation.md'))) { $checkedAt = (Get-Item -LiteralPath (Join-Path $Dir '06-validation.md')).LastWriteTimeUtc }
    if (-not $checkedAt -and $Source -eq 'current' -and $chain['validate']) { $checkedAt = Get-Val $sessionReplayed 'validate' }
    [ordered]@{
        source = $Source
        name   = Split-Path $Dir -Leaf
        items  = @(
            [ordered]@{ key = 'freeze'; at = ConvertTo-UtcText (Get-Val (& $read '05-freeze.json') 'frozenAt') }
            [ordered]@{ key = 'backup'; at = ConvertTo-UtcText (Get-Val (& $read '05-backup.json') 'takenAt') }
            [ordered]@{ key = 'restore'; at = ConvertTo-UtcText $restoredAt; by = $restoreBy }
            [ordered]@{ key = 'cutover'; at = ConvertTo-UtcText (Get-Val (& $read '05-cutover.json') 'cutoverAt') }
            [ordered]@{ key = 'validation'; at = ConvertTo-UtcText $checkedAt }
            [ordered]@{ key = 'rollback'; at = ConvertTo-UtcText (Get-Val (& $read '07-rollback.json') 'rolledBackAt') }
        )
    }
}
$artifactsRoot = Get-ArtifactsDir
if (Get-ChildItem -LiteralPath $artifactsRoot -File | Where-Object { $_.Name -match '^0[56]-' }) { $status.run = Get-RunTimeline $artifactsRoot 'current' }
elseif ($sessionResetUtc) { $status.run = $null }
else {
    $lastRun = Get-ChildItem -LiteralPath (Join-Path $artifactsRoot 'runs') -Directory -ErrorAction SilentlyContinue |
        Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName '05-freeze.json') } | Sort-Object Name | Select-Object -Last 1
    $status.run = $(if ($lastRun) { Get-RunTimeline $lastRun.FullName 'rehearsal' } else { $null })
}

# Demo steps, as shown in the cockpit.
$miDbs = @(Get-Val $status 'sqlmi.databases' | Where-Object { $_ } | ForEach-Object { $_.name })
$migrated = ($miDbs -contains 'ContosoOrders') -and ($miDbs -contains 'ContosoArchive')
$rec = Read-Artifact '03-recommendation.json'
$shorten = { param([string]$Text) $Text -replace 'Azure SQL Managed Instance', 'SQL MI' -replace 'Azure DMS \((\w+)\)', 'DMS $1' -replace 'Azure SQL Database', 'SQL Database' }
$hasTarget = [bool]"$(Get-Val $rec 'recommendation.target')"
# A recommendation without a target (a shortlist) says what it lacks: step 3 cannot end on it.
$recStatus = "$(Get-Val $rec 'metadata.recommendationStatus')"
$options = @(Get-Val $rec 'shortlist' | Where-Object { $_ } | ForEach-Object { "$($_.target)" }) -join ' or '
$decision = $(if ($hasTarget) { & $shorten "$(Get-Val $rec 'recommendation.target'), $(Get-Val $rec 'recommendation.method')" }
    elseif ($recStatus) { & $shorten ('{0}{1}: {2}' -f $recStatus.Substring(0, 1).ToUpper(), $recStatus.Substring(1), $(if ($options) { $options } else { 'no target' })) })
$onAppService = "$(Get-Val $status 'appService.health.webHost')" -eq 'Azure App Service'
$onMi = [bool](Get-Val $status 'appService.health.isAzure')
$discovered = [int](Get-Val $status 'catalyst.discovered') -gt 0
# Discovery is complete once Catalyst also sees inside the server: SQL Server and both databases.
$catalystDbs = @(Get-Val $status 'catalyst.sqlDatabases')
$sqlSeen = ($catalystDbs -contains 'ContosoOrders') -and ($catalystDbs -contains 'ContosoArchive')
$assessed = [bool](Get-Val $status 'catalyst.sqlAssessment')
$asmStatus = "$(Get-Val $status 'catalyst.sqlAssessment.status')"
$asmSyncing = $assessed -and $asmStatus -and ($asmStatus -notin @('Completed', 'Ready'))
$seen = "Server, SQL$(if ([int](Get-Val $status 'catalyst.webApps') -gt 0) { ' & website' })"
$steps = @(
    [ordered]@{ id = 1; title = 'Discover'; tool = 'Catalyst'; done = ($discovered -and $sqlSeen -and $assessed)
        summary = $(if ($discovered -and $sqlSeen -and $assessed) { "$seen; assessed$(if ($asmSyncing) { ' (syncing)' })" } elseif ($discovered -and $sqlSeen) { "$seen; SQL assessment next" } elseif ($discovered) { 'Server found; SQL in progress' } elseif ($status.catalyst) { 'Discovery in progress' } else { 'Project to create' }) },
    [ordered]@{ id = 2; title = 'Read the code'; tool = 'Modernize CLI'; done = $chain['assess']
        summary = $(if ($chain['assess']) { 'Code analysed' } elseif ($rerun['assess']) { $again } elseif ($status.artifacts.Contains('codeInsights')) { 'Run in Live CLI' } else { 'Code analysis to run' }) },
    [ordered]@{ id = 3; title = 'Decide'; tool = 'SQL skills'; done = ($chain['recommend'] -and $chain['prerequisites'])
        summary = $(if ($chain['recommend'] -and -not $hasTarget) { 'Shortlist; no target yet' } elseif ($chain['recommend'] -and $chain['prerequisites']) { "$decision; $verdictText" } elseif ($chain['recommend']) { "$decision; checklist next" } elseif ($rerun['recommend']) { $again } elseif ($status.artifacts.Contains('recommendation')) { 'Run in Live CLI' } else { 'Recommendation to run' }) },
    [ordered]@{ id = 4; title = 'Adapt the code'; tool = 'Modernize CLI'; done = $chain['execute']
        summary = $(if ($chain['execute'] -and $onAppService) { 'Live on App Service' } elseif ($chain['execute']) { 'PR opened' } elseif ($chain['plan']) { 'Plan ready' } elseif ($status.artifacts.Contains('deploy')) { 'Run in Live CLI' } else { 'Not started' }) },
    [ordered]@{ id = 5; title = 'Migrate'; tool = 'Catalyst'; done = ($migrated -and $onMi)
        summary = $(if ($migrated -and $onMi) { 'On SQL MI, switched' } elseif ($migrated) { 'On SQL MI, switch next' } elseif ($goText) { "$goText" } else { 'Still on SQL 2014' }) },
    [ordered]@{ id = 6; title = 'Check'; tool = 'validate-post-migration-data skill'; done = ($chain['validate'] -or $status.artifacts.Contains('validation'))
        summary = $(if ($chain['validate']) { 'Validated by skill' } elseif ($status.artifacts.Contains('validation')) { 'Validated' } else { 'Run in Live CLI' }) }
)
# The steps follow each other: one counts as done only once all the previous ones are. A step done ahead of
# the journey says so, and waits for its turn.
$waitingFor = $null
foreach ($st in $steps) {
    if ($waitingFor -and $st.done) { $st.done = $false; $st.ahead = $true; $st.summary = "Done; waits for step $waitingFor" }
    if (-not $st.done -and -not $waitingFor) { $waitingFor = $st.id }
}
$current = $steps | Where-Object { -not $_.done } | Select-Object -First 1
foreach ($st in $steps) { $st.state = $(if ($st.done) { 'done' } elseif ($current -and $st.id -eq $current.id) { 'current' } else { 'next' }) }
$status.steps = $steps

# "Ready for the demo": everything needed for the live part is up, and the target is still empty.
function Add-Check([string]$Name, [bool]$Ok, [string]$Detail) { $script:status.checks += [ordered]@{ name = $Name; ok = $Ok; detail = $Detail } }
$src = $status.vms | Where-Object role -eq 'source' | Select-Object -First 1
$apl = $status.vms | Where-Object role -eq 'appliance' | Select-Object -First 1
Add-Check 'Azure sign-in' $status.azure.signedIn $(if ($status.azure.signedIn) { $account.user.name } else { 'device code sign-in needed' })
Add-Check 'Customer server running' ([bool]($src -and $src.power -eq 'running')) $(if ($src) { $src.power } else { 'missing' })
# The tenant governance deletes the Bastion RDP rule now and then; the Start phase puts it back.
$bastion = Set-BastionAccess -Config $Config -CheckOnly
Add-Check 'Bastion access to the VMs' ($bastion -eq 'OK') $(if ($bastion -eq 'OK') { 'RDP from Bastion Developer allowed' } else { 'rule removed by the tenant governance: run Start' })
$legacyOk = "$(Get-Val $status 'legacy.site.status')" -eq 'ok'
$legacyState = "$(Get-Val $status 'legacy.site.status')"
Add-Check 'Old website online (SQL 2014)' $legacyOk $(if ($legacyOk) { "$(Get-Val $status 'legacy.site.dbEngine')" } elseif ($legacyState -eq 'maintenance') { 'maintenance page (Freeze): run Reset to reopen it' } elseif (Get-Val $status 'legacy') { 'website in error' } else { 'deep check to run' })
Add-Check 'Appliance running' ([bool]($apl -and $apl.power -eq 'running')) $(if ($apl) { $apl.power } else { 'missing' })
$aplInstalled = [bool](Get-Val $status 'legacy.applianceListening')
Add-Check 'Appliance installed' $aplInstalled $(if ($aplInstalled) { 'configuration manager listening' } elseif (Get-Val $status 'legacy') { 'not reachable on port 44368' } else { 'deep check to run' })
$aplOk = [bool](Get-Val $status 'appliance.registered')
Add-Check 'Appliance registered' $aplOk $(if ($aplOk) { "last heartbeat $(Get-Val $status 'appliance.lastHeartbeat')" } else { 'manual registration to do' })
Add-Check 'SQL Server and its databases seen by Catalyst' $sqlSeen $(if ($sqlSeen) { "$($catalystDbs -join ', ')" } elseif ($discovered) { 'SQL inventory in progress (up to 24 hours)' } else { 'server not discovered yet' })
Add-Check 'Azure SQL assessment in Catalyst' $assessed $(if ($assessed) { "$(Get-Val $status 'catalyst.sqlAssessment.name'), $(Get-Val $status 'catalyst.sqlAssessment.sizing')" } elseif ($sqlSeen) { 'to create in the portal: Assess > Azure SQL' } else { 'after the SQL inventory' })
Add-Check 'Server discovered by Catalyst' $discovered $(if ($status.catalyst) { "$(Get-Val $status 'catalyst.discovered') server(s)" } else { 'no project' })
$miState = "$(Get-Val $status 'sqlmi.state')"
Add-Check 'SQL MI ready' ($miState -eq 'Ready') $(if ($miState) { $miState } else { 'missing' })
Add-Check 'SQL MI empty (ready for the live migration)' (-not $migrated) $(if ($migrated) { 'databases already migrated: run Reset' } else { 'no Contoso database' })
$siteState = "$(Get-Val $status 'appService.state')"
Add-Check 'App Service online' ($siteState -eq 'Running') $(if ($siteState) { $siteState } else { 'missing' })
$status.ready = -not ($status.checks | Where-Object { -not $_.ok })

Save-State 'status' $status

foreach ($c in $status.checks) { if ($c.ok) { Write-Ok "$($c.name): $($c.detail)" } else { Write-Attention "$($c.name): $($c.detail)" } }
foreach ($st in $status.steps) { Write-Host ("  {0}. {1,-26} {2,-9} {3}" -f $st.id, $st.title, $st.state, $st.summary) }
if ($status.ready) { Write-Ok 'Ready for the demo' } else { Write-Attention 'Not ready for the demo yet' }
