# Changelog

## 0.15.2 (draft)

- DDEV profile: `security code` function rules (`shell-exec`, `unserialize`, `extract`, `weak-hash`) match bare calls only. A method named `system` (`public static function system(...)`), a method or static call (`->system(`, `::system(`), a variable function and a namespaced function of the same name are no longer findings; `\system(` still is.

## 0.15.1 (draft)

- DDEV profile: `setup` gives the demo admin password to the WordPress and Craft CMS installers on standard input, never on a command line, where any local user could read it with `ps`.
- DDEV profile: `setup`, `update` and `deps upgrade` run Composer with `ddev exec`. `ddev composer` printed Composer's output twice, the second copy without a final newline, so the next line ran into it (Craft's "Generated the app ID and security key" line).

## 0.15.0 (draft)

### Changed

- `EDGE_TARGETS`, when set, is now the full list of edge targets, environments included; a project that listed only zones adds its environments. `just edge <name>` refuses a name it doesn't list before any tool mapping lookup: `No edge on stage: EDGE_TARGETS lists prod, test-worker.` An empty `EDGE_TARGETS` keeps every environment as before. An entry that maps an environment to another one (`prod:stage`) refuses.

## 0.14.0 (draft)

Fixes from the second adopting project's retest of 0.13.0, approved by the owner's reviewer.

- Settings, safety: a group that maps any environment of its own (`TOOL_ENV_EDGE_PROD`) never falls back to `TOOL_ENV_<ENV>`, which holds another tool's names. A missing key for that group refuses and names it. Groups with no keys of their own still fall back.
- Edge targets may name their environment in `EDGE_TARGETS`: `test-worker:prod` follows `prod`'s confirmation and privacy rules. New `edge_target_env <target>` in `lib/settings.sh`; `redact_for` accepts such a target. A bare name still asks like `prod`.
- `lib/gitlab.sh`, safety: `gitlab_require_jobs <pipeline> <name…>` refuses unless each named job exists and passed, and `gitlab_refuse_jobs` refuses when a named job ran. `gitlab_wait_earlier` alone can't tell that a check was left out. The example deploy requires the jobs in its `REQUIRED_JOBS` setting.
- `lib/gitlab.sh`: `gitlab_pipeline <sha> [ref]` picks a pipeline on that branch or tag only; the example passes the default branch, so a tag's or merge request's pipeline on the same commit is never picked. `gitlab_jobs` is documented. New read-only `gitlab_deployments <environment> [n]` for `deploy <env> releases`.
- README: delete the scripts of removed recipes after each copy. DDEV profile: `just doctor` notes scripts no recipe calls.

## 0.13.0 (draft)

Gaps found by a second project adopting the spec (a Laravel app deployed through CI, with an edge worker), approved by the owner's reviewer.

- `just console <command…>` runs one command of the framework's command line and returns, so a project's own commands share one name without a group each. `db` and `cache` on their own keep their meaning. Without a terminal it runs without prompts, and the command's exit status is the recipe's.
- Settings: `TOOL_ENV_<GROUP>_<ENV>` (`TOOL_ENV_EDGE_PROD`) maps a tool's environment for one group and wins over `TOOL_ENV_<ENV>` there. `-` maps to the tool's own default environment on purpose; an empty value still refuses. `tool_env <env> [group]` in `lib/settings.sh` reads both.
- A private `prod` redacts emails, IP addresses and account ids in every read-only output (`status`, `releases`, `logs`), not only `diagnose`. New template helper `lib/redact.sh` (`redact`, `redact_for <env>`) for project scripts.
- `check` may be stricter than an older CI on purpose: the fix is to add the check to CI. Dependency advisories still fail `check`.
- New template helper `lib/gitlab.sh`: finds the pipeline for a commit, checks the jobs that ran passed, starts a manual job and follows its log, with the token from `GITLAB_TOKEN`, passed to curl through a file descriptor so `ps` never shows it. New example `examples/ci-deploy/`: a deploy that refuses unless HEAD is the tip of origin's default branch and the tree is clean, and asks on `prod`.
- README: `export-ignore` covers `git archive` only; leave the justfile and `scripts/` out wherever the package is built.
- DDEV profile: `just console <command…>` through `ddev artisan`, `ddev wp` or `ddev craft`.
- DDEV profile: new hook `scripts/<recipe>.remote` for remote steps it doesn't cover: `just clear <env>` and `just pull <env>` / `just pull front`.
- DDEV profile: raw SQL with a bindings argument is a low `sql-raw` finding, with advice; without bindings it stays high.

