# ADR 0002: the smallest possible VMs

In short: 2 vCPU and 4 GB for the customer's server, 4 vCPU and 16 GB for the appliance, and everything stops when not in use.

## Context

- **Cost**: it must be kept as low as possible.
- **Customer's server**: it only hosts a small SQL Server 2014 Express database and a small website.
- **Appliance**: Microsoft recommends 8 vCPU and 32 GB, but here it discovers a single server.

## Decision

- **Customer's server**: `Standard_B2ls_v2` (2 vCPU, 4 GB), small-disk Windows image, 64 GB disk.
- **Appliance**: `Standard_B4s_v2` (4 vCPU, 16 GB). If the installation or the discovery blocks, we move to 8 vCPU and 32 GB.
- **Shutdown**: automatic every evening at 20:00, and on demand with `demo.ps1 -Phase Stop`.

## Consequences

- **Below the recommendation**: the appliance is under the advised size, to be confirmed during the dry run.
- **Capacity**: in December 2026, Sweden Central had no capacity left for the AMD versions (`B2als_v2`, `B4as_v2`). We use the Intel equivalents, same shape. Sizes are set in `config/settings.json`.
- **Cost**: the VMs are only paid during preparation and the demo.
