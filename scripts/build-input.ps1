#Requires -Version 7.2
<#
.SYNOPSIS
    Builds the input of a demo step from the outputs of the steps before it. Nothing is typed in between.

.DESCRIPTION
    The demo is a chain: what a step produces is what the next one reads. This script assembles those inputs
    and stops, naming the missing step, when an output is not there yet.
      -For recommend  Input of recommend-migration-path (step 3): what Azure Catalyst discovered (step 1),
                      what the Modernize CLI found in the code (step 2), and the customer's answers.
                      Writes artifacts/03-input/recommend-profile.md, and .json with the source of each fact.
      -For plan       Prompt of "modernize plan create" (step 4): the recommendation (step 3), the code
                      analysis (step 2), the target as deployed, and the customer's answers.
                      Writes artifacts/04-input/plan-prompt.txt.
      -For execute    Prompt of "modernize plan execute" (step 4): the tasks of the modernization plan.
                      Writes artifacts/04-input/execute-prompt.txt.
      -For prerequisites, -For prerequisites-evidence
                      Only check that the recommendation (and the first plan) in place are the current outputs
                      of the chain: the skill reads them as they are.
    Each run of the live CLI panel is recorded in artifacts/chain.json (sha256 of what it read and wrote): a step
    reads an output only while it is the current one of the chain (Assert-ChainStep, scripts/lib/common.ps1).
    The customer's answers (config/customer-answers.json) are the only hand-written input of the chain: business
    answers, never a technical fact. Read-only on Azure.

.EXAMPLE
    ./scripts/build-input.ps1 -For recommend
#>
param([Parameter(Mandatory)][ValidateSet('recommend', 'prerequisites', 'prerequisites-evidence', 'plan', 'execute')][string]$For)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib\common.ps1')
$Config = Import-DemoConfig
$sub = $Config.SubscriptionId; $rg = $Config.ResourceGroup
$now = (Get-Date).ToUniversalTime().ToString('s') + 'Z'

function Get-CustomerAnswers {
    $path = Join-Path $Config.Root 'config\customer-answers.json'
    if (-not (Test-Path -LiteralPath $path)) { throw 'No customer answers: config/customer-answers.json is missing.' }
    Get-Content -Raw -LiteralPath $path | ConvertFrom-Json -Depth 10
}