## 0.12.1 (draft)

Polish from the adopting project's retest, approved by the owner's reviewer.

- `check`: the spec says a setup step before the checks (the `check.before` hook) is a gate: when it fails, no check runs.
- DDEV profile: stopping `just logs` with Ctrl-C, SIGINT or SIGTERM exits 0 without DDEV's "Failed to execute command" line, which showed the internal command. Other failures keep their error.
- DDEV profile fix: in a terminal, Ctrl-C didn't stop `just logs` in 0.12.0. DDEV took over the terminal and sent the key into the container, where the follower runs in a session of its own. `logs` now gives DDEV no input, as `dev` does.
- DDEV profile: `just security`'s closing line names what failed: `2 to fix: composer audit, secrets`.

## 0.12.0 (draft)

Fixes and gaps found by the first project adopting the DDEV profile, approved by the owner's reviewer.

- `just check` runs every step even after one fails, then prints which passed and failed, and fails when any did. A project's own checks are a step like the others.
- New step in the `db` group: `just db export [file]` writes a compressed copy of the local database into `dumps/` (a dated name by default) and prints the path. It only reads, so it never asks. `db import` takes a fetched or an exported copy.
- `db seed` runs the project's seeders as they are; the spec doesn't promise they can run twice. `reset` is the way back to fresh demo data.
- Template: a "Project recipes" section at the end of the justfile, with the naming rule.
- DDEV profile: `security deps` runs the audits with `ddev exec`, not `ddev composer` (DDEV wrapped a failing audit's whole output in its own error). It prints one summary line per tool, then one line per advisory; `--details` prints each tool's own report.
- DDEV profile: `security secrets` is covered for every project type: committed settings files, private keys under `.ddev/` (both moved from `config`), private key headers and well-known token shapes in tracked files. New setting `SECRETS_COMMAND` adds a real scanner (`gitleaks`), history included; `doctor` notes `gitleaks` when it is installed and the setting is empty. A bare `just security` no longer prints "Not covered: secrets".
- DDEV profile: `just logs` stops what it started in the container (`artisan pail`, `tail -F`) on Ctrl-C, SIGINT or SIGTERM, with or without a terminal. `just dev` and `logs` share the cleanup, which now ignores a second signal while it runs.
- DDEV profile: `just pull` with no remote, or on a branch with no upstream, prints one line and exits 0. `doctor` notes a repository with no remote.
- DDEV profile: `deps outdated` prints Composer's legend once, in order with the rows, and the front end's `outdated` no longer shows an error when something is outdated.
- DDEV profile: `just dev` leaves `front` out of its default parts when `.ddev/` exposes no port for it, and says how to expose one; `just dev front` starts it with a warning.
- DDEV profile: `db import` stops the daemons first (Horizon after `horizon:terminate`) and starts them again however it ends: PostgreSQL refused to replace a database a worker held. A failed import prints the database's own error instead of DDEV's usage page.
- DDEV profile: `setup`, `update`, `deps upgrade`, `db export` and `security --baseline` sync Mutagen at the end, so lock files reach the host at once.
- DDEV profile: `security --baseline <file>` writes the baseline to the file given, and says to set `SECURITY_BASELINE` to it.

## 0.11.1 (draft)

- README: the cheatsheet covers `--only`, project recipe shapes (`access`, a project's own steps) and the settings files.
- AGENTS.md: the owner's decisions from 0.9.0 to 0.11.0 are listed under "Decisions already made", so they aren't reopened.

## 0.11.0 (draft)

New names and several apps. The owner decided the items marked **(owner's decision)**; the rest follow the review of the projects that adopt the spec, approved by the owner's reviewer.

- **(owner's decision)** New shared local group `queue`: `status`, `failed`, `retry <id>|all`, `clear [<queue>]`, `clear --failed`, `reload` and `watch`. Remote queues go through `deploy <env> run`. `failed` shows id, class, queue and time only; `retry all` and `clear` ask, even locally; `reload` lets running jobs finish and leaves the scheduler alone; `watch` runs only when no background worker does.
- **(owner's decision)** Projects may add their own steps inside shared groups, named after the job and never reusing a shared step name (`just deploy <env> finish`, `just deps lock`, `just setup packages`).
- **(owner's decision)** Several apps in one repository: `APPS` (each with its own test, lint and format commands, where they run and the host Node version) and `PACKAGES` (library folders, for `test`, `lint` and `security`; a missing one is skipped). Bare recipes cover everything; `--only <name>` narrows. A nested repository cloned on its own gets its own justfile; a parent never calls its remote groups.
- `just console [part]`: `db` and `cache` open the local database's and cache's clients.
- `just format [path…]` and `just lint [path…]`, with paths relative to the repository root. Hooks get the paths; `lint`'s whole-project hook checks still run.
- `just release check` builds and tests the package from the working tree, with no tag, and keeps nothing. Adoption note: `release` needs a tag.
- `pull front` includes putting the assets in place; overwriting tracked files refuses uncommitted changes and lists the files replaced.
- Project recipes: switches are project groups, changed one way when the value is committed, showing the current value first; access and locks name the account (`just access <account> grant|revoke|lock`); a recipe that uses an outside quota says so.
- Edge targets may be zones listed in settings; they ask like `prod`. `servers` output can mask inventory names, addresses and site names, on by default when `prod` is private.
- `start` and `stop` cover every local service, a separate test stack included; `stop` says what it leaves running; `restart` says whether it rebuilds; `test` checks what it needs is running.
- A framework's own scripts stay; a recipe may call one, never alongside its own steps for the same job.
- DDEV profile: fills in `queue` (Laravel), `console db` and `console cache`, paths and `--only` for `format`, `lint` and `test`, `APPS` and `PACKAGES` (packages are scanned by `security code`, which now skips `vendor/` and `node_modules/`), and `release check`. `test` fails when DDEV isn't running, and for Laravel when the test database `phpunit.xml` names is missing. `stop` says what it leaves running. `doctor` checks each app's folder and host Node version.
- DDEV profile, from the review: the queue list comes from Horizon's config for the app's environment when Horizon runs the queues, else `DEV_QUEUES`, which takes `connection:queue` pairs and must list every queue; each step prints the list and its source, and `clear` names the exact queues. `clear --failed` replaces `clear failed`. `just dev queue` runs one listener per connection.
- DDEV profile, from the review: `release check` runs no hooks, needs `RELEASE_COMMAND` to write `$RELEASE_PACKAGE`, and fails when the build writes elsewhere in `RELEASE_DIR`. Before a `RELEASE_COMMAND` build, in `release` and `release check`, files git ignores in the sources (`RELEASE_SOURCES`, else the tracked top-level folders but `.ddev/`) stop it.
- DDEV profile, from the review: app commands run from the repository root (DDEV's root in DDEV); empty commands mean none; `APP_<NAME>_TOOLS` with version floors, checked by `doctor`; `RUNS` covers local recipes only; names that map to the same settings key are refused. A package's own `composer test` and `lint` scripts run only when it has its own `vendor/`.
- DDEV profile fix: `ddev describe` and `ddev list` no longer read the recipe's input, which swallowed input meant for a later command (`echo "SELECT 1" | just console db`).

## 0.10.0 (draft)

Environments, deploys and settings. The owner decided the items marked **(owner's decision)**; the rest follow the review of the projects that adopt the spec, approved by the owner's reviewer.

- **(owner's decision)** One settings file: `scripts/settings.env`, committed, with a profile's settings in their own marked section. `scripts/settings.local.env` (git-ignored) overrides it on one machine; a committed `scripts/settings.local.env.example` lists the keys a fresh clone must fill in. Secrets never go in either.
- **(owner's decision)** Host names and addresses never go in the repository: settings name an SSH alias that `~/.ssh/config` maps, and CI supplies the same alias. `just doctor` flags a settings value that looks like an IP address or host name.
- **(owner's decision)** DDEV profile: **`scripts/profile.env` is renamed `scripts/settings.env`**, with the profile's settings under `# ==== DDEV profile`. No project had adopted it yet, so this rename ships in a minor version. `just doctor` fails while a `scripts/profile.env` is left.
- A deploy tool's own configuration files (one per environment under `deploy/`, for example) are out of scope, under the same no-secrets, no-hosts rule.
- A tool's own environment names are mapped in settings (`TOOL_ENV_PROD=production`), and CI environment names too (`CI_ENV_PROD=production`). A missing mapping refuses; a script never falls back to the tool's default. A tool environment with no counterpart maps to `stage` only if it touches no production system. `infra` targets other than environments are listed in settings, ask like `prod`, and must have a module folder.
- **(owner's decision)** A laptop deploy to `stage` may ship uncommitted changes, with a marker in the release name. `prod`, `preprod` and every CI deploy refuse them.
- `just deploy <env>` may start the project's protected CI deploy. It shows the commit and the pipeline before the `prod` question, and refuses when the commit isn't pushed, the tree differs from it, or it isn't the tip of the deploy branch. The CI token is a secret; `doctor` says when it's missing. A step a project doesn't offer says so and exits 1.
- New step: `just deploy <env> diagnose` gathers evidence after an incident into a git-ignored `reports/` folder, changing nothing remote. It records metadata, never values, and says what it couldn't gather. Reports aren't scrubbed and stay out of git and synced folders. **(owner's decision)** When a project declares `prod` private, it redacts identities and counts what it redacted.
- Template: `scripts/settings.env`, `scripts/settings.local.env.example`, `.gitignore`, and `scripts/lib/settings.sh` (reads the settings; `tool_env`, `check_infra_target`, `settings_host_values`). `confirm.sh` reads the `CI_ENV_<TARGET>` mapping.

## 0.9.0 (draft)

Safety rules. The owner decided the items marked **(owner's decision)**; the rest follow the review of the projects that adopt the spec, approved by the owner's reviewer.

- **(owner's decision)** `CONFIRM=<target>` is the only confirmation variable. A tool with its own variable gets it set from `CONFIRM` inside the project's script. `CONFIRM` is set for one command, never exported, and the script prints `Confirmed with CONFIRM=<target>`.
- CI passes without asking only when `CI=true`, there is no terminal, the CI system's own variable is set, the CI job's environment is named after the target, and the checked-out commit is the CI commit. When only some hold, the script says which failed and asks. Debug tracing stops a remote change in CI. CI variables only skip the question, never a script's own checks, and people and agents never set them on their machine.
- The CI system guards production with a protected environment or required approval and a protected branch; a manual job alone doesn't count. Production credentials are scoped to the protected environment. `doctor` and `deploy <env> status` say they can't check these settings.
- **(owner's decision)** Saved plans are for `infra` only: `deploy <env> plan` only shows, and there is no `deploy apply`.
- `infra <target> apply` takes no options and refuses a plan from another commit, older than a day, or with changed variable files, module folder, dependency locks or committed provider lock. A new plan deletes the old one; `apply` deletes the plan when it ends.
- **(owner's decision)** A `prod` copy is scrubbed by a committed scrub list that denies by default: a copy fails on any table the list doesn't mention. JSON and payload columns are replaced whole, never scrubbed by key.
- A project may declare `prod` never a data source, with no override; `--raw` is refused then. The spec lists the kinds of data every scrub list covers. Scrub and hashing keys are never committed or printed; scrubbed copies stay out of git and synced folders.
- A rollback asks on every environment; listing releases never asks (unchanged, now stated).
- **(owner's decision)** Committed secrets keep failing `just check`; only the pattern findings report only. DDEV profile: committed secrets found by `code` and `config` (`key-committed`, `app-key-example`, `wp-config-secret`) now fail `just check`, as `secrets` findings already did.
- `templates/scripts/lib/confirm.sh` follows these rules, for GitLab CI and GitHub Actions. On GitHub Actions the job sets `CI_ENVIRONMENT_NAME` to its environment's name.

## 0.8.0 (draft)

- DDEV profile: a Craft CMS section (`type: craftcms`). It covers `doctor`, `setup` (keys, install or `craft up`), `update`, `reset` (Craft's own database host checked), `test` (Pest, PHPUnit or Codeception), `format` and `lint` (ECS, PHPStan), `console` (`craft shell`), `clear`, `db migrate` and `seed`, `logs`, and `security code` and `config`.
- DDEV profile: Craft `reset` requires DDEV's database (`db` or `db:<port>`, from the connection Craft resolves) and an environment of `dev`, `development`, `local` or unset.
- DDEV profile: committed private keys under `.ddev/` are a high finding for every project type (`key-committed`), never baselined. `setup` never prints the security key or admin password; it names the settings.
- DDEV profile: new settings `CRAFT_ADMIN_USER`, `CRAFT_ADMIN_PASSWORD`, `CRAFT_ADMIN_EMAIL` and `CRAFT_SITE_NAME`.
- DDEV profile: DDEV's own `.ddev/.env*` files count as committed settings only when they hold a key, secret, token or password with a value; DDEV's local `db` is accepted for database variables only.

## 0.7.1 (draft)

- DDEV profile: `SECURITY_BASELINE` and `just security --baseline` accept an older codebase's existing findings at once. Each entry is the file, the rule id, a SHA-256 of the line's text (never the text) and a count. `--baseline` refuses an existing file; `--baseline --update` rewrites it and lists the changes. Stale entries are reported. Committed secrets are never accepted, and `--baseline` exits 1 on them.
- DDEV profile: each security finding names a stable rule id, in brackets.
- DDEV profile: WordPress `reset` now requires DDEV's database (`db`), and refuses a `production` or `staging` environment type even there. 0.7.0 also let a `local` or `development` site with another database host through.

## 0.7.0 (draft)

- DDEV profile: a WordPress section (`type: wordpress`) for a plugin repository (the local site in the docroot, the plugin linked into it) and for a site repository. It covers `doctor`, `setup`, `update`, `reset`, `test` (PHPUnit with the WordPress test library and its own database), `format` and `lint` (`phpcbf` and `phpcs`), `console` (`wp shell`), `clear`, `logs`, `security code` and `config`, and `release` for a plugin.
- DDEV profile: `just release` builds the package from a tag and a clean tree, with `RELEASE_COMMAND` or, for a plugin, from its tracked files and `.distignore`; then tests the zip and records its SHA-256. Ignored files never go in. `release` has hooks.
- DDEV profile: WordPress `reset` refuses a site that isn't local (DDEV's database, or environment type `local` or `development`).
- DDEV profile: new settings `WP_PLUGIN_SLUG`, `WP_PLUGINS`, `WP_TITLE`, `WP_ADMIN_USER`, `WP_ADMIN_PASSWORD`, `WP_ADMIN_EMAIL`, `WP_TESTS_DB`, `RELEASE_COMMAND` and `RELEASE_DIR`.

## 0.6.0

- **Spec change (owner's decision):** `just check` no longer fails on the security pattern scans. In `check`, `code` and `config` findings are reported only; `deps` and `secrets` findings still fail it. `just security` on its own still fails on high and medium findings.
- Profiles run `scripts/<recipe>.before` first, `scripts/<recipe>.local` last when the recipe passed, and `scripts/<recipe>.always` when it ends either way, for every recipe they fill in that ends on its own.
- `just build` is never the deploy package (that's `just deploy build`).
- Template: `just setup` passes its options to the script.
- DDEV profile: hooks for `setup`, `update`, `reset`, `start`, `stop`, `test`, `format`, `lint`, `check`, `build`, `clear`, `optimize`, `db`, `deps` and `security`; `.before` runs in `setup` and `update` before anything is installed.
- DDEV profile: new settings `DDEV_ROOT` (a DDEV project in a subfolder), `TEST_COMMAND`, `SEED_COMMAND`, `SECURITY_PATHS`, `SECURITY_OK_MARKERS`, `HTTPS_AT_EDGE` and `HOST_NODE_VERSION`.
- DDEV profile: `just setup --no-seed`; `just reset` seeds with `SEED_COMMAND` and names the database type and what goes.
- DDEV profile, Laravel: `setup` and `update` publish Filament's assets, and Horizon's when the project publishes them.
- DDEV profile: with Mutagen, `test` syncs first and `build` syncs before and after.
- DDEV profile: `just doctor` reports the Mutagen sync status, services `.env` names that the project lacks, private repositories the loaded SSH keys can't reach, and the host's Node version.
- DDEV profile: hooks get `REPO_ROOT`; `HOST_TOOLS` and `PUBLISH_ASSETS` settings; `setup` copies the settings template and loads SSH keys before `setup.before`, and `update` loads them before `update.before`.
- DDEV profile: a failed Mutagen sync fails `test`, `check`, `build` and `format`; `format` syncs before and after; `test`, `check` and `build` sync again after their hooks.
- DDEV profile: `reset` stops the DDEV daemons first and starts them again at the end, even after a failure.
- DDEV profile: `setup` seeds only when the migrations table doesn't exist, and stops when the database can't be reached.
- DDEV profile: `doctor`'s repository check never prompts or writes `known_hosts`; `.env` comments are ignored when looking for service hosts.
- DDEV profile: `SECURITY_OK_MARKERS` are separated by commas and matched as plain text, and count only with a reason after them; `security.local` runs before the verdict line.
- Fixed: `just update` could stop with exit 3 after restarting the daemons, and left Horizon stopped when it wasn't running before.
- Fixed: a project DDEV hadn't registered made every recipe exit silently (the registered-folder lookup).
- Fixed: `just security code` stopped at the first pattern with no match, so most of the scan didn't run on real projects (since 0.4.0).
- Fixed: `just doctor` didn't find a DDEV project in a subfolder.

## 0.5.1 (draft)

- DDEV profile: `just dev` no longer starts the `store` part by default; a platform's dev session can change remote settings.
- DDEV profile: `just dev schedule` is refused when the scheduler already runs as a DDEV daemon, as `dev queue` is for a queue worker.
- DDEV profile: the `queue` part runs Horizon when it is installed, the queue runs on Redis and Horizon has a block for the app's environment, so every queue is worked; `horizon:listen` when Chokidar is installed, so code changes reload it.
- DDEV profile: `just update` runs its hook, then restarts the DDEV daemons so workers load the new code: `horizon:terminate` for Horizon, which lets running jobs finish; a restart by name for the rest. A failed restart is a warning. With Mutagen, files are synced first and before the restart.
- DDEV profile: `just deps upgrade` refuses while `composer.local.json` is present.
- DDEV profile: the scripts move to the folder DDEV registered when the path is spelled with other capitals.
- DDEV profile: `just doctor` checks every DDEV daemon, Horizon only when a daemon runs it, and skips the PHP requirements in `IGNORE_PLATFORM_REQS`; it says so when the PHP check can't run.
- Fixed: `just check` skipped the build for pnpm and Yarn projects.

## 0.5.0 (draft)

- Profiles may read a settings file and run a project's `scripts/<recipe>.local` hooks.
- DDEV profile: `scripts/profile.env` with `ENV_TEMPLATE`, `DEV_PARTS`, `FRONT_SCRIPTS`, `DEV_QUEUES`, `STORE_DEV` and `STORE_CHECK`.
- DDEV profile: `setup`, `update` and `reset` run `scripts/<recipe>.local` as their last step.
- DDEV profile: a `store` part for an app-store platform's dev session, run on the host; several front-end scripts side by side; `dev queue` refused when a queue daemon already runs; `dev logs` adds the web container's log.
- DDEV profile: the front end's package manager comes from `packageManager` or the lock file (npm, pnpm, Yarn).
- DDEV profile: `ddev auth ssh` before Composer when it needs SSH keys; `update` and `reset` clear Laravel's caches; `reset` empties Redis; the storage link is replaced when stale.
- DDEV profile: `doctor` reports stopped services, missing SSH keys, several lock files, the settings template, Horizon, `composer.local.json` repositories and an unexposed dev-server port.
- Fixed: `just dev` left its watchers running inside the container after stopping.
- Fixed: `doctor` didn't check the dev-server port, which `PROFILE.md` promised.

## 0.4.0 (draft)

- DDEV profile, Laravel: `just doctor` checks the app key, writable folders, PHP against `composer.json` and the database.
- DDEV profile, Laravel: `just logs` and `just dev logs` follow the app's log.
- DDEV profile, Laravel: `just security code` and `just security config`. High and medium findings fail the run; `security-ok:` marks a line accepted on purpose.
- DDEV profile: how to add a framework section.

## 0.3.0 (draft)

- New: profiles, which fill in the scripts for one local stack without changing any name.
- First profile: `profiles/ddev/`, a generic DDEV base with a Laravel section.

## 0.2.1 (draft)

- Rule 1 reworded: names are short, lowercase words naming the job, not only verbs.
- Rule 3 reworded: target first applies when a command has a target.
- README shows the current version in its adoption example.
- `just deploy <env> backup` asks first on `prod`.

## 0.2.0 (draft)

- New `servers` group: `find`, `ping`, `run`, `patch`, `reboot` (with provider flags such as `--ec2`), `report`, `logs` and `diagnose`. Action first, because host names aren't a fixed list.
- `diag` is rejected in favour of `diagnose`; `status` stays the quick health check.
- A cheatsheet of every command in the README.

## 0.1.0 (draft)

- First draft of the spec: naming rules, everyday recipes, development watchers, caches, security checks, and the deploy, infra, edge, release, publish, upload, pull and fetch commands.
- Template justfile with every shared recipe, script stubs, and a typed-confirmation helper.
- Examples for containers, npm-only and plugin projects.
