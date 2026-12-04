# ADR 0009: the Catalyst project and the appliance registration are scripted

In short: the project, the appliance key and the appliance registration are done by script, not in the portal and not through Bastion. One device-code sign-in remains, because Microsoft requires a user to register an appliance.

## Context

The documented path is manual:
- create the project in the portal;
- "Generate key" for the appliance;
- open the appliance configuration manager through Bastion: paste the key, sign in, add credentials and servers, start discovery.

The demo must be replayable by script, and the presenter should not spend 15 minutes in the portal and in a Bastion session.

## Decision

- **`Catalyst` phase**: creates through Azure Resource Manager what the portal creates.
  - The project and its 3 tools, as in Microsoft's quickstart template `migrate-project-create`, then registered on the project (`registerTool`) as the portal does. Without that registration, the project menus in the portal stay greyed out.
  - The server site, the master site (needed for SQL Server and web apps discovery), the assessment project and the appliance Key Vault.
  - The appliance entry in the discovery tool (`applianceNameToSiteIdMapV3`) and the link from the assessment tool to the assessment project (`projectId`).
  - The key: `appliance;PROD;tenant;subscription;resource group;project;one-time key;master site key;discovery endpoint;region;false`. The two middle keys come from the master site action `applianceRegistrationInfo`. The discovery endpoint is the server site `serviceEndpoint`, without the trailing slash.
- **`Appliance` phase**: drives the configuration manager from the customer server (`scripts/vm/source/81-appliance-register.ps1`), with the calls its web page makes: `SaveConfigString`, `GetUserCode`, `GetAzureAuthResponse`, `SetConfigurationAsync`, `AddOrUpdateCredential`, `AddOrUpdateSmartCredential`, `AddTargets`, `ValidateTargets`, `StartDiscovery`. The guest discovery (software inventory, then SQL Server, web apps and dependencies) needs two more things, which the first version missed: its own Windows credential (`AddOrUpdateSmartCredential`, type "Windows (Non-domain)"; the discovery credential alone only discovers the server), and the mapping mode of the page switch set to Automatic (`SetSmartCredentialToggle`, `credentialMappingType` 3; in Manual mode, 2, the appliance waits for each server to be mapped by hand and never starts). Without them, Catalyst shows the server with "No software was discovered from this server". The `Appliance` phase now sets both every time; `scripts/vm/source/82-appliance-diagnose.ps1` and `83-appliance-api.ps1` read what the appliance does.
  - Windows authentication with the appliance's local administrator, and the page's anti-forgery token.
  - One cookie jar on disk keeps the sign-in session across two Run Command calls.
- **Sign-in**: the phase prints the device code. The appliance uses it to create its own Microsoft Entra app and certificate with the user's rights.

## Sources

- The key format, the registration flow and the configuration manager calls come from the appliance code itself (installer of November 2026, `ApplianceOnboarding.dll`, `RegistrationKeyHelper`, `ApplianceRegistration`, `HomeController`).
- The `applianceRegistrationInfo` action is in the public REST specification of `Microsoft.OffAzure` (2022-10-27).
- First full run on 4 December 2026: registered, then CONTOSO-SQL14 discovered with its SQL site, in about 10 minutes.

## Consequences

- **Replayable**: both phases are idempotent; run again, they change nothing.
- **Not a supported interface**: the configuration manager calls and the discovery tool details are internal to Azure Migrate (Azure Catalyst). A new appliance or portal version may change them. In that case, the documented manual path still works: portal "Generate key", then the configuration manager through Bastion.
- **Teardown**: the appliance creates a Microsoft Entra app named `contosoappl<4 hex>authandaccessaadapp`. Deleting the resource group does not delete it; Teardown must remove it.
