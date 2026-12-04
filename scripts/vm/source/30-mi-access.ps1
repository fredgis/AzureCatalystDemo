# Runs inside CONTOSO-SQL14 through a Run Command. On SQL Managed Instance, gives the website managed
# identity the same database access as the original SQL login contoso_app: a Microsoft Entra login, then
# users in both databases (the customer history view reads ContosoArchive from ContosoOrders, so the
# identity needs a server login, not only contained users).
# The instance is reached privately over the network peering, with a short-lived Microsoft Entra token of
# the instance administrator (never written anywhere). Prints one JSON line. Idempotent.
param(
    [Parameter(Mandatory)][string]$MiFqdn,
    [Parameter(Mandatory)][string]$Principal,
    [Parameter(Mandatory)][string]$SqlToken,
    # 'true' before the migration: only the server login, the databases are not there yet.
    [string]$LoginOnly = 'false'
)
$ErrorActionPreference = 'Stop'

$cn = New-Object System.Data.SqlClient.SqlConnection "Server=tcp:$MiFqdn,1433;Database=master;Encrypt=True;TrustServerCertificate=False;Connect Timeout=30"
$cn.AccessToken = $SqlToken
$cn.Open()
function Invoke-NonQuery([string]$Sql) { $cmd = $cn.CreateCommand(); $cmd.CommandTimeout = 120; $cmd.CommandText = $Sql; [void]$cmd.ExecuteNonQuery() }
function Invoke-Scalar([string]$Sql) { $cmd = $cn.CreateCommand(); $cmd.CommandTimeout = 120; $cmd.CommandText = $Sql; return $cmd.ExecuteScalar() }

$name = $Principal.Replace(']', ']]')
$literal = $Principal.Replace("'", "''")
$created = @()
try {
    if (-not (Invoke-Scalar "SELECT 1 FROM sys.server_principals WHERE name = N'$literal'")) {
        Invoke-NonQuery "CREATE LOGIN [$name] FROM EXTERNAL PROVIDER"
        $created += 'login'
    }
    # Same rights as contoso_app on SQL Server 2014.
    $grants = [ordered]@{ ContosoOrders = @('db_datareader', 'db_datawriter'); ContosoArchive = @('db_datareader') }
    if ($LoginOnly -eq 'true') { $grants = [ordered]@{} }
    foreach ($db in $grants.Keys) {
        $cn.ChangeDatabase($db)
        if (-not (Invoke-Scalar "SELECT 1 FROM sys.database_principals WHERE name = N'$literal'")) {
            Invoke-NonQuery "CREATE USER [$name] FROM LOGIN [$name]"
            $created += "user in $db"
        }
        foreach ($role in $grants[$db]) { Invoke-NonQuery "ALTER ROLE $role ADD MEMBER [$name]" }
        if ($db -eq 'ContosoOrders') { Invoke-NonQuery "GRANT EXECUTE TO [$name]" }
    }
    $cn.ChangeDatabase('master')
    $engine = [int](Invoke-Scalar "SELECT CAST(SERVERPROPERTY('EngineEdition') AS int)")
}
finally { $cn.Close() }

Write-Output ([ordered]@{
        principal     = $Principal
        created       = $created
        rights        = 'ContosoOrders: read, write, execute; ContosoArchive: read'
        engineEdition = $engine
    } | ConvertTo-Json -Compress)