# Step 2: the report of the Modernize CLI assessment (AppCAT), copied by scripts/modernize.ps1.
function Get-CodeAnalysis {
    $reports = @(Get-ChildItem -LiteralPath (Join-Path (Get-ArtifactsDir) '02-code-insights\repos') -Filter report.json -Recurse -ErrorAction SilentlyContinue)
    if (-not $reports) { throw 'Step 2 is not done: no code analysis in artifacts/02-code-insights. Run "Analyse the website code" (Modernize CLI).' }
    $report = Get-Content -Raw -LiteralPath $reports[0].FullName | ConvertFrom-Json -Depth 40
    $project = @($report.projects)[0]
    $issues = foreach ($group in @($project.incidents | Group-Object ruleId)) {
        $rule = $report.rules.($group.Name)
        $first = @($group.Group)[0]
        [ordered]@{
            rule        = $group.Name
            title       = "$((("$($rule.description)" -split "`n")[0]).Trim().TrimEnd('.'))"
            severity    = "$($first.targets.'AppService.Windows'.severity)"
            occurrences = $group.Count
            files       = @($group.Group | ForEach-Object { $_.location } | Sort-Object -Unique)
        }
    }
    [ordered]@{
        file        = 'artifacts/' + [IO.Path]::GetRelativePath((Get-ArtifactsDir), $reports[0].FullName).Replace('\', '/')
        analysedAt  = Format-When (Get-Val $report 'metadata.analysisEndTime')
        application = "$(Get-Val $project 'properties.appName')"
        frameworks  = "$(Get-Val $project 'properties.frameworks')" -replace '^\.NETFramework,Version=v', '.NET Framework '
        languages   = "$(Get-Val $project 'properties.languages')"
        buildTools  = "$(Get-Val $project 'properties.tools')"
        issues      = @($issues)
    }
}

# Step 1: what the Catalyst appliance discovered, as Azure Catalyst holds it.
function Get-CatalystDiscovery {
    $api = 'api-version=2024-12-01-preview'
    $get = { param([string]$Url) @(Get-Val (Invoke-Az @('rest', '--method', 'get', '--url', $Url) -AllowFailure) 'value' | Where-Object { $_ }) }
    $masters = @(Invoke-Az @('resource', 'list', '-g', $rg, '--subscription', $sub, '--resource-type', 'Microsoft.OffAzure/masterSites') -AllowFailure | Where-Object { $_ })
    if (-not $masters) { throw 'Step 1 is not done: no Azure Catalyst discovery yet (Catalyst and Appliance phases).' }
    $base = "https://management.azure.com$($masters[0].id)"
    $found = [ordered]@{ readAt = $now; project = $Config.Settings.catalyst.projectName; servers = @(); sqlServers = @(); databases = @(); websites = @() }
    foreach ($site in @(Invoke-Az @('resource', 'list', '-g', $rg, '--subscription', $sub, '--resource-type', 'Microsoft.OffAzure/serverSites') -AllowFailure | Where-Object { $_ })) {
        foreach ($m in (& $get "https://management.azure.com$($site.id)/machines?$api")) {
            $p = $m.properties
            $found.servers += [ordered]@{
                name = "$($p.displayName)"; os = "$(Get-Val $p 'operatingSystemDetails.osName')"; osVersion = "$(Get-Val $p 'operatingSystemDetails.osVersion')"
                cores = Get-Val $p 'numberOfProcessorCore'; memoryMb = Get-Val $p 'allocatedMemoryInMB'
            }
        }
    }
    foreach ($sqlSite in (& $get "$base/sqlSites?$api")) {
        foreach ($s in (& $get "$base/sqlSites/$($sqlSite.name)/sqlServers?$api")) {
            $p = $s.properties
            if (Get-Val $p 'isDeleted') { continue }
            # productSupportStatus.supportEndDate is not used: Catalyst fills it with the time of the read.
            $found.sqlServers += [ordered]@{
                name = "$($p.sqlServerName)"; host = "$($p.hostName)"; version = "$($p.version)"; edition = "$($p.edition)"
                build = "$(Get-Val $p 'productSupportStatus.currentVersion')"; supportStatus = "$(Get-Val $p 'productSupportStatus.supportStatus')"
                esuStatus = "$(Get-Val $p 'productSupportStatus.esuStatus')"
                userDatabases = Get-Val $p 'numberOfUserDatabases'; userDatabasesMb = Get-Val $p 'sumOfUserDatabasesSizeInMb'; logins = Get-Val $p 'numOfLogins'
                logicalCpus = Get-Val $p 'logicalCpuCount'; maxServerMemoryMb = Get-Val $p 'maxServerMemoryInUseInMb'
                clustered = Get-Val $p 'isClustered'; highAvailability = Get-Val $p 'isHighAvailabilityEnabled'
            }
        }
        foreach ($d in (& $get "$base/sqlSites/$($sqlSite.name)/sqlDatabases?$api")) {
            $p = $d.properties
            if ((Get-Val $p 'isDeleted') -or @('master', 'model', 'msdb', 'tempdb') -contains "$($p.databaseName)") { continue }
            $found.databases += [ordered]@{ name = "$($p.databaseName)"; server = "$($p.sqlServerName)"; sizeMb = Get-Val $p 'sizeMb'; compatibilityLevel = "$($p.compatibilityLevel)" -replace '^CompatLevel', ''; status = "$($p.status)" }
        }
    }
    foreach ($webSite in (& $get "$base/webAppSites?$api")) {
        foreach ($w in (& $get "$base/webAppSites/$($webSite.name)/iisWebApplications?$api")) {
            $p = $w.properties
            $frameworks = @(Get-Val $p 'frameworks' | Where-Object { $_ } | ForEach-Object { "$($_.name) $($_.version)".Trim() })
            $found.websites += [ordered]@{ name = "$(if (Get-Val $p 'displayName') { $p.displayName } else { $w.name })"; server = "$(Get-Val $p 'machineDisplayName')"; frameworks = $frameworks }
        }
    }
    if (-not $found.sqlServers -or -not $found.databases) {
        throw 'Step 1 is not finished: Azure Catalyst has not discovered SQL Server and its databases yet. The skill waits for what Catalyst measures.'
    }
    $found
}

# Step 1, continued: the latest completed Azure SQL assessment of the Catalyst project (Find-CatalystSqlAssessment):
# for the instance and each database, the readiness of each Azure SQL target and the issues Catalyst found.
function Get-CatalystSqlAssessment {
    $a = Find-CatalystSqlAssessment $Config
    if (-not $a) { return $null }
    $list = { param([string]$Kind) @(Get-Val (Invoke-Az @('rest', '--method', 'get', '--url', "$($a.url)/$($Kind)?api-version=$($a.api)") -AllowFailure) 'value' | Where-Object { $_ }) }
    $issuesOf = { param($Items) @($Items | Where-Object { $_ } | ForEach-Object {
                $issue = $_
                $text = @('issueDescription', 'issueCode', 'issueId' | ForEach-Object { "$(Get-Val $issue $_)" } | Where-Object { $_ }) | Select-Object -First 1
                [ordered]@{ category = "$(Get-Val $issue 'issueCategory')"; description = "$text"; impactedObjects = @(Get-Val $issue 'impactedObjects' | Where-Object { $_ -and (Get-Val $_ 'name') }).Count } }) }
    $targetNames = @{ AzureSqlDatabase = 'Azure SQL Database'; AzureSqlManagedInstance = 'Azure SQL Managed Instance'; AzureSqlVirtualMachine = 'SQL Server on Azure VM'; SqlDatabase = 'Azure SQL Database'; SqlMI = 'Azure SQL Managed Instance'; AzureSQLVM = 'SQL Server on Azure VM' }
    $entities = foreach ($kind in 'assessedSqlInstances', 'assessedSqlDatabases') {
        foreach ($e in (& $list $kind)) {
            $p = $e.properties
            if ($a.contract -eq 'V3') {
                # The linkage of the assessed entity itself is its "Source"; the others are its instance and machine.
                $links = @(Get-Val $p 'linkages' | Where-Object { $_ -and (Get-Val $_ 'workloadName') })
                $named = @($links | Where-Object { "$(Get-Val $_ 'linkageType')" -eq 'Source' }) + $links | Select-Object -First 1
                $name = "$(if ($named) { $named.workloadName } else { $e.name })"
                $targets = @(foreach ($r in @(Get-Val $p 'recommendations' | Where-Object { $_ })) {
                        $code = "$(Get-Val $r 'migrationTargetPlatform')"
                        if ($code -eq 'Unknown' -or -not $code) { continue }
                        [ordered]@{ target = $(if ($targetNames[$code]) { $targetNames[$code] } else { $code }); readiness = "$(Get-Val $r 'migrationSuitability.readiness')"
                            recommendedFor = @(Get-Val $r 'recommendedFor.strategies' | Where-Object { $_ }); issues = & $issuesOf (Get-Val $r 'migrationIssues') } })
                $recommended = @($targets | Where-Object { $_.recommendedFor } | ForEach-Object { "$($_.target) for the $($_.recommendedFor -join ' and ') strategies" }) -join '; '
            }
            else {
                $name = "$(if ($kind -eq 'assessedSqlInstances') { Get-Val $p 'instanceName' } else { Get-Val $p 'databaseName' })"
                $recommended = "$(Get-Val $p 'recommendedAzureSqlTargetType')"
                $targets = @(foreach ($pair in @(@('Azure SQL Managed Instance', 'azureSqlMISuitabilityDetails'), @('Azure SQL Database', 'azureSqlDBSuitabilityDetails'), @('SQL Server on Azure VM', 'azureSqlVMSuitabilityDetails'))) {
                        $s = Get-Val $p $pair[1]
                        if ($s) { [ordered]@{ target = $pair[0]; readiness = "$(Get-Val $s 'suitability')"; issues = & $issuesOf (Get-Val $s 'migrationIssues') } } })
            }
            [ordered]@{ kind = $(if ($kind -eq 'assessedSqlInstances') { 'instance' } else { 'database' }); name = $name; recommended = $recommended; targets = $targets }
        }
    }
    [ordered]@{ name = $a.name; group = $a.group; contract = $a.contract; updatedAt = Format-When $a.updated; sizing = $a.sizing; confidence = $a.confidence; entities = @($entities) }
}
function Format-When($Value) { if ($Value -is [datetime]) { $Value.ToUniversalTime().ToString('yyyy-MM-dd HH:mm') + ' UTC' } else { "$Value" } }
function Format-Size($Mb) { if ($null -eq $Mb -or "$Mb" -eq '') { 'size not reported' } elseif ([double]$Mb -ge 1024) { '{0:0.#} GB' -f ([double]$Mb / 1024) } else { '{0:0.#} MB' -f [double]$Mb } }

try {
switch ($For) {
    'recommend' {
        Assert-ChainStep 'assess' 'Analyse the website code'
        $catalyst = Get-CatalystDiscovery
        # Step 1 ends with the Azure SQL assessment of Catalyst: without it, nothing measured the dependencies
        # that decide between the targets, and the skill can only return a shortlist.
        $assessment = Get-CatalystSqlAssessment
        if (-not $assessment) {
            throw 'Step 1 is not finished: Azure Catalyst has discovered SQL Server but has not assessed it yet. In the Azure portal: Azure Catalyst > project > Servers, databases and web apps > Assess > Azure SQL, servers discovered by the appliance, then create the assessment for CONTOSO-SQL14. Step 3 reads it as soon as it has completed.'
        }
        $catalyst.sqlAssessment = $assessment
        $code = Get-CodeAnalysis
        $customer = Get-CustomerAnswers

        $lines = @('# Contoso Orders: input of recommend-migration-path', '',
            "Built by ``scripts/build-input.ps1`` at $now from the outputs of steps 1 and 2 and from the customer's answers, nothing else. Each part says where it comes from; what nobody measured is listed at the end.", '',
            "## Step 1: discovered by Azure Catalyst (project $($catalyst.project), read at $($catalyst.readAt))", '')
        foreach ($s in $catalyst.servers) {
            $lines += "- Server $($s.name): $($s.os) ($($s.osVersion)), $($s.cores) cores, $(Format-Size $s.memoryMb) of memory."
        }
        foreach ($s in $catalyst.sqlServers) {
            $support = $(if ($s.supportStatus) { " Support status: $($s.supportStatus)$(if ($s.esuStatus) { ", extended security updates: $($s.esuStatus)" })." } else { '' })
            # 2147483647 MB is SQL Server's default "max server memory": not capped.
            $memory = $(if ($null -eq $s.maxServerMemoryMb) { $null } elseif ([double]$s.maxServerMemoryMb -ge 2147483647) { 'max server memory not capped (default setting)' } else { "max server memory set to $(Format-Size $s.maxServerMemoryMb)" })
            $measures = @(
                $(if ($null -ne $s.userDatabases) { "$($s.userDatabases) user databases" }),
                $(if ($null -ne $s.userDatabasesMb) { "$(Format-Size $s.userDatabasesMb) of user data" }),
                $(if ($null -ne $s.logins) { "$($s.logins) logins" }),
                $(if ($null -ne $s.logicalCpus) { "$($s.logicalCpus) logical CPUs" }),
                $memory,
                $(if ($null -ne $s.clustered) { "clustered: $("$($s.clustered)".ToLower())" }),
                $(if ($null -ne $s.highAvailability) { "high availability: $("$($s.highAvailability)".ToLower())" })
            ) | Where-Object { $_ }
            $lines += "- SQL Server instance $($s.name) on $($s.host): version $($s.version)$(if ($s.build) { " (build $($s.build))" }), $($s.edition).$support$(if ($measures) { ' ' + (($measures -join ', ').Substring(0, 1).ToUpper() + ($measures -join ', ').Substring(1)) + '.' })"
        }
        $lines += "- Databases: " + (($catalyst.databases | ForEach-Object { "``$($_.name)`` ($(Format-Size $_.sizeMb), compatibility level $($_.compatibilityLevel), $($_.status))" }) -join '; ') + '.'
        $websites = foreach ($w in $catalyst.websites) { if ($w.frameworks) { '{0} ({1})' -f $w.name, ($w.frameworks -join ', ') } else { $w.name } }
        $lines += $(if ($websites) { '- Websites on IIS: {0}.' -f ($websites -join '; ') } else { '- Websites on IIS: none reported by Catalyst yet.' })
        $ofGroup = $(if ($assessment.group) { ' of group `{0}`' -f $assessment.group } else { '' })
        $confidence = $(if ($null -ne $assessment.confidence) { ", confidence $($assessment.confidence)%" } else { '' })
        $lines += @('', ('## Step 1: assessed by Azure Catalyst (Azure SQL assessment `{0}`{1}, sized {2}{3}, updated {4})' -f $assessment.name, $ofGroup, $assessment.sizing, $confidence, $assessment.updatedAt), '')
        foreach ($e in $assessment.entities) {
            $verdicts = foreach ($tg in $e.targets) {
                $issues = @($tg.issues | Where-Object { $_.category -ne 'Internal' } | ForEach-Object { "$($_.category): $($_.description)$(if ($_.impactedObjects) { " ($($_.impactedObjects) object$(if ($_.impactedObjects -ne 1) { 's' }))" })" })
                "$($tg.target): $(if ($tg.readiness) { $tg.readiness } else { 'readiness not reported' })$(if ($issues) { ' (' + ($issues -join '; ') + ')' })"
            }
            $kindName = $(if ($e.kind -eq 'instance') { 'Instance' } else { 'Database' })
            $recommendedText = $(if ($e.recommended) { ' (Catalyst recommends {0})' -f $e.recommended } else { '' })
            $lines += ('- {0} `{1}`{2}: {3}.' -f $kindName, $e.name, $recommendedText, $(if ($verdicts) { $verdicts -join '. ' } else { 'no target assessed' }))
        }
        if (-not $assessment.entities) { $lines += '- The assessment has completed but lists no SQL instance or database.' }
        $lines += @('', "## Step 2: found by the Modernize CLI in the code (analysis of $($code.analysedAt), ``$($code.file)``)", '',
            "- Application $($code.application): $($code.languages), $($code.frameworks), built with $($code.buildTools).")
        foreach ($i in $code.issues) {
            $files = ($i.files | ForEach-Object { '`{0}`' -f $_ }) -join ', '
            $lines += '- {0} ({1}, {2} occurrence{3}): {4}.' -f $i.title, $i.severity, $i.occurrences, $(if ($i.occurrences -ne 1) { 's' } else { '' }), $files
        }
        $lines += @('', "## Answered by the customer ($($customer.answeredBy))", '')
        foreach ($a in $customer.answers) { $lines += "- **$($a.topic)**: $($a.answer)" }
        $lines += @('', '## Still unmeasured at step 3 (to verify before cutover)', '')
        $lines += $(if ($assessment.sizing -eq 'PerformanceBased') { "- Performance (CPU, memory, IOPS, log rate): only through the sizing of the Catalyst SQL assessment above$(if ($null -ne $assessment.confidence) { " (confidence $($assessment.confidence)%)" })." }
            else { '- Performance baseline (CPU, memory, IOPS, log rate): the Catalyst SQL assessment above is sized as on premises, not on 7-day performance data (so the target tier cannot be certified yet).' })
        $lines += '- Backup upload path to Azure Blob Storage (HTTPS reachability and transfer speed) and timed cutover rehearsal against the 1-hour window: not tested yet at step 3 (verified in the prerequisite evidence phase).'

        $dir = Join-Path (Get-ArtifactsDir) '03-input'
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
        $lines -join "`n" | Set-Content -LiteralPath (Join-Path $dir 'recommend-profile.md') -Encoding utf8
        [ordered]@{ builtAt = $now; catalyst = $catalyst; codeAnalysis = $code; customer = $customer } |
            ConvertTo-Json -Depth 20 | Set-Content -LiteralPath (Join-Path $dir 'recommend-profile.json') -Encoding utf8
        Write-Done "Input of step 3 built from Catalyst ($($catalyst.sqlServers.Count) SQL instance, $($catalyst.databases.Count) databases, $($catalyst.websites.Count) websites), the code analysis ($($code.issues.Count) issues) and $($customer.answers.Count) customer answers: artifacts/03-input/recommend-profile.md"
    }

    'prerequisites' {
        Assert-ChainStep 'recommend' '1. Recommend the migration path'
        $rec = Assert-RecommendationTarget
        Write-Done "The recommendation in place is the current output of the chain: $($rec.recommendation.target), $($rec.recommendation.method) (artifacts/03-recommendation.json)"
    }

    'prerequisites-evidence' {
        Assert-ChainStep 'recommend' '1. Recommend the migration path'
        Assert-RecommendationTarget | Out-Null
        Assert-ChainStep 'prerequisites' '2. Prerequisite plan, from the recommendation'
        Assert-ChainStep 'execute' 'Execute the plan'
        Write-Done 'The recommendation, the first plan (step 3) and the adapted code (step 4) in place are the current outputs of the chain'
    }

    'plan' {
        Assert-ChainStep 'recommend' '1. Recommend the migration path'
        Assert-ChainStep 'assess' 'Analyse the website code'
        $rec = Assert-RecommendationTarget
        $target = "$(Get-Val $rec 'recommendation.target')"
        $infra = Read-State 'infra'
        if ($target -notmatch 'Managed Instance') {
            throw "Step 3 recommends ""$target"", while the demo environment has SQL Managed Instance $($infra.sqlMiName) as its target: the code is not adapted to a target that is not there."
        }
        $code = Get-CodeAnalysis
        $customer = Get-CustomerAnswers
        $mi = Invoke-Az @('sql', 'mi', 'show', '-g', $rg, '-n', $infra.sqlMiName, '--subscription', $sub)
        $site = Invoke-Az @('webapp', 'show', '-g', $rg, '-n', $infra.siteName, '--subscription', $sub)
        $os = $(if ("$($site.kind)" -match 'linux') { 'Linux' } else { 'Windows' })
        $entraOnly = [bool](Get-Val $mi 'administrators.azureAdOnlyAuthentication')
        $connection = @($code.issues | Where-Object { $_.rule -like 'Database.*' } | ForEach-Object { $_.files } | Sort-Object -Unique)
        $notSqlDbEntry = @((Get-Val $rec 'eligibilityTrace') | Where-Object { $_ -and "$(Get-Val $_ 'target')" -eq 'sql_db' }) | Select-Object -First 1
        $notSqlDb = "$(Get-Val $notSqlDbEntry 'reason')"
        $scopeEntry = @((Get-Val $customer 'answers') | Where-Object { $_ -and "$(Get-Val $_ 'topic')" -eq 'Website scope' }) | Select-Object -First 1
        $scope = "$(Get-Val $scopeEntry 'answer')"
        $settings = $Config.Settings.appService
        $tier = "$(Get-Val $rec 'recommendation.tier')"

        $prompt = @(
            "Migrate $($code.application) to Azure App Service ($os) with $target as its database.",
            "Decided in step 3 by the recommend-migration-path skill on $(Format-When (Get-Val $rec 'metadata.evaluatedAt')) (status $(Get-Val $rec 'metadata.recommendationStatus')): $target$(if ($tier -and $tier -notmatch 'unknown') { ", $tier" })$(if ($notSqlDb) { ". Not Azure SQL Database: $notSqlDb" } else { '.' })",
            "The code analysis of step 2 found the database connection in $(if ($connection) { ($connection -join ', ') } else { 'the configuration' }); the application is $($code.languages) on $($code.frameworks)."
            $(if ($entraOnly) { "The instance $($mi.name) accepts Microsoft Entra authentication only: replace the SQL login and its password with the App Service system-assigned managed identity, using Microsoft.Data.SqlClient and Authentication=$($settings.sqlAuthentication)." }
              else { "Sign in to the instance $($mi.name) with the App Service system-assigned managed identity, using Microsoft.Data.SqlClient and Authentication=$($settings.sqlAuthentication): no password." }),
            "App Service provides the connection string named $($settings.connectionStringName) at runtime: remove the password from Web.config and keep no secret in the repository."
            $(if ($scope) { "Customer scope: $scope" }),
            'There is no unit test project in this repository: do not require passUnitTests or a baseline unit-test gate; validate tasks with MSBuild compilation only.',
            'Keep the existing pages and the /Home/Health JSON endpoint, which the demo reads to check the website. The Azure resources already exist: do not create or change infrastructure.'
        ) | Where-Object { $_ }
        $dir = Join-Path (Get-ArtifactsDir) '04-input'
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
        ($prompt -join ' ') | Set-Content -LiteralPath (Join-Path $dir 'plan-prompt.txt') -Encoding utf8
        Write-Done "Prompt of the modernization plan built from the recommendation of step 3 ($target), the code analysis of step 2, the deployed target and the customer's scope: artifacts/04-input/plan-prompt.txt"
    }

    'execute' {
        Assert-ChainStep 'plan' 'Modernization plan'
        $plan = Read-Artifact '04-modernization-plan\tasks.json'
        if (-not $plan) { throw 'No modernization plan yet (artifacts/04-modernization-plan/tasks.json): run "Modernization plan" first.' }
        $code = Get-CodeAnalysis
        $tasks = @(Get-Val $plan 'tasks' | Where-Object { $_ })
        $run = @($tasks | Where-Object { "$(Get-Val $_ 'type')" -ne 'deployment' } | ForEach-Object { "$(Get-Val $_ 'id')" } | Where-Object { $_ })
        $skip = @($tasks | Where-Object { "$(Get-Val $_ 'type')" -eq 'deployment' } | ForEach-Object { "$(Get-Val $_ 'id')" } | Where-Object { $_ })
        if (-not $run) { throw 'The modernization plan has no task to run besides its deployment.' }
        $prompt = @(
            "Run the tasks $($run -join ', ') of the plan $(Get-Val $plan 'metadata.planName')."
            $(if ($skip) { "Skip $($skip -join ', '): the Deploy phase of the demo publishes the website to the existing App Service after the database switch-over. Do not run any Azure command." }),
            "Build with $($code.buildTools) from the Visual Studio Build Tools: $($code.frameworks) project. No unit test project exists in this repository: validate with MSBuild only."
        ) | Where-Object { $_ }
        $dir = Join-Path (Get-ArtifactsDir) '04-input'
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
        ($prompt -join ' ') | Set-Content -LiteralPath (Join-Path $dir 'execute-prompt.txt') -Encoding utf8
        Write-Done "Prompt of the execution built from the $($tasks.Count) tasks of the modernization plan: artifacts/04-input/execute-prompt.txt"
    }
}
}
catch {
    # One readable line in the live CLI panel: the step that is missing.
    Write-Attention $_.Exception.Message
    exit 1
}
exit 0
