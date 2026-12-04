# ADR 0004: SQL Managed Instance free offer

In short: the target database is a 4-vCore General Purpose SQL Managed Instance, on the free offer.

## Context

- **Why SQL Managed Instance**: the demo databases use cross-database queries, which rules out Azure SQL Database. It is also what the `recommend-migration-path` skill recommends.
- **Cost**: it must be kept as low as possible.

## Decision

- **Free offer**: 4 vCores, 64 GB and 720 vCore-hours per month for 12 months, a single instance per subscription.
- **Run schedule**: weekdays, from 09:00 to 17:00 (Paris time), about 176 hours per month, within the offer.
- **Authentication**: Microsoft Entra only, set at creation, with no public endpoint.

## Consequences

- **Creation**: long, sometimes several hours. It is started without waiting, and the script never starts it again if the instance exists.
- **Network**: once the instance owns its subnet, the service manages the rules of its NSG and route table. The scripts never redeploy them.
- **Demo outside the schedule**: start the instance with `demo.ps1 -Phase Start`.
- **Cost**: if the free offer is not available, the instance becomes paid. We would then keep it stopped outside the demo.
