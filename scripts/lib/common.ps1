#Requires -Version 7.2
# Shared helpers for the demo scripts. Every phase is idempotent: it checks the current state,
# acts only when needed and reports OK (already in place), SKIP (not applicable) or DONE (just done).

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$script:RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path

function Write-Step([string]$Message) { Write-Host "==> $Message" -ForegroundColor Cyan }
function Write-Ok([string]$Message) { Write-Host "  OK    $Message" -ForegroundColor Green }
function Write-Skip([string]$Message) { Write-Host "  SKIP  $Message" -ForegroundColor DarkGray }
function Write-Done([string]$Message) { Write-Host "  DONE  $Message" -ForegroundColor Yellow }
function Write-Attention([string]$Message) { Write-Host "  !!    $Message" -ForegroundColor Magenta }

function Get-RepoRoot { $script:RepoRoot }

# Safe navigation under strict mode: Get-Val $obj 'a.b.c' returns $null when any part is missing.
function Get-Val($Object, [string]$Path) {
    $cur = $Object
    foreach ($part in $Path.Split('.')) {
        if ($null -eq $cur) { return $null }
        if ($cur -is [System.Collections.IDictionary]) { $cur = $cur[$part]; continue }
        $prop = $cur.PSObject.Properties[$part]
        if (-not $prop) { return $null }
        $cur = $prop.Value
    }
    return $cur
}

function Import-DemoConfig {
    $envFile = Join-Path $script:RepoRoot '.env'
    if (Test-Path -LiteralPath $envFile) {
        foreach ($line in Get-Content -LiteralPath $envFile) {
            if ($line -match '^\s*([A-Za-z0-9_]+)\s*=\s*(.*?)\s*$') {
                $value = [Environment]::ExpandEnvironmentVariables($Matches[2].Trim('"'))
                [Environment]::SetEnvironmentVariable($Matches[1], $value, 'Process')
            }
        }
    }
    if (-not $env:AZURE_CONFIG_DIR) { $env:AZURE_CONFIG_DIR = Join-Path $env:USERPROFILE '.azure-contoso' }
    if (-not $env:DEMO_SUBSCRIPTION_ID -or -not $env:DEMO_TENANT_ID) {
        throw "DEMO_SUBSCRIPTION_ID and DEMO_TENANT_ID are required in .env (see .env.example)."
    }
    $settings = Get-Content -Raw -LiteralPath (Join-Path $script:RepoRoot 'config\settings.json') | ConvertFrom-Json
    [pscustomobject]@{
        Root           = $script:RepoRoot
        SubscriptionId = $env:DEMO_SUBSCRIPTION_ID
        TenantId       = $env:DEMO_TENANT_ID
        Settings       = $settings
        ResourceGroup  = $settings.resourceGroup
        Location       = $settings.location
    }
}

# On Windows, az is a batch file (az.cmd), and cmd.exe would parse ( ) & | in the arguments, such as a
# Microsoft Graph URL. The CLI is started through its own Python instead, exactly as az.cmd does.
function Get-AzLauncher {
    $cmd = (Get-Command az -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
    $python = Join-Path (Split-Path $cmd) '..\python.exe'
    if ($cmd -like '*.cmd' -and (Test-Path -LiteralPath $python)) {
        $env:AZ_INSTALLER = 'MSI'
        return @{ Exe = (Resolve-Path -LiteralPath $python).Path; Prefix = @('-IBm', 'azure.cli') }
    }
    @{ Exe = $cmd; Prefix = @() }
}

# Runs the Azure CLI with an argument array, never a concatenated string, so JSON bodies, URLs and
# JMESPath reach it untouched. Returns parsed JSON unless -NoJson is used.
function Invoke-Az {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0)][string[]]$Arguments,
        [switch]$AllowFailure,
        [switch]$NoJson
    )
    $errFile = New-TemporaryFile
    try {
        $azArgs = @($Arguments) + @('--only-show-errors')
        if (-not $NoJson -and ($azArgs -notcontains '-o') -and ($azArgs -notcontains '--output')) { $azArgs += @('-o', 'json') }
        $launcher = Get-AzLauncher
        $stdout = & $launcher.Exe @($launcher.Prefix + $azArgs) 2> $errFile.FullName
        $code = $LASTEXITCODE
        $stderr = (Get-Content -Raw -LiteralPath $errFile.FullName -ErrorAction SilentlyContinue)
        if ($code -ne 0) {
            if ($AllowFailure) { return $null }
            throw "az $($Arguments -join ' ') failed (code $code): $stderr"
        }
        $text = ($stdout | Out-String).Trim()
        if ($NoJson -or [string]::IsNullOrWhiteSpace($text)) { return $text }
        return ($text | ConvertFrom-Json -Depth 100)
    }
    finally {
        Remove-Item -LiteralPath $errFile.FullName -ErrorAction SilentlyContinue
    }
}

