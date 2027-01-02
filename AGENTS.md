# Agent guide: project-commands

This repository is a public spec: one set of `just` command names for every project, whatever stack runs underneath. Read `SPEC.md` first; it is the source of truth. This file tells you how the spec came about and how to maintain it.

## What this repo is

- **A spec, not a tool.** Projects copy `templates/justfile` and `templates/scripts/` once, then own them. Nothing here is installed as a dependency, and nothing runs in production.
- **Names only.** The justfile names things; each recipe calls a script in `scripts/`. The scripts do the work with the project's own tools, and CI calls the scripts directly.
- **Stack-neutral.** The spec must never name an underlying tool in a command name (no Docker, DDEV, npm, artisan, Terraform or OpenTofu). Tools may appear only inside `examples/` and `profiles/`.

## Decisions already made (don't reopen without the owner)

These came from the owner's review, one by one:

- **Target first, then the step:** `just deploy stage`, `just deploy stage rollback`, `just infra stage plan`, `just edge prod purge`. Leaving out the step runs the group's main job.
- **Groups are plain recipes with arguments** (`deploy +args` → `./scripts/deploy "$@"`). just's modules can't be used: `just deploy stage` would look for a recipe named `stage` inside a module. Tested with just 1.60.0.
- **One name per command.** The only alias is `just ssh` for `just shell`, because the owner prefers it. Add no other alias.
- **`format` and `lint`** (not `fmt`); **`console`** (not `repl` or `tinker`).
- **Environments:** `stage`, `preprod`, `prod`. No `local`: the everyday recipes are local by definition. `production` and `staging` are refused with "did you mean …?", never aliased.
- **`just pull`** pulls the current branch from git. **`just pull <env> db|files`** downloads and applies an environment's data; **`just fetch <env> db|files`** only downloads. **`just pull front`** downloads built front-end assets from another repository. Data only ever moves down; there is no data push.
- **`just dev [part…]`** runs the watchers together (`front`, `store`, `queue`, `schedule`, `logs`). `just dev front` replaced `just build front --watch`. `just build front` stays for a one-off front-end build.
- **Caches:** `just clear [part]`, `just clear <env> [part]`, `just optimize`. No `optimize <env>`: deploys do it.
- **`just security [code|secrets|deps|config]`** is part of `just check`, where the pattern scans (`code`, `config`) report only and committed secrets and `deps` findings still fail (owner's decision, 0.6.0 and 0.9.0). `just deps` covers upgrades only (`outdated`, `upgrade`).
- **Releases:** `just release` builds the package (`just release tag <version>` tags). `just publish <target>` sends to a public repository (for example `wporg`) and refuses a version already published. `just upload <target>` copies to private storage (for example `dropbox`) and may replace a version after asking.
- **`edge`** is a shared group; the provider (CloudFront, Cloudflare) comes from settings.
- **`servers` group, action first:** `just servers <action> <target>` with `find`, `ping`, `run`, `patch`, `reboot`, `report`, `logs`, `diagnose`. The owner chose action first here because host names are open-ended; every other group stays target first. The owner picked the name `servers` over `hosts`, `fleet` and `nodes`.
- **Provider-specific actions are flags:** `just servers reboot web-3 --ec2` (the owner's choice over `--hard` and `ec2-reboot`). Provider names never go in a command name.
- **`diagnose`, not `diag`;** `status` is the quick health check, `diagnose` gathers evidence after an incident.
- **Profiles live on `main` under `profiles/<name>/`,** not on branches that follow `main`. They fill in scripts for one local stack and never change a name. `profiles/ddev/` is a generic DDEV base with Laravel, WordPress and Craft CMS sections, picked from the project type in `.ddev/config.yaml`. Profiles share the repository's version. The DDEV profile reads its section of `scripts/settings.env` (named `scripts/profile.env` before 0.10.0) and runs `scripts/<recipe>.local` hooks (owner's defaults, 0.5.0). Its one exception to "every tool runs inside DDEV" is the `store` part, which runs an app-store platform's command line on the host. The WordPress section (0.7.0) covers a plugin repository and a site repository, not Bedrock; the Craft CMS section came in 0.8.0; a raw artisan passthrough (`just artisan …`) stays out because it puts a tool in a recipe name.
- **Safety (owner's decisions, 0.9.0):** `CONFIRM=<target>` is the only confirmation variable; saved plans are for `infra` only (no `deploy apply`); scrub lists for `prod` copies deny by default and replace JSON columns whole; committed secrets fail `just check`, pattern findings don't.
- **Settings and deploys (owner's decisions, 0.10.0):** one committed `scripts/settings.env` (a profile's settings in their own section) plus a git-ignored `settings.local.env`; hosts only as SSH aliases, never in the repository; a laptop deploy to `stage` may ship uncommitted changes with a marker in the release name, while `prod`, `preprod` and CI refuse them; `deploy prod diagnose` redacts identities when `prod` is private.
- **Names (owner's decisions, 0.11.0):** a shared local `queue` group (remote queues go through `deploy <env> run`); projects may add their own steps inside shared groups, named after the job and never reusing a shared step; `APPS` and `PACKAGES` settings, with `--only <name>`.
- **Check and db (0.12.0, approved by the owner's reviewer):** `just check` runs every step even after one fails, then prints a summary and fails when any step did; `just db export [file]` is the local source for `db import`.
- **Console, tool mapping and redaction (0.13.0, approved by the owner's reviewer):** `just console <command…>` runs one framework command; `TOOL_ENV_<GROUP>_<ENV>` maps a tool's environment per group and `-` means the tool's default on purpose; a private `prod` redacts every read-only output; dependency advisories keep failing `check` even when an older CI doesn't run them.
- **Tool mapping and edge targets (0.14.0, approved by the owner's reviewer):** a group with any `TOOL_ENV_<GROUP>_*` key never falls back to `TOOL_ENV_<ENV>`; an `EDGE_TARGETS` entry may name its environment (`name:env`) and then follows that environment's rules.
- **Minimum just version: 1.60.0.**

## Safety rules the spec carries

Remote changes name their target and the script asks by typing the target's name (not y/N). `CONFIRM=<target>` passes only for that exact target, set for one command. CI passes without asking only when CI=true, there's no terminal, the CI system's own variable is set, the job's environment is the target and HEAD is the CI commit; debug tracing stops it. `templates/scripts/lib/confirm.sh` implements this; keep it and the spec in step.

## How to change things

1. **Change `SPEC.md` first,** then `templates/justfile`, the script stubs, the examples and `README.md` so they all match. A profile's `scripts/settings.env` starts with a copy of `templates/scripts/settings.env`: change both.
2. **Check the template** with `just --justfile templates/justfile --list` and a dry run such as `just --justfile templates/justfile -n deploy stage rollback --to 3`. Check scripts with `bash -n`.
3. **Version with semantic versioning:** a renamed command or a changed meaning is a major version; a new command is a minor version; wording is a patch. Update the version at the top of `SPEC.md`, the comment at the top of `templates/justfile`, and `CHANGELOG.md`.
4. **Propose before building.** The owner decides names. Suggest a change with a short reason, and make it after they agree.

## Writing style

- Plain, short English. Sentence case. No "please", "successfully" or "e.g.".
- Facts only: every rule must be something a project can follow and check.
- Keep the spec free of the owner's own company, product, server and people names. Public tools and services are fine as examples: `wporg`, `npm`, `dropbox`, CloudFront, `--ec2`. Tool names still never go in a command name.

## Commits

- Short, human commit messages (a few words, imperative: "Add edge group").
- No AI attribution: no `Co-Authored-By` line, no "Generated with" footer, no tool names in messages or pull requests. The person who commits owns the change.
- Never commit `.env` files, secrets, release packages or database dumps (see `.gitignore`).
