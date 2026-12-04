# Contoso Orders: input of the recommend-migration-path skill

What Azure Catalyst and the demo scripts measured on the customer server, CONTOSO-SQL14:

- One server in the Contoso datacenter: Windows Server 2019, SQL Server 2014 SP3 Express (12.0.6024), default instance.
- Two databases, under 1 GB together: `ContosoOrders` and `ContosoArchive`. Simple recovery model, no TDE, no CLR.
- A view in `ContosoOrders` reads `ContosoArchive`: a cross-database query.
- The website, ASP.NET MVC 5 on IIS, signs in with a SQL login: mixed authentication.
- Light activity: a small order-taking application.
- We are sysadmin on the source. The network to Azure has good bandwidth.

What the customer answered:

- Why now: SQL Server 2014 is out of support since July 2024.
- Target: managed PaaS, in an EU region (Sweden Central).
- Downtime: a planned outage on Sunday is accepted, so an offline migration is fine.
- Preview features are accepted for this project.
- Compliance: standard commercial.
- RPO and RTO: not stated.
