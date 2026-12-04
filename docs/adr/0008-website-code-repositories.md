# ADR 0008: the website code lives in app/, and in its own "customer" repository

In short: `app/ContosoOrders` in this repository is the reference copy of the website code. The `App` phase publishes it to a separate private repository, `contoso-orders`, which plays the customer's repository: the Modernize CLI works there and opens its pull request there.

## Context

- **The Modernize CLI works on a whole repository**: it assesses everything it finds, commits on a branch and opens a pull request. On this repository, it would also assess the demo scripts and the cockpit, and mix its pull request with the demo's own commits.
- **Two versions must stay alive**: the 2014 code, deployed to IIS by the `App` phase, and the modernized code, deployed to App Service by the `Deploy` phase. In one repository, merging the modernization would replace the code the `App` phase deploys.
- **Azure Catalyst links a discovered web app to its code repository**, like at a customer.
- **The approved plan** puts the website code in a GitHub repository, with a pull request shown in the demo.

## Decision

- **Reference copy**: `app/ContosoOrders`, in this repository. Changes to the original website are made here.
- **Customer repository**: `contoso-orders` (private), created by the `App` phase, which pushes the original code once and tags it `legacy-2014`. After that, `main` belongs to the repository history: the Modernize CLI pull request is merged into it, and the `App` phase never overwrites it.
- **Pull requests**: the presenter asked for them to be merged without waiting for a human review (GitHub does not let an author approve their own pull request).
- **Everything else stays here**: the plan, the reports and the evidence of each step are copied to `artifacts/`.

## Consequences

- **Two repositories to know**: the cockpit links to both the code repository and the pull request.
- **Steps 2 and 4 read the original code**: `scripts/modernize.ps1` runs the Modernize CLI in a git worktree of the `legacy-2014` tag (`legacy-2014\contoso-orders`, next to the clone), never on `main`, which holds the merged modernization. The analysis and the plan read the tag as it is; each execution commits on a new branch `modernize/to-azure-<date>` from it.
- **Reversible**: to use a single repository instead, the Modernize CLI can run on `app/ContosoOrders` (`--source`). The `App` phase would then deploy the original code from a tag, and the `Deploy` phase would build from a worktree of the modernization branch.
