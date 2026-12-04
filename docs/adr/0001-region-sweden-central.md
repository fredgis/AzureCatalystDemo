# ADR 0001: Sweden Central region

In short: the demo runs in Sweden Central, the cheapest region that offers small VM sizes.

## Context

- **Cost**: it must be kept as low as possible.
- **France Central**: in the demo subscription, it only offers the recent "v7" VM sizes, without the cheap small B-series sizes.

## Decision

All resources are in **Sweden Central**.

## Consequences

- **Sizes**: the VMs can use the B-series (Bsv2), the cheapest one.
- **Bastion Developer** (free) is available in this region.
- **SQL Managed Instance**, its free offer and Azure Database Migration Service are available.
- **Latency**: negligible for a demo.