# Checks the isolated CLI profile is signed in to the right tenant. Sign-in is device code only:
# the code is printed in the console and the token is kept in AZURE_CONFIG_DIR for later runs.
function Assert-AzLogin($Config) {
    $account = Invoke-Az @('account', 'show', '--subscription', $Config.SubscriptionId) -AllowFailure
    if (-not $account -or $account.tenantId -ne $Config.TenantId) {
        Write-Attention "Azure sign-in required. Open the link shown and enter the code (device code)."
        $env:AZURE_CORE_LOGIN_EXPERIENCE_V2 = 'off'
        & az login --use-device-code --tenant $Config.TenantId --allow-no-subscriptions --only-show-errors | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'Azure sign-in failed.' }
        $account = Invoke-Az @('account', 'show', '--subscription', $Config.SubscriptionId)
    }
    Write-Ok "Azure: $($account.user.name) on $($account.name)"
    return $account
}

function Get-StateDir {
    $dir = Join-Path $script:RepoRoot '.state'
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
    $dir
}

function Save-State([string]$Name, $Object) {
    $path = Join-Path (Get-StateDir) "$Name.json"
    # Written aside then swapped in, so a reader (the cockpit polls status.json) never gets half a file.
    $tmp = "$path.$PID.tmp"
    [System.IO.File]::WriteAllText($tmp, ($Object | ConvertTo-Json -Depth 20), [System.Text.UTF8Encoding]::new($false))
    for ($i = 0; ; $i++) {
        try { [System.IO.File]::Move($tmp, $path, $true); break }
        catch {
            # A reader may hold the file for a moment.
            if ($i -ge 20) { Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue; throw }
            Start-Sleep -Milliseconds 100
        }
    }
}

# Demo evidence (backups, restores, skill outputs) lives in artifacts/, which is committed: no secret,
# no token, no user identity may be written there.
function Get-ArtifactsDir {
    $dir = Join-Path $script:RepoRoot 'artifacts'
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
    $dir
}

function Save-Artifact([string]$Name, $Content) {
    $path = Join-Path (Get-ArtifactsDir) $Name
    if ($Content -is [string]) { Set-Content -LiteralPath $path -Value $Content -Encoding utf8 }
    else { $Content | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $path -Encoding utf8 }
}

