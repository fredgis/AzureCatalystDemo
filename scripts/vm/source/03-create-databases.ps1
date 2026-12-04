# Runs inside CONTOSO-SQL14 through a Run Command. Creates the two databases, the cross-database view
# that rules out Azure SQL Database, deterministic sample data and the SQL logins:
#   contoso_app        : the application login (SQL authentication, as in 2014-era applications)
#   catalyst_discovery : read-only login used by the Azure Catalyst appliance (least privilege)
# Idempotent: objects are created only if missing; data is seeded only into empty tables.
param(
    [Parameter(Mandatory)][string]$AppPassword,
    [Parameter(Mandatory)][string]$DiscoveryPassword
)
$ErrorActionPreference = 'Stop'

function Invoke-SqlBatches([string]$Sql) {
    $cn = New-Object System.Data.SqlClient.SqlConnection 'Server=localhost;Database=master;Integrated Security=SSPI;Connect Timeout=30'
    $cn.Open()
    try {
        foreach ($batch in ($Sql -split '(?im)^\s*GO\s*$')) {
            if ($batch.Trim().Length -eq 0) { continue }
            $cmd = $cn.CreateCommand(); $cmd.CommandTimeout = 600; $cmd.CommandText = $batch
            [void]$cmd.ExecuteNonQuery()
        }
    }
    finally { $cn.Close() }
}

function Get-Scalar([string]$Sql) {
    $cn = New-Object System.Data.SqlClient.SqlConnection 'Server=localhost;Database=master;Integrated Security=SSPI'
    $cn.Open(); try { $c = $cn.CreateCommand(); $c.CommandText = $Sql; return $c.ExecuteScalar() } finally { $cn.Close() }
}

