# Project commands

Version 0.15.1 (draft)

Every project names its [`just`](https://just.systems) recipes the same way, whatever runs underneath, so anyone moving between projects types the same words.

- **Names say what, never how.** A recipe is named after the job (`test`, `deploy`), never after the tool that does it (Docker, a container tool, npm, a framework's command line, an infrastructure tool).
- **Any stack.** A project may run in containers, in a local virtual machine, or with a package manager alone. The names stay the same; only the recipe bodies differ.
- **Thin recipes.** A recipe calls a script; the script holds the logic, prompts and refusals. CI calls the scripts directly and never needs just.
- **Sources.** just's manual, GitHub's "Scripts to Rule Them All" (`setup`, `update`, `test`, `console`), and common habits in Rails, Laravel and Node projects.

## The naming rules

1. **Short, lowercase words naming the job; dashes only.** `env-setup`, `queue-listen`. No `:`, `_` or capitals.
2. **No tool names in recipe or group names.** `start`, not `docker-up`; `infra`, not `terraform`.
3. **When a command has a target, the target comes first, then the step.** `<group> <target> [command] [options]`, for example `just deploy stage` and `just deploy stage rollback`. Leaving out the command runs the group's main job. A command with no target takes the step straight after the group (`just db migrate`). The `servers` group is the one exception: its targets are open-ended host names, so the action comes first (see Servers).
4. **The target is an argument, never part of the name.** No `deploy-prod`.
5. **No default target** for a recipe that changes something remote. Leaving it out is an error.
6. **Short, fixed environment names:** `stage`, `preprod`, `prod`. Long forms such as `production` are refused with "did you mean prod?", never accepted as aliases. Local work has no environment name: the everyday recipes are local by definition.
7. **One name per command; aliases only where this spec lists them.** `start`, not both `start` and `up`.
8. **A shared name means the same thing in every project.** A project that needs an extra step puts it inside that recipe.
9. **Options are real flags after the words:** `--force "<reason>"`, `--to <release>`. A flag that skips a safety step takes a reason.
10. **A bare `just` lists the recipes** and never runs anything.

## How recipes are written

- **One `justfile` at the repository root.** If the app lives in a subfolder, the root recipes change into it.
- **A comment line above every public recipe,** starting with a verb. `just --list` shows it as the recipe's help.
- **`set positional-arguments`** at the top, and arguments passed on as `"$@"`, so text with spaces is never split again.
- **Arguments are lowercase words:** `env`, `command`, `release`. Optional lists are `*args`; required lists are `+args`.
- **A group is one recipe that takes its target and step as arguments** and hands them to one script: `deploy +args` runs `./scripts/deploy "$@"`. just's modules can't be used for groups, because a module needs a recipe name straight after the group (`just deploy plan`), which breaks the target-first order.
- **Helpers start with `_`** (`_require-local`), so `just --list` hides them.
- **Every recipe lives in the root justfile,** so it works on a fresh clone before anything is installed.
- **No `[confirm]` as a safety guard:** `--yes` skips it. The script asks for the target's name instead.
- **No secrets, hosts or addresses in the justfile.** They come from each environment's settings.

```just
set positional-arguments

# Run the tests the way CI runs them
test *args:
    ./scripts/test "$@"

# Rebuild the local database and demo data (asks first)
reset:
    ./scripts/reset

# Deploy: just deploy <env> [step]
deploy +args:
    ./scripts/deploy "$@"
```

## Settings and environments

A project's settings that aren't secret live in one committed file, `scripts/settings.env`, one `KEY=value` per line. The scripts read it; the justfile never does.

- **`scripts/settings.local.env` overrides it on one machine** and is git-ignored. A committed `scripts/settings.local.env.example` lists the keys a fresh clone must fill in. A variable set in the environment wins over both files, for one run.
- **Secrets never go in either file.** They come from the environment, a secret store or the provider at run time.
- **Host names and addresses never go in the repository.** Settings name an SSH alias (`app-prod`); `~/.ssh/config`, outside the repository, maps it to the host, and CI supplies the same alias. `just doctor` flags any settings value that looks like an IP address or a host name.
- **A deploy tool's own configuration files** (for example one file per environment under `deploy/`) are out of scope: they stay the tool's. The same rule holds for them: no secrets, hosts or addresses.
- **A profile's settings** go in their own marked section of `scripts/settings.env`.

A tool's own environment names are mapped in settings:

- **The environment list stays `stage`, `preprod`, `prod`.** A tool's own names (a command line's `--env staging`, a CI environment called `production`) are mapped one line per environment, for example `TOOL_ENV_PROD=production`. CI environment names are mapped the same way (`CI_ENV_PROD=production`); without a mapping the CI environment must carry the target's name.
- **A group whose tool names environments differently** maps them for that group alone: `TOOL_ENV_<GROUP>_<ENV>` (`TOOL_ENV_EDGE_PROD`, `TOOL_ENV_DEPLOY_STAGE`) wins over `TOOL_ENV_<ENV>` in that group's scripts. Once a group maps any environment of its own, it never falls back to `TOOL_ENV_<ENV>`, which holds another tool's names: a missing key for that group refuses and names the key to add.
- **Every environment the project uses is mapped.** A missing or empty mapping refuses; a script never falls back to the tool's default by accident, which for some tools is production.
- **`-` maps to the tool's own default environment** (a command line run with no `--env`), asked for on purpose: `TOOL_ENV_EDGE_PROD=-`.
- **A tool environment with no counterpart here** (a worker's `test`) isn't exposed as an environment. It maps to `stage` only if it touches no production system (database, storage, queues, accounts). Otherwise it stays in the tool's own hands, or it becomes a free `infra` target that asks like `prod`.
- **`infra` targets other than environments** (`shared`, `backup`, `bootstrap`) are free names listed in settings. They ask like `prod`. `infra` checks each target against its module folders: a target that settings don't list, or that has no module folder, refuses.

## Everyday recipes

Every project has these names, with no group. They act on the local machine only.

| Recipe | Meaning | Must never |
| --- | --- | --- |
| `just` | List every recipe with its comment | Run anything |
| `just doctor` | Check this machine: tool versions, services running, access to private packages, local settings present | Change anything |
| `just setup` | First run after cloning: install locked dependencies, create missing local settings, prepare the database, add demo data | Overwrite settings, keys or data on a second run |
| `just update` | After a pull or branch switch: locked dependencies and pending database changes | Run git or upgrade dependencies |
| `just reset` | Rebuild the local database and demo data from scratch | Run without asking, or anywhere but locally |
| `just start` | Start the local environment (services, dev server) | Touch other projects |
| `just stop` | Stop the local environment | Touch other projects |
| `just restart` | Stop, then start | Touch other projects |
| `just logs` | Follow the local logs | Change anything |
| `just test [args]` | The tests, run the way CI runs them | Differ from CI |
| `just format [path…]` | Format the code, or only the paths given | Only report |
| `just lint [path…]` | Report style and static-analysis problems, in the code or the paths given | Change files |
| `just check` | The same checks CI runs before a deploy | Skip a check CI runs |
| `just build` | Build everything for production locally. `just build front` builds the front-end assets only (styles, scripts, images). Never the deploy package: that's `just deploy build` | Publish anything |
| `just console [part \| command…]` | An interactive session inside the local app. `just console db` opens the local database's client, `just console cache` the local cache's. Any other words run one command of the framework's command line, then return | Connect to a deployed app |
| `just shell` | A shell inside the local environment. Alias: `just ssh` (the only alias) | Connect to a server |

In a project with no services to run (a package manager alone), `start` runs the dev server, and `stop` and `restart` may be left out.

- **`start` and `stop` cover every local service the project needs,** a separate test stack included. `stop` says what it leaves running on purpose (shared services, other projects).
- **`restart` says whether it rebuilds** services whose build definition changed, or only restarts them.
- **`check` runs every step, even after one fails,** then prints a summary of what passed and what failed, and fails when any step did. A project's own checks are a step like the others. A setup step that runs before the checks (a profile's `check.before` hook) is a gate: when it fails, no check runs. `check` may be stricter than an older CI on purpose (dependency advisories fail it): the fix is to add the missing check to CI, not to loosen `check`.
- **`just console <command…>`** gives a project's own framework commands one shared name, with no project group for each: `just console queue:prune-failed`. `db` and `cache` on their own keep their meaning; with more words after them they are framework commands too. Without a terminal (piped, in a script) the command runs without prompts, and its exit status is the recipe's.
- **`test` checks that what it needs is running,** a test database included, and fails with a clear message when something is missing.
- **Paths for `format` and `lint`** are relative to the repository root. `format` makes sure the running environment sees what it wrote. Hooks get the paths and may ignore them. With paths, `lint` still runs the whole-project checks its hooks add.
- **Scripts a framework ships** (a package manager's `setup` or `dev` script) stay where they are. A recipe may call one from inside its script when it does the same job, but never both that script and the recipe's own steps for the same job.

### Several apps in one repository

One justfile at the root still covers them all. Settings list them:

- **`APPS`:** apps, each with its own test, lint and format commands, where they run (the local environment or the host; for local recipes only), the host runtime version and tools it needs. The commands run from the repository root; the app's folder is for `--only` paths and `doctor`. An empty command means the app has none. Deploys stay per app, in the project's own scripts.
- **App names** are lower case words with dashes; settings keys use them in upper case with underscores, and two names that map to the same key are refused.
- **`PACKAGES`:** library folders, for `test`, `lint` and `security` only. A listed folder that is missing (on a fresh clone, in CI) is skipped without a message.
- **A bare recipe covers everything; `--only <name>` narrows it** to one app or package.
- **A nested repository that is cloned on its own** gets its own justfile. A parent may call its local recipes, never its remote groups (`deploy`, `infra`, `edge`, `servers`, `publish`, `upload`).

## Development watchers

`just dev` runs everything that watches for changes during development, together in one terminal. `just start` brings the services up in the background; `just dev` runs the watchers in the foreground on top of them.

| Recipe | Meaning |
| --- | --- |
| `just dev` | Run every watcher the project lists, side by side; each output line starts with its part's name; Ctrl-C stops them all |
| `just dev <part> [<part> …]` | Run only the named watchers |

The project names its parts in settings. Common ones:

| Part | What it watches |
| --- | --- |
| `front` | Front-end assets: rebuilt on every change until stopped |
| `store` | An app-store platform's dev session: the tunnel, extensions and live preview |
| `queue` | A queue worker that restarts when the code changes |
| `schedule` | The scheduler, running due tasks every minute |
| `logs` | The app's log, followed |

- **`just dev` starts the services first** if they aren't running, and leaves nothing running after Ctrl-C.
- **If one watcher stops with an error, `just dev` says which** and stops the rest, so a dead watcher never goes unnoticed.
- **A watcher that changes remote settings** (a platform dev session updating an app's URLs) uses a development app only, named in settings, and never the production app's settings.
- **A part that runs outside the local environment** (a platform's own command line on the host) is checked by `just doctor`: installed, right version, signed in.

## Caches

Two words cover caches: `clear` empties them, `optimize` builds them the way production does.

| Recipe | Meaning | Asks first |
| --- | --- | --- |
| `just clear` | Clear every local cache: data, config, routes, views and compiled files | Never |
| `just clear <part>` | Clear one part: `cache`, `config`, `routes` or `views` | Never |
| `just optimize` | Build the config, route and view caches locally, as production does | Never |
| `just clear <env> [part]` | Clear the caches on an environment | On `prod` |

- **`optimize` is for checking production behaviour locally;** `just clear` undoes it. Day-to-day local work runs uncached.
- **Deploys optimize by themselves,** so there is no `just optimize <env>`.
- **Part names are fixed** and never clash with environment names, so `just clear routes` and `just clear stage` read unambiguously.

## Security checks

`just security` runs every static security check on the code in the repository, without running the app or reaching any environment.

| Recipe | Meaning | Asks first |
| --- | --- | --- |
| `just security` | Run all static security checks and report | Never |
| `just security code` | Scan the code for risky patterns (injection, unsafe input handling, weak crypto) | Never |
| `just security secrets` | Find keys, passwords and tokens committed to the repository, history included | Never |
| `just security deps` | Check the locked dependencies against known vulnerabilities | Never |
| `just security config` | Check the app's own security settings (debug off, secure cookies, headers) | Never |

- **Report only:** it never changes files. A finding that is accepted on purpose is marked in the code with a reason, never silenced in the recipe.
- **`just check` runs it, with the pattern scans reporting only.** In `check`, findings from `code` and `config` are printed but never fail it; `deps` and `secrets` findings do. `just security` on its own fails on high and medium findings, so a project or its CI can run it strictly.
- **Output is a short list:** severity, file and line, and what to do. `--json` writes a machine-readable report.

## Shared groups

Work beyond the everyday comes in groups, named after the job.

| Group | Covers | Example |
| --- | --- | --- |
| `deploy` | Releases to an environment, rollbacks, settings, commands on the deployed app | `just deploy stage plan` |
| `infra` | The cloud or server resources an environment runs on | `just infra stage plan` |
| `edge` | CDN settings, edge functions and workers, static sites | `just edge prod purge` |
| `servers` | The machines themselves: commands, updates, reboots, logs | `just servers reboot web-3` |
| `db` | Local database work beyond `reset` | `just db migrate`, `just db seed`, `just db export` |
| `queue` | Local queue work: jobs waiting and failed, and the workers | `just queue status`, `just queue reload` |
| `deps` | Dependency upgrades (never part of `update`) | `just deps outdated`, `just deps upgrade` |
| `release` | Release packages, versions and tags | `just release`, `just release tag 1.4.0` |

A project adds a group only when it has three or more related recipes; otherwise it adds a single recipe.

- **`db seed` runs the project's seeders as they are.** The spec doesn't promise they can run twice; `reset` is the way back to fresh demo data.

### Queue recipes

The `queue` group is local only. A queue on an environment is reached through `just deploy <env> run "<command>"`, with its confirmation rules.

| Recipe | Meaning | Asks first |
| --- | --- | --- |
| `just queue status` | Jobs waiting on each queue, failed jobs, and whether the workers run | Never |
| `just queue failed` | List failed jobs: id, class, queue and time only, never payloads or error messages | Never |
| `just queue retry <id>` | Put one failed job back on its queue | Never |
| `just queue retry all` | Put every failed job back | Always |
| `just queue clear [<queue>]` | Delete the jobs waiting on that queue, or on every queue. Failed jobs stay | Always |
| `just queue clear --failed` | Delete the failed jobs | Always |
| `just queue reload` | Restart the workers so they load new code, letting running jobs finish. The scheduler is left alone | Never |
| `just queue watch` | Run the workers in the foreground on every queue the project uses | Never |

- **The queues come from the project's own queue configuration** when it lists them (a queue dashboard's supervisors), else from settings, which must then list every queue. Each step prints the list and where it came from, and `clear` names the exact queues it empties.
- **`watch` runs only when no background worker does;** otherwise it says how to stop that worker first.

## Deploy recipes

One `deploy` group covers every kind of hosting (servers, containers, serverless). The environment comes first and the step second, so the everyday deploy is just the environment: `just deploy stage`.

| Recipe | Meaning | Asks first |
| --- | --- | --- |
| `just deploy <env>` | The everyday deploy: checks, build, release | On `prod` |
| `just deploy <env> plan` | Show every step; change nothing | Never |
| `just deploy <env> rollback [--to <release>]` | Switch back to an earlier release | Everywhere |
| `just deploy <env> releases` | List the releases and which one is live | Never |
| `just deploy <env> env-setup` | Write the environment's settings and secrets, asking for each value | On `prod` |
| `just deploy <env> env` | Apply changed settings | On `prod` |
| `just deploy <env> run "<command>"` | One command on the deployed app (a migration, a one-off task) | On `prod` |
| `just deploy <env> logs` | Follow the deployed app's logs | Never |
| `just deploy <env> status` | Read-only health checks | Never |
| `just deploy <env> diagnose` | Gather evidence after an incident into a git-ignored `reports/` folder; change nothing | Never |
| `just deploy <env> backup` | Back up the data and settings | On `prod` |
| `just deploy <env> restore-test` | Restore the latest backup somewhere throwaway, to prove it works | Never |
| `just deploy build` | Build the deploy package only (no environment) | Never |

Options: `--force "<reason>"` and `--break-lock "<reason>"` ask on every environment. Environment names come from a fixed list, so `build` is never mistaken for one.

- **`deploy <env> plan` only shows;** it saves nothing, and there is no `deploy apply`. A project that needs a saved deploy plan keeps it in its own scripts.
- **A rollback asks on every environment.** Listing releases never asks.
- **Uncommitted changes:** a deploy from the laptop to `stage` may ship them, with a visible marker in the release name (for example `-dirty`). `prod`, `preprod` and every deploy in CI refuse them.
- **Through CI:** `just deploy <env>` may start the project's protected CI deploy instead of deploying from the laptop. It shows the commit and the pipeline before the `prod` question, prints the pipeline and job it started, then waits for the result or gives its link. It refuses when the checked-out commit isn't pushed, when the working tree differs from it, or when it isn't the tip of the branch the protected job deploys from.
- **The CI token is a secret,** from the environment or a credential store. `just doctor` says when it's missing.
- **Only the steps it has:** a step the project doesn't offer prints `<step> isn't offered by this project: <reason or where to go instead>` and exits 1. It is never silently missing, and never a different action.

`diagnose` gathers evidence after an incident: logs around a time, recent releases, queue and error counts. `status` stays the quick health check, and `servers diagnose` stays for the machines.

- **It writes to a git-ignored `reports/` folder,** changes nothing remote and never asks. It says what it couldn't gather rather than failing. A deploy may run it at the end.
- **It stores metadata by default:** never a setting's or secret's value.
- **Reports may hold personal data and aren't scrubbed.** They stay out of git and synced folders, and are deleted when no longer needed.
- **When a project declares `prod` private** in its settings, `deploy prod diagnose` redacts identities (names, IP addresses, emails, URLs) and says how many it redacted. Every other read-only output from `prod` (`status`, `releases`, `logs`, and the like in other groups) redacts emails, IP addresses and account ids, and says how many.
- **A project whose own `diagnose` ran status-style checks** keeps the old name for one release, printing `Use just deploy <env> status.`

## Infra recipes

The `infra` group changes the resources an environment runs on. Changes go in two steps: save a plan, review it, apply exactly that plan. Only `infra` saves plans.

| Recipe | Meaning | Asks first |
| --- | --- | --- |
| `just infra <target> init` | Prepare the tool for that target | Never |
| `just infra <target> plan [options]` | Save a plan of the changes | Never |
| `just infra <target> apply` | Apply only the saved plan; refuse a missing, old or changed one (below) | On `prod` and account-wide targets |
| `just infra <target> output` | Show the values the resources expose | Never |
| `just infra <target> validate` | Check the configuration | Never |
| `just infra <target> raw <args>` | Anything else (destroy, state changes, imports) | On `prod` and account-wide targets |

Targets are environments, plus account-wide ones such as `shared` or `backup`. Saved plans are kept out of git, because a plan can hold secret values.

`apply` takes no options, and refuses the saved plan unless all of these hold:

- **Same commit:** the plan was saved from the commit that is checked out now.
- **Fresh:** the plan is less than a day old.
- **Same variables:** the variable files the tool reads on its own are unchanged since the plan (for example `terraform.tfvars`, `terraform.tfvars.json`, `*.auto.tfvars` and `*.auto.tfvars.json`).
- **Clean code:** the target's module folder has no changes, untracked files that aren't ignored included, and neither do the project's dependency lock files (for example `composer.lock`).
- **Same providers:** when the project commits the tool's provider lock file (for example `.terraform.lock.hcl`), it is unchanged since the plan. When the project doesn't commit it, `plan` and `apply` say it isn't checked.

- **One plan per target.** A new `plan` deletes the old one first. A plan that produced no output leaves no saved plan.
- **`apply` deletes the plan when it ends,** passed or failed.
- **Not caught:** vendored modules that drift from their lock, unless the project adds its own check.

## Edge recipes

The `edge` group deploys what runs in front of the app: CDN settings, edge functions and workers, static sites. The provider (for example CloudFront or Cloudflare) comes from the environment's settings, so the words are the same on every provider.

| Recipe | Meaning | Asks first |
| --- | --- | --- |
| `just edge <env>` | Deploy the edge code and settings to that environment | On `prod` |
| `just edge <env> plan` | Show what would change; change nothing | Never |
| `just edge <env> rollback [--to <version>]` | Switch back to an earlier edge version | Everywhere |
| `just edge <env> purge [path]` | Empty the CDN cache, all of it or one path | On `prod` |
| `just edge <env> secret <name>` | Set or replace one edge secret, asking for its value | On `prod` |
| `just edge <env> logs` | Follow the edge logs | Never |
| `just edge <env> status` | Read-only checks: what's live, certificates, cache rules | Never |

- **Targets may be zones as well as environments:** free names listed in settings, which ask like `prod`. A listed target may name the environment it belongs to (`test-worker:prod`); it then follows that environment's confirmation and privacy rules. Once the list is set it names every edge target, environments included, and `just edge` refuses any other name, before it looks up a tool mapping.
- **One provider per environment is the norm.** A project with several edge parts names them in settings and picks one with `--only <name>`.
- **`just deploy <env>` may run the edge step** when the project's settings say so; `just edge` is for changing the edge on its own.
- **The edge always names its environment.** A bare provider deploy that defaults to production is the mistake this group exists to prevent.

## Servers

The `servers` group works on the machines themselves, by host or by group as the inventory names them. Here the action comes first and the target second (`just servers reboot web-3`): host and group names aren't a fixed list, so putting the fixed action words first means a host can never clash with one.

| Recipe | Meaning | Asks first |
| --- | --- | --- |
| `just servers find <term>` | Find groups and hosts whose name matches | Never |
| `just servers ping <target>` | Check each host is reachable | Never |
| `just servers run <target> "<command>"` | Run one shell command on each host | On more than one host, or any production host |
| `just servers patch <target>` | Install operating-system and package updates | Always, by the target's name |
| `just servers reboot <target>` | Reboot through the operating system, one host at a time, waiting for each to come back | Always, by the target's name |
| `just servers reboot <target> --ec2` | Reboot through the cloud provider's API, for a host that doesn't answer (`--vultr`, `--hetzner` and others likewise) | Always, by the target's name |
| `just servers report <target>` | Report the installed library and package versions on each host | Never |
| `just servers logs <target>` | The last hour of logs; `--since <time>` for longer, `--follow` for live | Never |
| `just servers diagnose <target>` | Gather evidence after an incident: recent errors, resource use, restarts, failed services | Never |

- **A target is a host or a group** from the inventory. `all` is refused: a whole fleet is named by its group.
- **The provider flag must match the inventory.** `--ec2` on a host the inventory lists elsewhere stops before anything happens. Provider names are flags, never part of a command name.
- **Reboots and patches go one host at a time** by default. `--all-at-once "<reason>"` overrides it and asks again.
- **Output shows inventory names only.** Addresses appear only with `--addresses`, which keeps them out of terminal logs and agent sessions.
- **Masking:** a setting replaces inventory names, addresses and site names in the output with stable placeholders (`host-1`, `site-1`). It is on by default when the project declares `prod` private.

## Releases and publishing

A release is built once, then sent as is: `release` makes the package, `publish` sends it to a public repository (a plugin directory, a package registry, an app store), and `upload` copies it to private storage (a shared drive, a storage bucket).

| Recipe | Meaning | Asks first |
| --- | --- | --- |
| `just release` | Build the release package from the current tag, into a git-ignored `releases/` folder | Never |
| `just release tag <version>` | Set the version, update the changelog and tag the commit | Never |
| `just release check` | Build and test the package from the working tree into a temporary folder; no tag needed. It warns on uncommitted changes, and never tags, records a checksum or sends anything | Never |
| `just publish <target>` | Send the built package to that public repository | Always, by the target's name |
| `just upload <target>` | Copy the built package to that private storage | On first upload of a version; again to replace one |
| `just publish <target> --dry-run` / `just upload <target> --dry-run` | Show what would be sent and where, sending nothing | Never |

- **Targets are named in the project's settings,** for example `wporg` for the WordPress plugin directory, `npm` for a package registry, or `dropbox` for a shared folder; credentials never sit in the justfile.
- **Only the package built from a tag goes out,** with a clean working tree, and its checksum must match the one `just release` recorded.
- **The package's version must match the tag.**
- **Adopting `release`:** it refuses a commit with no tag, so a project that builds from its working tree today adds `just release tag` first, and uses `just release check` until then.
- **`publish` refuses a version already published:** public repositories can't take a release back. **`upload` may replace a version** in private storage, and asks before it does.
- **One command per target.** A project that sends to two places runs the command twice, so each asks and reports on its own.

## Data from an environment

`pull` and `fetch` follow git's meaning: `fetch` only downloads, `pull` downloads and applies. On their own they act on the git repository; with an environment they copy that environment's data down.

| Recipe | Meaning | Asks first |
| --- | --- | --- |
| `just pull` | Pull the changes from the remote git repository for the current branch | Never |
| `just pull front` | Download the built front-end assets from the repository that builds them, and put them in place | Never |
| `just pull <env> db` | Download a fresh database copy and replace the local database with it | Always (it replaces local data) |
| `just fetch <env> db` | Download a fresh database copy only, into a git-ignored `dumps/` folder | On `prod` |
| `just pull <env> files` | Download the uploaded files and put them into local storage | On `prod` |
| `just fetch <env> files` | Download the uploaded files into a separate folder, leaving local storage untouched | On `prod` |
| `just db export [file]` | Write a compressed copy of the local database into `dumps/`, with a dated name unless a file is given, and print its path | Never (it only reads) |
| `just db import <file>` | Import a fetched or exported database copy into the local database | Always |

- **`fetch <env> db` copies an environment's database; `db export` copies the local one.** Both write into the git-ignored `dumps/`, the source for `db import`.
- **Down only.** There is no `push` of data to an environment; data moves up only through deploys and the app itself.
- **`stage` is the everyday source;** `prod` copies are for debugging one problem.
- **A project may declare that `prod` is never a data source.** Then `pull prod` and `fetch prod` refuse, with no option to override.
- **A `prod` copy is scrubbed before it reaches the laptop,** by a scrub list committed in the project. The list names every table: what to replace, what to keep as is, or to leave the table out. It denies by default: a copy fails on any table the list doesn't mention. Columns that hold JSON or payloads are replaced whole, never scrubbed by key.
- **`--raw "<reason>"`** skips the scrub and asks again. It is refused when `prod` is never a data source.
- **The scrub key, or any key used for hashing, is never committed or printed.**
- **Scrubbed copies stay out of git and out of synced folders,** and are deleted when no longer needed.

The scrub list covers at least these kinds of data, wherever the project keeps them:

- People: emails, names, addresses, phone numbers, billing addresses and tax ids, social sign-in ids.
- Secrets: passwords, reset and activation tokens, OAuth and API tokens, passkeys and two-factor secrets, licence keys and purchase codes.
- Payments: card and payment details.
- Where people come from: IP addresses and their hashes, user agents, domains, marketplace usernames.
- Records of activity: sessions (payload, IP, user agent), audit and activity metadata, notification data, log tables.
- Payloads: queued jobs, failed jobs and webhook payloads, and cached API answers.
- Support: support messages and their attachments (the files, not only the rows).
- Infrastructure: server and host names.
- Values encrypted with the app's key, which must be replaced, because the local key can't read them.
- **Downloaded copies stay out of git.** A `pull` deletes its copy after the import; a `fetch` keeps it.
- **Options:** `--tables <list>` for part of the database; `--since <date>` or `--path <folder>` for part of the files.
- **After `just pull`,** run `just update` for new dependencies and database changes; `pull` itself never installs anything.
- **`just pull front`** reads the assets' source (repository and version) from the project's settings, never from the recipe. A project that always needs them runs it inside `just setup` and `just update`.
- **Putting the assets in place is part of `pull front`,** including any rewrite, through a setting or a `pull.local` hook. When it overwrites tracked files, it refuses uncommitted changes first and lists the files it replaced.

## Project recipes

A project adds its own recipes under group names of its own, and never reuses a shared name for something else.

- **Its own steps inside a shared group** are allowed, named after the job and never reusing a shared step name: `just deploy <env> finish`, `just deps lock`, `just setup packages`.
- **A switch** (a mode or a feature turned on and off remotely) is a project group named after the job, with no shared name: `just worker <env> mode shadow`. When the value lives in a committed file, the switch changes it one way only: edit the file and deploy. It prints the current value before asking. An emergency step asks once and nothing more.
- **Access and locks** that span environments name the account, not an environment: `just access <account> grant [--for 1h]`, `revoke` and `lock`. `grant` always asks; `lock` is local and never asks.
- **A recipe that uses an outside quota** (paid API calls, a rate-limited service) says so in its comment.
- **Name the group after the job:** `store` (an app-store listing), `plugin` (a plugin release), `queue`, `lock`, `access`.
- **Keep the order:** `just <group> <target> [command]`, or `just <group> <command>` when there is no target.
- **An everyday recipe that needs a project step gets it inside,** keeping the shared meaning (an asset download goes inside `update`).

| Instead of | Use | Why |
| --- | --- | --- |
| `deploy-worker` (production by default) | `just edge <env>` | Names the environment; asks on `prod` |
| `secret-put NAME` | `just edge <env> secret <name>` | Same |
| `link` (releases an app with no target) | `just store <app> link` | Names the app; asks first |
| `queue:listen` | `just queue watch` | No colons in just; the shared name |
| `deploy-site1` … `deploy-site9` | `just plugin <target> upload` | One recipe; the target is an argument |
| `temp-access` | `just access <account> grant` | Names what it grants access to |
| `YES=1` | `CONFIRM=prod` | Names what it confirms |

## Recipes that change something remote

A recipe that changes anything outside the laptop names its target, and its script asks before it acts.

- **What counts:** deploys and rollbacks, infrastructure, settings and secrets, store and plugin releases, uploads and syncs, cache purges, queue restarts, commands on a deployed app, locks, server access.
- **Typed confirmation, not y/N:** on `prod` and account-wide targets, the script prints what it changes and asks for the target's name. A rollback, `--force` and `--break-lock` ask on every environment.
- **Without a terminal** (agents, scripts), `CONFIRM=<target>` must name that exact target. A blanket yes never counts. `CONFIRM` is the only name: a tool with its own confirmation variable gets it set from `CONFIRM` inside the project's script.
- **`CONFIRM` is set for one command, never exported.** The script prints `Confirmed with CONFIRM=<target>`.
- **CI passes without asking only when all of these hold:** `CI=true`; there is no terminal; the CI system's own variable is set; the CI job's environment is named after the target, so a `stage` job can't reach `prod`; and the checked-out commit is the one CI is building. When only some hold, the script says which failed and asks as above; it never passes or fails without saying why.
- **Debug tracing stops a remote change in CI,** because it prints variables (for example GitLab's `CI_DEBUG_TRACE` and `CI_DEBUG_SERVICES`).
- **CI variables only skip the question.** A script never uses them to skip its own checks, such as the tests or a clean working tree.
- **People and agents never set CI variables on their machine.**
- **The CI system guards production with its own settings:** a protected environment or a required approval, and a protected branch. A manual job alone doesn't count. Production credentials are scoped to the protected environment. These settings live in the CI system, so `just deploy <env> status` or `just doctor` says it can't check them from the repository.
- **What is printed:** the environment, the kind of hosting, a server count or an account alias. Never a secret, host or address.
- **Deploys to `prod` and `preprod`, and every deploy in CI, refuse uncommitted changes** (see Deploy recipes).
- **Local-only recipes** (`reset`, `setup`) refuse to run against anything but the local environment.

## Profiles

A profile fills in the scripts for one local stack, so projects on that stack don't each write their own. Profiles live in this repository under `profiles/<name>/`, named after the stack.

- **Scripts only.** A profile never adds, renames or redefines a shared recipe: the names, meanings and refusals in this spec hold unchanged.
- **`PROFILE.md`** states the spec version the profile follows, what the machine needs, what each recipe runs, and any extra rules.
- **Settings and hooks.** A profile reads what differs between projects from its own marked section of `scripts/settings.env`. It runs a project's own `scripts/<recipe>.before` first, `scripts/<recipe>.local` last when the recipe passed, and `scripts/<recipe>.always` when the recipe ends, passed or failed, for every recipe it fills in that ends on its own (not the watchers, logs or interactive sessions). A remote step of a local recipe that the profile doesn't cover (`just clear <env>`, `just pull <env> db`) runs the project's `scripts/<recipe>.remote` with every argument, when it has one. A project adds its own steps and checks this way instead of editing the profile's scripts, so a newer profile version copies over its scripts cleanly.
- **Extra rules may only narrow the spec,** for example "run every tool inside the local environment, never on the host".
- **Local recipes only.** Remote groups (`deploy`, `infra`, `edge`, `servers`, `publish`, `upload`) and data from an environment stay the project's own scripts.
- **Framework sections.** A profile may cover several frameworks on one stack. It picks the section from the project's own settings, and stops with a clear message for a framework it doesn't cover.
- **Adopting one:** copy `templates/`, then the profile's `scripts/` over `scripts/`. From then on the project owns the scripts, as with the template. Keeping its own steps in settings and hooks lets it take a newer profile version by copying again.
- **Tool names** may appear in a profile's folder name and scripts, never in a recipe name.
- **One version for the repository.** A profile follows the spec version it is released with; a new profile is a minor version.

## Rejected names

| Rejected | Use instead | Why |
| --- | --- | --- |
| Tool names: `docker-up`, `npm-dev`, `compose`, `terraform` | `start`, `infra` | Names say what, not how |
| `bootstrap`, `install` | `setup` | One first-run word; "install" suggests overwriting |
| `server`, `up`, `down` | `start`, `stop` | One name per command |
| `deploy-prod`, `deploy-staging` | `deploy <env>` | The target is an argument |
| `production`, `staging` | `prod`, `stage` | One name per environment |
| `cibuild` | `check` | CI calls the scripts, not just |
| `diag`, `health` | `status`, `diagnose` | Full words: `status` checks health now, `diagnose` explains an incident |
| `exec`, `remote` | `deploy run` | Commands on a deployed app belong to `deploy` |
| `build front --watch` | `dev front` | One name per command; watchers live under `dev` |

## Decisions

- **`format` and `lint`:** `format` fixes the code, `lint` only reports.
- **`console`** for the interactive session inside the local app.
- **No `local` environment name:** local is implied by the everyday recipes.
- **Minimum just version: 1.60.0;** each justfile states it in a comment at the top.
- **`just deploy <env>`** for the everyday deploy, with other steps after the environment.
- **`just ssh`** is the one alias, for `just shell`.
- **`servers` puts the action first** (`just servers reboot web-3`), because host names aren't a fixed list.
- **Provider-specific actions are flags:** `just servers reboot web-3 --ec2`.
- **`diagnose`, not `diag`:** full words, as with `format`.