# Replaces a local path (which contains the Windows user name) with a placeholder in copied reports.
function Protect-ArtifactPaths([string]$Path, [string]$LocalPath, [string]$Placeholder) {
    $variants = @($LocalPath, $LocalPath.Replace('\', '\\'), $LocalPath.Replace('\', '/')) | Sort-Object Length -Descending -Unique
    foreach ($file in Get-ChildItem -LiteralPath $Path -Recurse -File -Include *.json, *.md, *.html, *.txt) {
        $text = Get-Content -Raw -LiteralPath $file.FullName
        $clean = $text
        foreach ($v in $variants) { $clean = $clean.Replace($v, $Placeholder) }
        if ($clean -ne $text) { Set-Content -LiteralPath $file.FullName -Value $clean -NoNewline -Encoding utf8 }
    }
}

function Read-Artifact([string]$Name) {
    $path = Join-Path (Get-ArtifactsDir) $Name
    if (-not (Test-Path -LiteralPath $path)) { return $null }
    if ($Name.EndsWith('.json')) { return (Get-Content -Raw -LiteralPath $path | ConvertFrom-Json -Depth 20) }
    return (Get-Content -Raw -LiteralPath $path)
}

function Read-State([string]$Name) {
    $path = Join-Path (Get-StateDir) "$Name.json"
    if (Test-Path -LiteralPath $path) { return (Get-Content -Raw -LiteralPath $path | ConvertFrom-Json -Depth 20) }
    return $null
}

# The register of the chain, artifacts/chain.json: for each run of a step of the live CLI panel, the sha256 of
# the files it read and of the files it wrote. A step's output counts only while it is the file the chain wrote,
# from inputs that have not changed since; a step reads only such outputs.
# Text files are hashed with LF line endings: git (core.autocrlf) rewrites them on checkout, and a fresh clone must
# not turn the outputs of the chain into "changed since".
function Get-ChainFileHash([string]$Path) {
    $full = Join-Path $script:RepoRoot $Path
    if (-not (Test-Path -LiteralPath $full -PathType Leaf)) { return }
    $bytes = [IO.File]::ReadAllBytes($full)
    if ($full -match '\.(md|json|txt|csv|ps1)$') {
        # Latin-1 maps each byte to one character and back: only the CR of each CRLF goes.
        $bytes = [Text.Encoding]::Latin1.GetBytes([Text.Encoding]::Latin1.GetString($bytes).Replace("`r`n", "`n"))
    }
    ([Security.Cryptography.SHA256]::HashData($bytes) | ForEach-Object { $_.ToString('x2') }) -join ''
}

function Get-ChainLedger {
    $path = Join-Path (Get-ArtifactsDir) 'chain.json'
    if (Test-Path -LiteralPath $path) { return (Get-Content -Raw -LiteralPath $path | ConvertFrom-Json -AsHashtable -Depth 10) }
    @{ steps = @{} }
}

function Save-ChainStep([string]$Step, [hashtable]$Inputs, [string[]]$Outputs, [string]$At) {
    $ledger = Get-ChainLedger
    if (-not $ledger.steps) { $ledger.steps = @{} }
    $written = [ordered]@{}
    foreach ($o in $Outputs) { $written[$o] = Get-ChainFileHash $o }
    $ledger.steps[$Step] = [ordered]@{ at = $(if ($At) { $At } else { (Get-Date).ToUniversalTime().ToString('s') + 'Z' }); inputs = $Inputs; outputs = $written }
    $sorted = [ordered]@{}
    foreach ($k in ($ledger.steps.Keys | Sort-Object)) { $sorted[$k] = $ledger.steps[$k] }
    [ordered]@{ description = 'Register of the chain: what each step of the live CLI panel read and wrote, by sha256 (scripts/lib/common.ps1, Save-ChainStep).'; steps = $sorted } |
        ConvertTo-Json -Depth 10 | Set-Content -LiteralPath (Join-Path (Get-ArtifactsDir) 'chain.json') -Encoding utf8
}

function Test-ChainStep([string]$Step) {
    $entry = (Get-ChainLedger).steps[$Step]
    if (-not $entry) { return @{ ok = $false; reason = 'it has not run in the chain yet'; at = $null } }
    foreach ($o in $entry.outputs.Keys) {
        if ((Get-ChainFileHash $o) -ne $entry.outputs[$o]) { return @{ ok = $false; reason = "$o is no longer the file it wrote"; at = $entry.at } }
    }
    foreach ($i in $entry.inputs.Keys) {
        if ((Get-ChainFileHash $i) -ne $entry.inputs[$i]) { return @{ ok = $false; reason = "its input $i has changed since: run it again"; at = $entry.at } }
    }
    @{ ok = $true; reason = $null; at = $entry.at }
}

function Assert-ChainStep([string]$Step, [string]$Title) {
    $test = Test-ChainStep $Step
    if (-not $test.ok) { throw "Run ""$Title"" first: $($test.reason)." }
}

# The latest completed Azure SQL assessment of the Catalyst project, as the portal creates it (Assess > Azure SQL):
# under a group (2024-01-15) or at the project level (2024-03-03-preview). $null when none has completed.
function Find-CatalystSqlAssessment($Config) {
    $found = @()
    foreach ($project in @(Invoke-Az @('resource', 'list', '-g', $Config.ResourceGroup, '--subscription', $Config.SubscriptionId, '--resource-type', 'Microsoft.Migrate/assessmentProjects') -AllowFailure | Where-Object { $_ })) {
        $base = "https://management.azure.com$($project.id)"
        foreach ($a in @(Get-Val (Invoke-Az @('rest', '--method', 'get', '--url', "$base/sqlAssessments?api-version=2024-03-03-preview") -AllowFailure) 'value' | Where-Object { $_ })) {
            $found += [pscustomobject]@{ contract = 'V3'; url = "$base/sqlAssessments/$($a.name)"; api = '2024-03-03-preview'; name = "$($a.name)"; group = $null
                status = "$(Get-Val $a 'properties.details.status')"; updated = Get-Val $a 'properties.details.updatedTimestamp'
                sizing = "$(Get-Val $a 'properties.settings.sizingCriterion')"; confidence = Get-Val $a 'properties.details.confidenceRatingInPercentage' }
        }
        foreach ($g in @(Get-Val (Invoke-Az @('rest', '--method', 'get', '--url', "$base/groups?api-version=2024-01-15") -AllowFailure) 'value' | Where-Object { $_ })) {
            foreach ($a in @(Get-Val (Invoke-Az @('rest', '--method', 'get', '--url', "$base/groups/$($g.name)/sqlAssessments?api-version=2024-01-15") -AllowFailure) 'value' | Where-Object { $_ })) {
                $found += [pscustomobject]@{ contract = 'V2'; url = "$base/groups/$($g.name)/sqlAssessments/$($a.name)"; api = '2024-01-15'; name = "$($a.name)"; group = "$($g.name)"
                    status = "$(Get-Val $a 'properties.status')"; updated = Get-Val $a 'properties.updatedTimestamp'
                    sizing = "$(Get-Val $a 'properties.sizingCriterion')"; confidence = Get-Val $a 'properties.confidenceRatingInPercentage' }
            }
        }
    }
    @($found | Where-Object { $_.status -eq 'Completed' } | Sort-Object { try { [datetime]$_.updated } catch { [datetime]::MinValue } } -Descending) | Select-Object -First 1
}

# Steps 3 to 5 plan for the target and the method the recommendation names. A shortlist or a status without a
# target stops them, with what the skill asks for next.
function Assert-RecommendationTarget {
    $rec = Read-Artifact '03-recommendation.json'
    if (-not $rec) { throw 'Run "1. Recommend the migration path" first: there is no recommendation yet.' }
    $target = "$(Get-Val $rec 'recommendation.target')"
    if (-not $target) {
        $status = "$(Get-Val $rec 'metadata.recommendationStatus')"
        $options = @(Get-Val $rec 'shortlist' | Where-Object { $_ } | ForEach-Object { "$($_.target)" }) -join ' or '
        $next = @(Get-Val $rec 'nextActions' | Where-Object { $_ }) | Select-Object -First 1
        throw "The recommendation names no target yet (status: $(if ($status) { $status } else { 'none' })$(if ($options) { ", shortlist: $options" })). $(if ($next) { "The skill asks first: $(if ($next -is [string]) { $next } else { Get-Val $next 'action' })" })"
    }
    $rec
}

# The databases the migration moves, as the steps before measured them: what Azure Catalyst discovered for
# step 3 (artifacts/03-input), otherwise the user databases the Prepare phase counted on the source.
function Get-MigrationScope {
    $discovered = @(Get-Val (Read-Artifact '03-input\recommend-profile.json') 'catalyst.databases' | Where-Object { $_ } | ForEach-Object { "$($_.name)" })
    if ($discovered) { return $discovered }
    $measured = @("$(Get-Val (Read-Artifact '03-evidence\com-005-connectivity-onprem.json') 'source.userDatabases')".Split(',') | Where-Object { $_ })
    if ($measured) { return $measured }
    throw 'No migration scope: neither Azure Catalyst (step 1) nor the Prepare phase has listed the databases of the source yet.'
}

# The go of step 5 comes from step 3: the method of the recommendation, and the verdict of the prerequisite plan
# (with the evidence when it ran). DEMO_REHEARSAL_GO=1 lets a rehearsal go on without that verdict, and says so.
function Get-GoDecision {
    $recommendation = Read-Artifact '03-recommendation.json'
    if (-not $recommendation) { throw 'No go: step 3 has not run (no artifacts/03-recommendation.json).' }
    $method = "$(Get-Val $recommendation 'recommendation.method')"
    if ($method -notmatch 'DMS') {
        throw "No go: step 3 recommends ""$method"". This demo migrates with the Catalyst wave, which runs Azure DMS. Run step 3 again from the outputs of steps 1 and 2."
    }
    $chained = Test-ChainStep 'prerequisites-evidence'
    if (-not $chained.ok -and $env:DEMO_REHEARSAL_GO -ne '1') {
        throw "No go: the verdict in place is not the current output of the chain (""3. Prerequisite plan, with the evidence"": $($chained.reason)). For a rehearsal only: DEMO_REHEARSAL_GO=1."
    }
    $plan = Read-Artifact '03-prerequisite-plan-with-evidence.json'
    $source = 'artifacts/03-prerequisite-plan-with-evidence.json'
    if (-not $plan) { $plan = Read-Artifact '03-prerequisite-plan.json'; $source = 'artifacts/03-prerequisite-plan.json' }
    $verdict = "$(Get-Val $plan 'overallStatus')"
    $decision = [ordered]@{ method = $method; verdict = $verdict; plan = $source; go = 'prerequisite plan' }
    if (@('ready', 'ready_with_conditions') -notcontains $verdict) {
        if ($env:DEMO_REHEARSAL_GO -ne '1') {
            throw "No go: the prerequisite plan of step 3 says ""$(if ($verdict) { $verdict } else { 'no verdict' })"" ($source). Close what it lists, then run it again. For a rehearsal only: DEMO_REHEARSAL_GO=1."
        }
        $decision.go = 'rehearsal without a go (DEMO_REHEARSAL_GO=1)'
        Write-Attention "Rehearsal without a go: the prerequisite plan says ""$verdict"""
    }
    $decision
}

# The "coming soon" page of the new website: app/pages/coming-soon.html, with the official Azure and Fluent
# icons of the cockpit inlined, since app_offline.htm is the only file App Service serves while in place.
function Get-ComingSoonPage {
    $page = Get-Content -Raw -LiteralPath (Join-Path $script:RepoRoot 'app\pages\coming-soon.html')
    $sprites = (Get-Content -Raw -LiteralPath (Join-Path $script:RepoRoot 'cockpit\public\azure-icons.svg')) +
    (Get-Content -Raw -LiteralPath (Join-Path $script:RepoRoot 'cockpit\public\icons.svg'))
    $ids = [regex]::Matches($page, 'href="#([A-Za-z0-9-]+)"') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique
    $symbols = foreach ($id in $ids) {
        $m = [regex]::Match($sprites, "<symbol id=""$id""[\s\S]*?</symbol>")
        if (-not $m.Success) { throw "Icon $id of the coming soon page is missing from the cockpit icons" }
        $m.Value
    }
    # Not display:none: browsers do not paint the gradients of symbols kept in a hidden subtree.
    $sprite = '<svg aria-hidden="true" style="position:absolute;width:0;height:0;overflow:hidden">' + ($symbols -join '') + '</svg>'
    return $page.Replace('<!--icons-->', $sprite)
}

# Puts the App Service website offline (app_offline.htm with the "coming soon" page) or back online,
# through the Kudu file API with a Microsoft Entra token (basic publishing credentials are disabled).
# The SCM site follows the main site IP restrictions, which allow the presenter's IP. An older version
# of the page is replaced.
function Set-SiteOffline {
    param([Parameter(Mandatory)]$Config, [Parameter(Mandatory)][bool]$Offline)
    $infra = Read-State 'infra'
    $site = Invoke-Az @('webapp', 'show', '-g', $Config.ResourceGroup, '-n', $infra.siteName, '--subscription', $Config.SubscriptionId)
    $scm = ($site.hostNameSslStates | Where-Object { $_.hostType -eq 'Repository' } | Select-Object -First 1).name
    $token = (Invoke-Az @('account', 'get-access-token', '--resource', 'https://management.azure.com/', '--subscription', $Config.SubscriptionId)).accessToken
    $url = "https://$scm/api/vfs/site/wwwroot/app_offline.htm"
    $headers = @{ Authorization = "Bearer $token"; 'If-Match' = '*' }
    $exists = $true
    $current = ''
    try { $current = (Invoke-WebRequest -Uri $url -Headers @{ Authorization = "Bearer $token" } -Method Get -TimeoutSec 60).Content }
    catch { if ($_.Exception.Response -and [int]$_.Exception.Response.StatusCode -eq 404) { $exists = $false } else { throw } }
    if ($current -is [byte[]]) { $current = [Text.Encoding]::UTF8.GetString($current) }
    if ($Offline) {
        $page = Get-ComingSoonPage
        if ($exists -and "$current".Trim() -eq $page.Trim()) { return 'OK' }
        Invoke-WebRequest -Uri $url -Headers $headers -Method Put -Body ([Text.Encoding]::UTF8.GetBytes($page)) -ContentType 'text/html; charset=utf-8' -TimeoutSec 60 | Out-Null
        return 'DONE'
    }
    if (-not $Offline -and $exists) {
        Invoke-WebRequest -Uri $url -Headers $headers -Method Delete -TimeoutSec 60 | Out-Null
        return 'DONE'
    }
    return 'OK'
}

# Bastion Developer reaches the VMs from the Azure platform address 168.63.129.16. The tenant governance
# deletes RDP rules opened to a public address, this one included (seen at 11:30 on December 4, a few minutes
# after a deployment), so the rule of infra/modules/network.bicep is put back when missing. Returns OK or DONE.
function Set-BastionAccess {
    param([Parameter(Mandatory)]$Config, [switch]$CheckOnly)
    $result = 'OK'
    foreach ($nsg in 'nsg-contoso-servers', 'nsg-contoso-appliance') {
        $rule = Invoke-Az @('network', 'nsg', 'rule', 'show', '-g', $Config.ResourceGroup, '--nsg-name', $nsg, '-n', 'AllowBastionDeveloperRdp', '--subscription', $Config.SubscriptionId) -AllowFailure
        if ($rule) { continue }
        if ($CheckOnly) { return 'MISSING' }
        Invoke-Az @('network', 'nsg', 'rule', 'create', '-g', $Config.ResourceGroup, '--nsg-name', $nsg, '-n', 'AllowBastionDeveloperRdp', '--subscription', $Config.SubscriptionId,
            '--priority', '110', '--direction', 'Inbound', '--access', 'Allow', '--protocol', 'Tcp', '--source-address-prefixes', '168.63.129.16',
            '--source-port-ranges', '*', '--destination-address-prefixes', '*', '--destination-port-ranges', '3389',
            '--description', 'Bastion Developer reaches the VMs from the Azure platform address') | Out-Null
        $result = 'DONE'
    }
    return $result
}

# Directory Readers for a service principal (the SQL MI identity needs it to create Microsoft Entra logins).
# Microsoft Graph, as a tenant administrator. Returns 'OK' or 'DONE'.
function Grant-DirectoryReaders([string]$PrincipalId) {
    $template = '88d8e3e3-8f55-4a1e-953a-9b9898b8876b'
    $body = Join-Path (Get-StateDir) 'graph-body.json'
    try {
        # A directory role exists in the tenant only once activated: find it, activate it if needed.
        $role = @((Invoke-Az @('rest', '--method', 'get', '--url', "https://graph.microsoft.com/v1.0/directoryRoles?`$filter=roleTemplateId eq '$template'")).value)[0]
        if (-not $role) {
            @{ roleTemplateId = $template } | ConvertTo-Json | Set-Content -LiteralPath $body -Encoding utf8
            $role = Invoke-Az @('rest', '--method', 'post', '--url', 'https://graph.microsoft.com/v1.0/directoryRoles', '--body', "@$body", '--headers', 'Content-Type=application/json')
        }
        $roleUrl = "https://graph.microsoft.com/v1.0/directoryRoles/$($role.id)"
        # Checked from the principal side: the role member list can come back empty for service principals.
        $ids = @(); $page = "https://graph.microsoft.com/v1.0/directoryObjects/$PrincipalId/memberOf?`$select=id"
        while ($page) {
            $result = Invoke-Az @('rest', '--method', 'get', '--url', $page)
            $ids += @($result.value | ForEach-Object { $_.id })
            $next = $result.PSObject.Properties['@odata.nextLink']
            $page = $(if ($next) { $next.Value } else { $null })
        }
        if ($ids -contains $role.id) { return 'OK' }
        @{ '@odata.id' = "https://graph.microsoft.com/v1.0/directoryObjects/$PrincipalId" } | ConvertTo-Json | Set-Content -LiteralPath $body -Encoding utf8
        Invoke-Az @('rest', '--method', 'post', '--url', "$roleUrl/members/`$ref", '--body', "@$body", '--headers', 'Content-Type=application/json') -NoJson | Out-Null
        return 'DONE'
    }
    finally { Remove-Item -LiteralPath $body -ErrorAction SilentlyContinue }
}

# True when a file exists in the App Service website folder (Kudu file API, Microsoft Entra token).
function Test-SiteFile {
    param([Parameter(Mandatory)]$Config, [Parameter(Mandatory)][string]$Path)
    $infra = Read-State 'infra'
    $site = Invoke-Az @('webapp', 'show', '-g', $Config.ResourceGroup, '-n', $infra.siteName, '--subscription', $Config.SubscriptionId)
    $scm = ($site.hostNameSslStates | Where-Object { $_.hostType -eq 'Repository' } | Select-Object -First 1).name
    $token = (Invoke-Az @('account', 'get-access-token', '--resource', 'https://management.azure.com/', '--subscription', $Config.SubscriptionId)).accessToken
    $r = Invoke-WebRequest -Uri "https://$scm/api/vfs/site/wwwroot/$Path" -Headers @{ Authorization = "Bearer $token" } -Method Get -SkipHttpErrorCheck -TimeoutSec 60
    return ($r.StatusCode -eq 200)
}

# Strong password without characters that cmd.exe, T-SQL or connection strings would misread.
function New-DemoPassword {
    $chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789'.ToCharArray()
    $special = '-_.#'.ToCharArray()
    $bytes = [byte[]]::new(24); [Security.Cryptography.RandomNumberGenerator]::Fill($bytes)
    $body = -join ($bytes[0..19] | ForEach-Object { $chars[$_ % $chars.Length] })
    $tail = -join ($bytes[20..23] | ForEach-Object { $special[$_ % $special.Length] })
    return "Ct9$body$tail"
}

# Local secret store: the tenant governance makes every Key Vault private, so the demo keeps its few
# generated passwords on the presenter's PC, encrypted with Windows DPAPI for the current user
# (.state/secrets.json, never committed). Each secret is generated once and then reused (idempotent).
function Get-DemoSecret([string]$Name) {
    $file = Join-Path (Get-StateDir) 'secrets.json'
    $store = [ordered]@{}
    if (Test-Path -LiteralPath $file) {
        (Get-Content -Raw -LiteralPath $file | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $store[$_.Name] = $_.Value }
    }
    if (-not $store.Contains($Name)) {
        $secure = ConvertTo-SecureString (New-DemoPassword) -AsPlainText -Force
        $store[$Name] = ConvertFrom-SecureString -SecureString $secure
        $store | ConvertTo-Json | Set-Content -LiteralPath $file -Encoding utf8
        Write-Done "Secret $Name generated (DPAPI-encrypted for the current user)"
    }
    $value = ConvertTo-SecureString -String $store[$Name]
    return [System.Net.NetworkCredential]::new('', $value).Password
}

# Runs a PowerShell script inside a private VM through a managed Run Command (no inbound access needed).
# Secrets go through protected parameters, which Azure never returns. Re-running reuses the same name.
function Invoke-VmScript {
    param(
        [Parameter(Mandatory)]$Config,
        [Parameter(Mandatory)][string]$VmName,
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string]$ScriptPath,
        [hashtable]$Parameters = @{},
        [hashtable]$ProtectedParameters = @{},
        [int]$TimeoutSeconds = 3600,
        # Returns the script output instead of printing it.
        [switch]$PassThru,
        # Starts the script and returns at once, without waiting for its result.
        [switch]$NoWait
    )
    $rg = $Config.ResourceGroup; $sub = $Config.SubscriptionId

    # Windows PowerShell 5.1 on the VM may read the script with the ANSI code page: send plain ASCII
    # (accents removed) so messages and data never get mangled.
    $text = (Get-Content -Raw -LiteralPath $ScriptPath).Normalize([Text.NormalizationForm]::FormD)
    $text = -join ($text.ToCharArray() | Where-Object { [Globalization.CharUnicodeInfo]::GetUnicodeCategory($_) -ne 'NonSpacingMark' })
    if ($text -match '[^\x00-\x7F]') { throw "Script $ScriptPath contains non-ASCII characters other than accents." }
    # An unchanged managed Run Command is not executed again: Azure returns the previous result.
    # A unique marker makes every call a real execution.
    $text = $text.TrimEnd() + "`r`n# run $([guid]::NewGuid().ToString('N'))`r`n"
    $asciiScript = Join-Path ([IO.Path]::GetTempPath()) ("run-{0}-{1}.ps1" -f $Name, [guid]::NewGuid().ToString('N'))
    [IO.File]::WriteAllText($asciiScript, $text, [Text.Encoding]::ASCII)

    $azArgs = @('vm', 'run-command', 'create', '-g', $rg, '--vm-name', $VmName, '--subscription', $sub, '--name', $Name,
        '--location', $Config.Location, '--script', "@$asciiScript", '--timeout-in-seconds', "$TimeoutSeconds",
        '--async-execution', $(if ($NoWait) { 'true' } else { 'false' }))
    if ($Parameters.Count -gt 0) { $azArgs += '--parameters'; $azArgs += @($Parameters.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }) }
    if ($ProtectedParameters.Count -gt 0) { $azArgs += '--protected-parameters'; $azArgs += @($ProtectedParameters.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }) }
    if ($NoWait) { $azArgs += '--no-wait' }
    # A script that fails also makes the create call fail: its result is read below. But a create that never ran
    # (for instance, the VM already holds the maximum of 25 managed Run Commands) must not return the result of
    # an earlier run under the same name.
    $calledAt = (Get-Date).ToUniversalTime().AddMinutes(-2)
    $createError = $null
    try { Invoke-Az $azArgs -NoJson:$NoWait | Out-Null }
    catch { $createError = $_.Exception.Message }
    finally { Remove-Item -LiteralPath $asciiScript -ErrorAction SilentlyContinue }
    if ($NoWait) { if ($createError) { throw $createError }; return }
    $view = $(if ($createError) { Invoke-Az @('vm', 'run-command', 'show', '-g', $rg, '--vm-name', $VmName, '--subscription', $sub, '--name', $Name, '--instance-view') -AllowFailure }
        else { Invoke-Az @('vm', 'run-command', 'show', '-g', $rg, '--vm-name', $VmName, '--subscription', $sub, '--name', $Name, '--instance-view') })
    $iv = $(if ($view) { $view.instanceView })
    $ranNow = $iv -and $iv.PSObject.Properties['startTime'] -and $iv.startTime -and ([datetime]$iv.startTime).ToUniversalTime() -ge $calledAt
    if ($createError -and -not $ranNow) { throw "Script $Name on ${VmName} did not run: $createError" }
    if (-not $iv -or -not $iv.PSObject.Properties['executionState']) { throw "Script $Name on ${VmName}: no result (is the VM agent running?)" }
    $output = $(if ($iv.PSObject.Properties['output']) { "$($iv.output)".Trim() } else { '' })
    if ($output -and -not $PassThru) { $output -split "`n" | ForEach-Object { Write-Host "        $($_.TrimEnd())" } }
    if ($iv.executionState -ne 'Succeeded' -or [int]$iv.exitCode -ne 0) {
        $err = $(if ($iv.PSObject.Properties['error']) { $iv.error } else { '' })
        throw "Script $Name on ${VmName}: state $($iv.executionState), code $($iv.exitCode). $err"
    }
    if ($PassThru) { return $output }
}