$schema = @'
IF DB_ID('ContosoOrders') IS NULL CREATE DATABASE ContosoOrders;
GO
IF DB_ID('ContosoArchive') IS NULL CREATE DATABASE ContosoArchive;
GO
USE ContosoArchive;
GO
IF OBJECT_ID('dbo.ArchivedOrders') IS NULL
CREATE TABLE dbo.ArchivedOrders (
    OrderId     int           NOT NULL CONSTRAINT PK_ArchivedOrders PRIMARY KEY,
    CustomerId  int           NOT NULL,
    OrderDate   datetime2(0)  NOT NULL,
    Status      nvarchar(20)  NOT NULL,
    Total       decimal(12,2) NOT NULL,
    ArchivedAt  datetime2(0)  NOT NULL CONSTRAINT DF_ArchivedOrders_ArchivedAt DEFAULT ('2025-01-01')
);
GO
USE ContosoOrders;
GO
IF OBJECT_ID('dbo.Customers') IS NULL
CREATE TABLE dbo.Customers (
    CustomerId int IDENTITY(1,1) CONSTRAINT PK_Customers PRIMARY KEY,
    Name       nvarchar(100) NOT NULL,
    City       nvarchar(60)  NOT NULL,
    Email      nvarchar(120) NOT NULL,
    CreatedAt  datetime2(0)  NOT NULL
);
IF OBJECT_ID('dbo.Products') IS NULL
CREATE TABLE dbo.Products (
    ProductId int IDENTITY(1,1) CONSTRAINT PK_Products PRIMARY KEY,
    Name      nvarchar(100) NOT NULL,
    Category  nvarchar(40)  NOT NULL,
    UnitPrice decimal(10,2) NOT NULL
);
IF OBJECT_ID('dbo.Orders') IS NULL
CREATE TABLE dbo.Orders (
    OrderId    int IDENTITY(100000,1) CONSTRAINT PK_Orders PRIMARY KEY,
    CustomerId int NOT NULL CONSTRAINT FK_Orders_Customers REFERENCES dbo.Customers(CustomerId),
    OrderDate  datetime2(0)  NOT NULL,
    Status     nvarchar(20)  NOT NULL,
    Total      decimal(12,2) NOT NULL
);
IF OBJECT_ID('dbo.OrderLines') IS NULL
CREATE TABLE dbo.OrderLines (
    OrderLineId int IDENTITY(1,1) CONSTRAINT PK_OrderLines PRIMARY KEY,
    OrderId     int NOT NULL CONSTRAINT FK_OrderLines_Orders REFERENCES dbo.Orders(OrderId),
    ProductId   int NOT NULL CONSTRAINT FK_OrderLines_Products REFERENCES dbo.Products(ProductId),
    Quantity    int NOT NULL,
    UnitPrice   decimal(10,2) NOT NULL
);
GO
-- The application reads the full customer history across both databases (three-part names).
-- This is what rules out Azure SQL Database as a target.
IF OBJECT_ID('dbo.vCustomerHistory') IS NULL
EXEC('CREATE VIEW dbo.vCustomerHistory AS
SELECT o.OrderId, o.CustomerId, o.OrderDate, o.Status, o.Total, CAST(0 AS bit) AS IsArchived FROM dbo.Orders AS o
UNION ALL
SELECT a.OrderId, a.CustomerId, a.OrderDate, a.Status, a.Total, CAST(1 AS bit) AS IsArchived FROM ContosoArchive.dbo.ArchivedOrders AS a');
GO
IF OBJECT_ID('dbo.usp_CreateOrder') IS NULL
EXEC('CREATE PROCEDURE dbo.usp_CreateOrder @CustomerId int, @ProductId int, @Quantity int
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @price decimal(10,2) = (SELECT UnitPrice FROM dbo.Products WHERE ProductId = @ProductId);
    INSERT dbo.Orders (CustomerId, OrderDate, Status, Total) VALUES (@CustomerId, SYSDATETIME(), N''New'', @price * @Quantity);
    DECLARE @id int = CAST(SCOPE_IDENTITY() AS int);
    INSERT dbo.OrderLines (OrderId, ProductId, Quantity, UnitPrice) VALUES (@id, @ProductId, @Quantity, @price);
    SELECT @id AS OrderId;
END');
GO
'@

$seed = @'
USE ContosoOrders;
GO
IF NOT EXISTS (SELECT 1 FROM dbo.Customers)
BEGIN
    ;WITH n AS (SELECT TOP (200) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i FROM sys.all_objects)
    INSERT dbo.Customers (Name, City, Email, CreatedAt)
    SELECT CONCAT(fn.v, N' ', ln.v), c.v, CONCAT(N'customer', i, N'@contoso.example'), DATEADD(day, -((i * 7) % 2000), '2026-01-01')
    FROM n
    CROSS APPLY (SELECT CHOOSE(i % 10 + 1, N'Alice', N'Bruno', N'Chloe', N'David', N'Emma', N'Farid', N'Gabrielle', N'Hugo', N'Ines', N'Jules')) AS fn(v)
    CROSS APPLY (SELECT CHOOSE(i % 8 + 1, N'Martin', N'Bernard', N'Dubois', N'Thomas', N'Robert', N'Richard', N'Petit', N'Durand')) AS ln(v)
    CROSS APPLY (SELECT CHOOSE(i % 6 + 1, N'Paris', N'Lyon', N'Marseille', N'Lille', N'Nantes', N'Bordeaux')) AS c(v);
END
GO
IF NOT EXISTS (SELECT 1 FROM dbo.Products)
BEGIN
    ;WITH n AS (SELECT TOP (40) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i FROM sys.all_objects)
    INSERT dbo.Products (Name, Category, UnitPrice)
    SELECT CONCAT(cat.v, N' ', CHOOSE(i % 5 + 1, N'Classic', N'Pro', N'Plus', N'Eco', N'Max'), N' ', i), cat.v, CAST(5 + (i * 37) % 495 AS decimal(10,2))
    FROM n
    CROSS APPLY (SELECT CHOOSE(i % 4 + 1, N'Bike', N'Helmet', N'Lamp', N'Lock')) AS cat(v);
END
GO
IF NOT EXISTS (SELECT 1 FROM dbo.Orders)
BEGIN
    SET IDENTITY_INSERT dbo.Orders ON;
    ;WITH n AS (SELECT TOP (5000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i FROM sys.all_objects a CROSS JOIN sys.all_objects b)
    INSERT dbo.Orders (OrderId, CustomerId, OrderDate, Status, Total)
    SELECT 100000 + i, (i % 200) + 1, DATEADD(minute, -(i * 131) % 1440, DATEADD(day, -(i % 700), '2026-11-30')),
           CHOOSE(i % 4 + 1, N'New', N'Paid', N'Shipped', N'Delivered'), 0
    FROM n;
    SET IDENTITY_INSERT dbo.Orders OFF;

    ;WITH k AS (SELECT 1 AS k UNION ALL SELECT 2 UNION ALL SELECT 3)
    INSERT dbo.OrderLines (OrderId, ProductId, Quantity, UnitPrice)
    SELECT o.OrderId, p.ProductId, ((o.OrderId + k.k) % 5) + 1, p.UnitPrice
    FROM dbo.Orders AS o
    JOIN k ON k.k <= (o.OrderId % 3) + 1
    JOIN dbo.Products AS p ON p.ProductId = ((o.OrderId * 7 + k.k * 13) % 40) + 1;

    UPDATE o SET Total = t.Total
    FROM dbo.Orders AS o
    JOIN (SELECT OrderId, SUM(Quantity * UnitPrice) AS Total FROM dbo.OrderLines GROUP BY OrderId) AS t ON t.OrderId = o.OrderId;
END
GO
USE ContosoArchive;
GO
IF NOT EXISTS (SELECT 1 FROM dbo.ArchivedOrders)
BEGIN
    ;WITH n AS (SELECT TOP (8000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS j FROM sys.all_objects a CROSS JOIN sys.all_objects b)
    INSERT dbo.ArchivedOrders (OrderId, CustomerId, OrderDate, Status, Total, ArchivedAt)
    SELECT 10000 + j, (j % 200) + 1, DATEADD(day, -(700 + j % 1500), '2026-11-30'), N'Delivered',
           CAST(20 + (j * 37) % 480 AS decimal(12,2)), '2025-01-01'
    FROM n;
END
GO
'@

$security = @'
USE master;
GO
IF SUSER_ID('contoso_app') IS NULL
    CREATE LOGIN contoso_app WITH PASSWORD = '{APP_PWD}', DEFAULT_DATABASE = ContosoOrders, CHECK_POLICY = ON
ELSE
    ALTER LOGIN contoso_app WITH PASSWORD = '{APP_PWD}';
GO
USE ContosoOrders;
GO
IF USER_ID('contoso_app') IS NULL CREATE USER contoso_app FOR LOGIN contoso_app;
ALTER ROLE db_datareader ADD MEMBER contoso_app;
ALTER ROLE db_datawriter ADD MEMBER contoso_app;
GRANT EXECUTE TO contoso_app;
GO
USE ContosoArchive;
GO
IF USER_ID('contoso_app') IS NULL CREATE USER contoso_app FOR LOGIN contoso_app;
ALTER ROLE db_datareader ADD MEMBER contoso_app;
GO
USE master;
GO
IF SUSER_ID('catalyst_discovery') IS NULL
    CREATE LOGIN catalyst_discovery WITH PASSWORD = '{DISC_PWD}', CHECK_POLICY = ON
ELSE
    ALTER LOGIN catalyst_discovery WITH PASSWORD = '{DISC_PWD}';
GO
-- Least-privilege read permissions documented for Azure Catalyst SQL discovery.
EXECUTE sp_MSforeachdb '
USE [?];
IF (''?'' NOT IN (''tempdb'', ''model''))
BEGIN
    IF USER_ID(''catalyst_discovery'') IS NULL CREATE USER catalyst_discovery FOR LOGIN catalyst_discovery;
    GRANT SELECT ON sys.sql_expression_dependencies TO catalyst_discovery;
    GRANT VIEW DATABASE STATE TO catalyst_discovery;
END';
GO
USE master;
GO
GRANT EXECUTE ON OBJECT::sys.xp_regenumkeys TO catalyst_discovery;
GRANT EXECUTE ON OBJECT::sys.xp_instance_regread TO catalyst_discovery;
GRANT VIEW SERVER STATE TO catalyst_discovery;
GRANT VIEW ANY DEFINITION TO catalyst_discovery;
GO
USE msdb;
GO
BEGIN TRY GRANT EXECUTE ON dbo.agent_datetime TO catalyst_discovery; END TRY BEGIN CATCH END CATCH;
BEGIN TRY GRANT SELECT ON dbo.sysjobsteps TO catalyst_discovery; END TRY BEGIN CATCH END CATCH;
BEGIN TRY GRANT SELECT ON dbo.syssubsystems TO catalyst_discovery; END TRY BEGIN CATCH END CATCH;
BEGIN TRY GRANT SELECT ON dbo.sysjobhistory TO catalyst_discovery; END TRY BEGIN CATCH END CATCH;
BEGIN TRY GRANT SELECT ON dbo.syscategories TO catalyst_discovery; END TRY BEGIN CATCH END CATCH;
BEGIN TRY GRANT SELECT ON dbo.sysjobs TO catalyst_discovery; END TRY BEGIN CATCH END CATCH;
BEGIN TRY GRANT SELECT ON dbo.sysmaintplan_plans TO catalyst_discovery; END TRY BEGIN CATCH END CATCH;
BEGIN TRY GRANT SELECT ON dbo.syscollector_collection_sets TO catalyst_discovery; END TRY BEGIN CATCH END CATCH;
BEGIN TRY GRANT SELECT ON dbo.sysmail_profile TO catalyst_discovery; END TRY BEGIN CATCH END CATCH;
BEGIN TRY GRANT SELECT ON dbo.sysmail_profileaccount TO catalyst_discovery; END TRY BEGIN CATCH END CATCH;
BEGIN TRY GRANT SELECT ON dbo.sysmail_account TO catalyst_discovery; END TRY BEGIN CATCH END CATCH;
GO
'@

$hadData = [int](Get-Scalar "SELECT CASE WHEN DB_ID('ContosoOrders') IS NULL THEN 0 ELSE 1 END")
Invoke-SqlBatches $schema
Invoke-SqlBatches $seed
Invoke-SqlBatches ($security.Replace('{APP_PWD}', $AppPassword).Replace('{DISC_PWD}', $DiscoveryPassword))
if ($hadData -eq 1) { Write-Output 'OK    Databases ContosoOrders and ContosoArchive' } else { Write-Output 'DONE  Databases ContosoOrders and ContosoArchive created and loaded' }
Write-Output 'OK    Logins contoso_app and catalyst_discovery'

$counts = Get-Scalar @'
SELECT CONCAT('INFO  Customers ', (SELECT COUNT(*) FROM ContosoOrders.dbo.Customers),
              ', orders ', (SELECT COUNT(*) FROM ContosoOrders.dbo.Orders),
              ', order lines ', (SELECT COUNT(*) FROM ContosoOrders.dbo.OrderLines),
              ', archived ', (SELECT COUNT(*) FROM ContosoArchive.dbo.ArchivedOrders))
'@
Write-Output $counts
