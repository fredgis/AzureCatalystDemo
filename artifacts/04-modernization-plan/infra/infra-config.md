# Infrastructure Configuration

Existing Azure resources used by the ContosoOrders migration. These resources already exist and are not created or changed by this plan. Secrets are not stored here.

- **Azure SQL Managed Instance**: fgicat-sqlmi-pl7gxq (Microsoft Entra authentication only)
- **Hosting**: Azure App Service (Windows), system-assigned managed identity enabled

Pending input:
- Subscription ID and resource group, or the full Azure resource IDs of the App Service and the SQL Managed Instance (needed for Real mode integration tests).
