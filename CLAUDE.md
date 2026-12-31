# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

OpenTofu (not HashiCorp Terraform CLI) configuration that manages all infrastructure for New England
Interactive Literature (NEIL): AWS, Cloudflare DNS/zones, GitHub repos, Sentry,
Stripe webhooks and Twilio. It's one root module with one state — no environments or workspaces — that
wires together the local modules under `modules/`. Everything is part of one big plan.

## Commands

This is infra-as-code, not an application — there is no build/test suite. The relevant commands:

- `tofu init -backend-config=backend.hcl` — required once per checkout; `backend.hcl` is gitignored
  and holds the local `profile` (AWS SSO profile name) used to reach the state bucket. Not needed in
  CI, which runs `tofu init -backend=false` and has no AWS access.
- `tofu plan` / `tofu apply` — `secrets.auto.tfvars` (gitignored) supplies the `aws_profile` variable
  automatically; you need an active `aws sso login --profile neil` session first.
- Agents may run `tofu plan` on changes the user approved, without asking. A plan runs the code as written, with full
  admin access, so ask before running `tofu init` or `tofu plan` when:
  - new outside code comes in: a new provider or module source, a moved module pin, or a changed `.terraform.lock.hcl`;
  - the configuration gains a way to run commands, such as an `external` data source or a provider that does the same;
  - the branch isn't all the user's: another person's pull request, a Dependabot bump, or commits they didn't ask for.
- `tofu validate`, `tofu fmt` — also run in CI (`.github/workflows/terraform.yaml`) on every push:
  `tofu fmt -check`, `tofu init -backend=false -input=false`, `tofu validate`. Run these yourself before considering
  a change done.
- `.github/workflows/plan.yaml` runs `tofu plan` on pull requests once a reviewer approves the `plan` environment, and
  posts only resource addresses, actions and changed attribute names, because logs here are public (`ci_plan.tf`).
  It skips drafts and pull requests that touch nothing in its `paths` list. `scripts/approve-plan.sh [PR]` is how a
  human reviews the diff and approves; agents don't run it.
- No CI step ever applies — applies are run locally by a human.

## Secrets

Nearly every credential (API keys, tokens, IAM secrets exposed to Terraform) lives in SSM Parameter
Store under `/neil-terraform/<name>`, read once in `state.tf` via
`data.aws_ssm_parameters_by_path.neil_terraform_secrets` and exposed everywhere else as
`local.secrets["<name>"]`. When a resource needs a new secret, add the SSM parameter (out of band,
via AWS CLI/console) and reference it through `local.secrets`, rather than a new `.tfvars` variable.
`aws_profile` is the one exception — it authenticates the provider itself, so it stays a plain
tfvar in `secrets.auto.tfvars`. Modules don't read `local.secrets`; the root passes each value in.

## Shared modules

Most nontrivial resources come from two external module sources, both pinned to a commit
hash held in a local in `module_versions.tf`; use `${local.neil_modules_ref}` or `${local.intercode_ref}` as the `ref` of
any new source. Intercode sources use GitHub's commit archive URL, which downloads far faster than a git clone. Run `scripts/bump-modules.sh` to move the pins to the latest `main`:

- `github.com/neinteractiveliterature/neil-terraform-modules` — generic building blocks:
  `cloudflare_permissions`, `cloudflare_apex_redirect`, `cloudfront_with_acm`,
  `forwardemail_receiving_domain`, `ses_sending_domain`, `sst_github_deployment`.
- `github.com/neinteractiveliterature/intercode//terraform/modules/*` — Intercode-app-specific:
  `intercode_aws_resources`, `sentry`, `ses_email_receiving`, `forwardemail_receiving`. This lives in
  the separate `intercode` app repo, not here.

## Layout

The root holds providers, shared accounts and users, and the module calls. Each app has its own root file
(`intercode_production.tf`, `rotator_production.tf`, …) with its GitHub repository and its module call.

- `modules/intercode_deployment`, `listmonk`, `neil_website`, `rotator`, `larp_library`, `game_wrap` — one
  deployment of one app.
- `modules/shared_infrastructure` (VPC, production ECS cluster and load balancer, Postgres server, Twilio),
  `ecs_cluster`, `infrastructure_repo` — what apps run on, and this repository's own setup.
- `modules/managed_domains` — one file per domain: the zone, its settings, apex redirect, inbound mail and DNS
  records. When adding a domain, copy the most recently touched file rather than inventing a new shape.
- `modules/postgres_database`, `versioned_secret` — building blocks that other modules call.

## Module design

The idea is that each module owns one thing completely, and the root wires things together.
`intercode_deployment` is the model for app modules.

1. **Own everything the thing needs.** An app's database, roles, SSM parameters, Sentry project and IAM live in
   its module, so adding or removing an app happens in one place.
2. **Shared things stay outside and are passed in**: the load balancer, Postgres server, DNS zones, GitHub
   repositories.
3. **Every app module can be deployed more than once.** Names, domains, paths and buckets come from inputs (SST
   apps take a `stage`). Anything only one copy can hold, such as a repository's Actions secrets, sits behind a
   flag (`github.set_secrets`, or `set_variables` for Intercode).
4. **Extract repeated mechanics** into a module of their own, as with `postgres_database`.
5. **Building blocks return values** and let the caller decide what to do with them. `versioned_secret` generates
   secrets; it doesn't assume a JSON format or an SSM parameter.
6. **Group related inputs into objects** (`database`, `sentry`, `github`) rather than many flat variables.
7. **A refactor changes no infrastructure** (see `moved` blocks below). Make new behavior a separate change.

Pitfalls that `tofu validate` doesn't catch:

- A module without `required_providers` for `cloudflare` or `github` gets the `hashicorp/` provider of the same
  name. Watch for unexpected additions to `.terraform.lock.hcl`.
- A module copied from another can keep the original's names, slugs or SSM paths. Read the plan.
- A module's outputs aren't visible to `tofu output` until the root re-exports them (`outputs.tf`).

## Database

One shared RDS Postgres instance, `aws_db_instance.neil_production`
(`modules/shared_infrastructure/neil_production_db.tf`), hosts every app's database, each with its own role
(e.g. `intercode_production`). Databases and roles are managed directly against the live instance with the
`cyrilgdn/postgresql` provider (not through the AWS provider), by way of `modules/postgres_database`. Its
password rotation is described in `docs/rotating-database-passwords.md`. Migration to RDS IAM authentication is in progress on a per-role basis: granting a role
`rds_iam` immediately invalidates its stored password (not a gradual coexistence), so only do this
once the consuming app is confirmed to generate its own IAM auth tokens.

- **A `tofu apply` that reports success does not mean an RDS setting took effect** — some changes
  (e.g. IAM auth) land in `PendingModifiedValues` rather than applying immediately. Verify against
  live AWS state (`aws rds describe-db-instances`) and force with `apply-immediately` if needed.
- `aws_rds_reserved_instance.offering_id` is read fresh (and differently) from AWS's catalog on every
  plan; it's set to `ignore_changes` deliberately — don't remove that, and don't treat drift here as
  real.

## `moved` blocks

Refactors need `moved { from = ... to = ... }` blocks, collected in `imports.tf`. After moving things, run
`tofu plan`: a clean refactor shows 0 to add, change or destroy. When a move is NOT a clean rename (it forces a
resource recreation because a name changed), say so in a comment with the manual follow-up that implies (e.g.
re-confirming SNS subscriptions, updating app credentials), rather than letting resources be deleted and
recreated silently.

- Moving a whole `module` call takes one block; its instances come with it.
- To move something back where it was, remove the original block as well, or the two make a cycle.
- Adding `count` to a resource that earlier blocks already move may need an explicit move to `[0]`.

## Scope discipline (infra-specific)

- Implement the smallest change that resolves the issue. Do NOT expand IAM policies, replace existing
  auth mechanisms, or refactor adjacent code unless explicitly asked.
- When an approach requires a `null_resource`/`local-exec`, or otherwise lacks drift detection, stop
  and ask before proceeding.
- For RDS changes, verify the setting actually applied (check `PendingModifiedValues`) rather than
  trusting a successful `apply`.
