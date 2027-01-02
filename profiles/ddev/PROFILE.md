# DDEV profile

Follows project-commands v0.15.2.

Scripts for projects that run locally in [DDEV](https://ddev.readthedocs.io). The recipe names and their meanings are the ones in [SPEC.md](../../SPEC.md); only what runs underneath is filled in.

## What the machine needs

- just 1.60.0 or later
- DDEV, with a container runtime it supports, running
- A DDEV project: `.ddev/config.yaml` at the repository root
- For `just dev front`: the dev server's port exposed in `.ddev/config.yaml` (`web_extra_exposed_ports`), or the browser can't reach it. Without one, `just dev` leaves `front` out of its default parts and says how to expose it; `just dev front` starts it with a warning
- For the `store` part: the platform's command line installed on the host and signed in

`just doctor` checks these. It also reports DDEV services and daemons that aren't running, the Mutagen sync status, services `.env` names that the project doesn't have, SSH keys Composer needs and whether each private repository answers to them (without prompting or writing `known_hosts`), the host's Node version (`HOST_NODE_VERSION`) and tools (`HOST_TOOLS`), several front-end lock files, and repositories added by `composer.local.json`. It notes a repository with no git remote, scripts in `scripts/` that no recipe in the justfile calls (copying the profile again brings back the scripts of removed recipes: delete them), and `gitleaks` on the machine while `SECRETS_COMMAND` is empty.

## Adopting it

1. Copy `templates/justfile` and `templates/scripts/` into the project root, and merge `templates/.gitignore` into the project's `.gitignore`.
2. Copy `profiles/ddev/scripts/` over `scripts/`. It adds `scripts/lib/ddev.sh`, replaces `scripts/settings.env` with one that adds the DDEV section, and replaces the stubs it fills in.
3. Set what differs in `scripts/settings.env`.
4. Run `just doctor`, then `just setup`.

The scripts read the project type from `type:` in `.ddev/config.yaml`. A recipe with no section for that type stops and names the script to add one to.

## Settings

`scripts/settings.env` holds the project's settings, one `KEY=value` per line; the profile's are in the section under `# ==== DDEV profile`. Commit it: it holds no secrets, hosts or addresses. `scripts/settings.local.env` (git-ignored) overrides it on one machine. A variable set in the environment wins over both, for one run: `FRONT_SCRIPTS=dev just dev front`.

- **Copying a newer profile version** replaces `scripts/settings.env`. Keep the project's copy, and add the keys the new version's DDEV section brings.
- **`just doctor` checks the settings** without printing their values: a value that looks like an IP address or host name fails, and so does a key `scripts/settings.local.env.example` lists that `scripts/settings.local.env` doesn't set. A leftover `scripts/profile.env` (the name before 0.10.0) fails too.

| Setting | Default | Meaning |
| --- | --- | --- |
| `ENV_TEMPLATE` | `.env.example` | The file `just setup` copies to `.env` when there is none |
| `DEV_PARTS` | Every local part that applies | What `just dev` runs with no parts named |
| `FRONT_SCRIPTS` | `dev` | The `package.json` scripts the `front` part runs side by side |
| `DEV_QUEUES` | `default` | The project's queues when Horizon doesn't run them, in order, as `connection:queue` pairs (`redis-long:exports`) or names on the default connection. It must list every queue: `just dev queue`, `just queue status`, `clear` and `watch` cover only these. `just dev queue` runs one listener per connection |
| `STORE_DEV` | Empty | The command for the `store` part |
| `STORE_CHECK` | Empty | A command that succeeds when the `store` part's command line is signed in; `just doctor` runs it |
| `IGNORE_PLATFORM_REQS` | Empty | PHP requirements the project skips on purpose (`ext-imagick ext-intl`); `just doctor` leaves them out of its check |
| `DDEV_ROOT` | Empty | The folder, relative to the repository root, that holds the DDEV project when it isn't the root |
| `TEST_COMMAND` | Empty | Replaces the default test command, to match CI (another database engine, the project's own test script); it gets `just test`'s arguments |
| `SEED_COMMAND` | Empty | Replaces the default seeding (`artisan db:seed`) in `just setup` and `just reset` |
| `HOST_TOOLS` | Empty | Commands the project's hooks run on the host (`python3 jq`); `just doctor` checks them |
| `PUBLISH_ASSETS` | Empty | `no`: `setup` and `update` don't publish package assets |
| `WP_PLUGIN_SLUG` | Project folder's name | WordPress: the plugin's folder in the local site and in the release package |
| `WP_PLUGINS` | Empty | WordPress: other plugins to activate in the local site, separated by spaces; installed from the plugin directory when missing |
| `WP_TITLE`, `WP_ADMIN_USER`, `WP_ADMIN_PASSWORD`, `WP_ADMIN_EMAIL` | `Local site`, `admin`, `admin`, `admin@example.com` | WordPress: the local site's install. For the local site only, never a real password: anyone who reaches the site (through `ddev share`) can sign in with it |
| `WP_TESTS_DB` | `wordpress_test` | WordPress: the tests' own database |
| `CRAFT_ADMIN_USER`, `CRAFT_ADMIN_PASSWORD`, `CRAFT_ADMIN_EMAIL`, `CRAFT_SITE_NAME` | `admin`, `password`, `admin@example.com`, `Local site` | Craft CMS: the local install. For the local site only, never a real password. Craft needs six characters at least |
| `RELEASE_COMMAND` | Empty | Builds the release package (see Releases); it gets `RELEASE_PACKAGE` and the rest |
| `RELEASE_DIR` | `releases` | Where release packages go |
| `SECURITY_PATHS` | Empty | Extra folders for `just security code`; patterns work (`packages/*/src`) |
| `SECURITY_BASELINE` | Empty | A file of accepted existing findings (see Security findings); `just security --baseline` writes it and `--baseline --update` rewrites it. `--baseline <file>` writes another file |
| `SECRETS_COMMAND` | Empty | A secrets scanner for `just security secrets`, run on the host from the DDEV folder after the built-in scan; it fails the run by exiting non-zero. For the history too: `gitleaks git --redact --no-banner` |
| `SECURITY_OK_MARKERS` | Empty | Extra markers that accept a line on purpose, besides `security-ok:`, separated by commas; matched as plain text |
| `HTTPS_AT_EDGE` | Empty | `yes` when a CDN or proxy enforces HTTPS, so `just security config` doesn't ask the app to |
| `HOST_NODE_VERSION` | Empty | The lowest Node major version host tools need; `just doctor` checks it |

`TEST_COMMAND` and `SEED_COMMAND` run on the host, from the DDEV project's folder: start them with `ddev artisan` or `ddev exec`, not a bare `php artisan`.

## Several apps and packages

`APPS` and `PACKAGES` in `scripts/settings.env` (see the template's comments) add apps and library folders to `test`, `lint` and `format` (apps) and `test`, `lint` and `security code` (packages). The DDEV project itself is `main` for `--only`. An app's commands run in DDEV from the DDEV project's root (its folder must then be inside it), or on the host from the repository root with `APP_<NAME>_RUNS=host`, where `APP_<NAME>_NODE` sets the Node major version it needs. `RUNS` covers the local recipes only. An empty `APP_<NAME>_TEST`, `LINT` or `FORMAT` means none. `APP_<NAME>_TOOLS` lists commands the app needs, with optional version floors (`python3>=3.8 jq`), checked on the host or in DDEV. `just doctor` checks the folders, tools and Node versions, and refuses app names that map to the same settings key. A package folder that is missing is skipped without a message. A package's own `composer test` or `lint` script runs only when it has its own `vendor/`; a path package tested from the app's suite is otherwise skipped, unless it has a `phpunit.xml` for the project's runner.

## Hooks

A hook is the project's own script in `scripts/`, so it keeps its steps without editing the profile's scripts, and a newer profile version copies over cleanly.

- **`scripts/<recipe>.before`** runs first, **`scripts/<recipe>.local`** runs last when the recipe passed (it is the "after" hook; the name stays from earlier versions), and **`scripts/<recipe>.always`** runs when the recipe ends, passed or failed, even on Ctrl-C. `.always` gets the recipe's exit status as `$1` and `RECIPE_STATUS`, and the recipe keeps that status. Use it to undo what `.before` did (files moved aside for the tests, for example).
- **Environment:** hooks get the recipe's arguments, run from the DDEV project's folder, and see the settings, `SCRIPTS_DIR` and `REPO_ROOT` (where the justfile is). They may run host tools; list them in `HOST_TOOLS` so `just doctor` checks them. A hook must be executable. A hook can use the profile's helpers: `source "$SCRIPTS_DIR/lib/ddev.sh"`, then for example `ensure_ssh`.
- **`scripts/<recipe>.remote`** takes the remote steps of a local recipe that the profile doesn't cover: `just clear <env> [part]` runs `clear.remote`, and `just pull <env> db|files` and `just pull front` run `pull.remote`. It gets every argument, the environment first, runs from the repository root, and its exit status is the recipe's. Without one, the recipe says it isn't covered. `production` and `staging` are refused before it runs. Its read-only output from a private `prod` goes through `redact_for "$1"` (`source "$SCRIPTS_DIR/lib/redact.sh"`), which redacts emails, IP addresses and account ids when `PROD_PRIVATE=yes`.
- **`check` runs `check.local` as one of its steps,** even when an earlier step failed, so the project's own checks always run and appear in the summary.
- **Which recipes:** `setup`, `update`, `reset`, `start`, `stop`, `test`, `format`, `lint`, `check`, `build`, `clear`, `optimize`, `db`, `deps`, `security`, `release` and `queue` (every step but `watch`). The watchers (`dev`, `queue watch`), `logs`, `console` and `shell` have none.
- **Where `.before` runs:** in `setup`, after the settings template is copied to `.env` and the SSH keys are loaded, before anything is installed; in `update`, after the SSH keys, before anything is installed; in `reset`, after the confirmation, before the daemons stop and the snapshot.
- **`check` runs each check's own hooks** (`lint`, `security`, `test`, `build`), so don't repeat their setup in `check.before`. Static checks of the project's own (an audit command) fit best in `lint.local`, so both `just lint` and `just check` run them.
- **With Mutagen,** `setup`, `update`, `test`, `check`, `build`, `format`, `deps upgrade`, `db export` and `security --baseline` sync files again at the end, after their `.local` and `.always` hooks, so the host has the lock files and other files written in the container at once.
- **Common uses:** the project's own checks in `lint.local` or `check.local`; downloading built front-end assets (`just pull front`) in `setup.local` and `update.local`; fetching a settings template that isn't in git, or setting values with `ddev dotenv set`, in `setup.before`; preparing local packages in `setup.before` and `update.before`.
- **To replace a step** rather than add one, use the settings: `TEST_COMMAND` for the tests, `SEED_COMMAND` for the demo data.

## A DDEV project in a subfolder

When the DDEV project lives in a subfolder (with other tools at the repository root), keep the justfile and `scripts/` at the root and set `DDEV_ROOT` to the subfolder. The scripts change into it before they do anything; hooks run there too.

## Extra rules

- **Every tool runs inside DDEV,** never the PHP, Composer or Node installed on the host. The one exception is the `store` part: an app-store platform's command line runs on the host, because it needs the browser and its own sign-in.
- **`just stop` stops this project only,** never other DDEV projects.
- **`just reset` and `just db import` stop the DDEV daemons first,** Horizon after `horizon:terminate`, and start them again when the recipe ends, passed or failed: PostgreSQL won't replace a database that a worker holds a session on.
- **`just reset` and `just db import` take a DDEV snapshot first,** so `ddev snapshot restore` brings the database back. The snapshot covers the database only: not Redis, and not files in object storage. Both ask by typed name: `reset` and `import`, or `CONFIRM=reset` and `CONFIRM=import` without a terminal.
- **`just reset` refuses to run unless the app is set to local** (`APP_ENV=local` for Laravel).
- **Stopping `just logs` is a normal end:** Ctrl-C, SIGINT or SIGTERM exits 0, without DDEV's "Failed to execute command" line. Other failures keep their error.
- **`just dev` and `just logs` leave nothing running,** on the host or in the container, after Ctrl-C, SIGINT or SIGTERM (with or without a terminal), or after one watcher stops. What they run in the container gets its own process group there, which is stopped as a whole.
- **`just dev` never starts the `store` part by default.** A platform's dev session can change the app's remote settings (its URLs, for example), so it runs only when named: `just dev store`, or in `DEV_PARTS`.
- **A worker never runs twice.** `just dev queue` and `just dev schedule` are refused when the same worker already runs as a DDEV daemon (`web_extra_daemons`).
- **The registered folder wins.** DDEV refuses to start a project from a path spelled with other capitals than the one it registered (`Projects` and `projects`). The scripts move to the registered spelling, and `just doctor` notes it. This corrects capitals only: a symlinked path is left alone. The registered folder comes from DDEV's own project list (`~/.ddev/project_list.yaml`, or the same file in the XDG config folder), an internal file, with `ddev list` as the fallback.

## What each recipe runs

**Any DDEV project**

| Recipe | Runs |
| --- | --- |
| `just start` / `stop` / `restart` | `ddev start`, `ddev stop`. `stop` says what it leaves running: other DDEV projects and DDEV's shared router. `restart` rebuilds: `ddev start` rebuilds the containers, so a changed `.ddev/` build definition takes effect. A separate stack the project needs (a test stack outside DDEV) starts and stops in `start.local` and `stop.local` |
| `just shell` | `ddev ssh` |
| `just logs` | The web container's log: `ddev logs --follow --tail 20`. Stopping it stops what it started in the container |
| `just setup` / `update` | `ddev start` when stopped; `ddev auth ssh` when Composer needs SSH keys and none is loaded; `composer install`; the front end's install when it has a lock file; then the hook |
| `just build [front]` | The front end's `build` script; with Mutagen, files are synced before and after, so the host has the built files. Never the deploy package |
| `just format [path…] [--only <name>]` | With Mutagen, files are synced before and after, so the formatter sees the latest edits and the host its fixes. Paths are relative to the repository root and go to the DDEV project (`main`), or with `--only` to that app; an app gets them relative to its folder. Without paths, each app's `APP_<NAME>_FORMAT` runs too |
| `just lint [path…] [--only <name>]` | Paths as for `format`. Without paths, each app's `APP_<NAME>_LINT` runs, and each package's `composer lint` script, else Pint in test mode on its folder (Laravel) and PHPStan with its own `phpstan.neon`. The hooks run either way, and get the paths |
| `just console db` / `cache` | `ddev mysql` or `ddev psql`; `redis-cli` in the `redis` service |
| `just console <command…>` | One command of the framework's command line: `ddev artisan`, `ddev wp` or `ddev craft`, with the words given. When input or output isn't a terminal, without prompts (`--no-interaction`, `--interactive=0`; WP-CLI asks only where a command's own `--yes` is missing). The exit status is the command's. `db` or `cache` with more words after them go to the framework too: `just console db wipe`, `just console cache flush` |
| `just db export [file]` | `ddev export-db` into `dumps/local-<date>-<time>.sql.gz`, or the file given (uncompressed when it ends in `.sql`). Refuses a file that exists, prints the path, and warns when git doesn't ignore it |
| `just db import <file>` | The daemons stopped, a snapshot, then `ddev import-db`. A failure prints the database's own error, not DDEV's usage page, and how to restore the snapshot |
| `just deps outdated` / `upgrade` | `composer outdated --direct` (with one legend) and the front end's `outdated`; `composer update` and the front end's update. `upgrade` refuses while `composer.local.json` is present, because `composer update` would write its local package paths into `composer.lock` |
| `just security [deps]` | `composer audit` and the front end's audit: one summary line per tool (`composer audit: 11 advisories (1 critical, 3 high)`), then one line per advisory (npm: per package). `--details` prints each tool's own report instead. Yarn's report is printed as is. Any advisory fails the run; abandoned packages are reported only |
| `just security secrets` | Every project type. Committed settings files, private keys under `.ddev/`, and, in tracked files (leaving out `vendor/`, `node_modules/` and lock files), private key headers and well-known token shapes: AWS access keys, GitHub and GitLab tokens, Stripe live keys, Slack tokens and webhooks, signed tokens (JWT). The file and line are printed, never the match. Then `SECRETS_COMMAND` when set. It scans the working tree, not the history: set `SECRETS_COMMAND` for that |
| `just check` | `lint`, `security` (its pattern scans report only), `test`, `build` when there is a front end, then `check.local`. Every step runs even after one fails, then a summary lists each as passed, failed or skipped, and the run fails when any failed. `check.before` runs first; if it fails, nothing else runs |
| `just test [--only <name>] [args]` | Fails when the DDEV project isn't running. `TEST_COMMAND` when set; with Mutagen, files synced first and after the hooks. A failed sync fails `test`, `check`, `build` and `format`. Then each app's `APP_<NAME>_TEST`, and each package's `composer test` script, else its own Pest or PHPUnit, else the project's runner with its `phpunit.xml`. The arguments go to the DDEV project (`main`), or with `--only` to the one named |
| `just release check` | The release build from the working tree, with no tag needed (the version is `check` when there's none), into a temporary folder in `RELEASE_DIR`; the zip is tested, then deleted. Uncommitted changes are a warning. No hooks run, and nothing is tagged, recorded or sent. `RELEASE_COMMAND` must write `$RELEASE_PACKAGE` and honour `RELEASE_DIR`: a build that writes elsewhere in the real `RELEASE_DIR` fails the check, since one with a fixed output path would overwrite real releases |
| `just update` | Also, after the hook, restarts every DDEV daemon (`web_extra_daemons`), not only workers, so each loads the new code. A Horizon daemon gets `horizon:terminate`, which lets running jobs finish before DDEV starts it again; every other daemon is restarted by name. A daemon that fails to restart is reported and never stops `update`. With Mutagen, files are synced at the start and again before the restart |
| `just pull` | `git pull --ff-only`. With no remote, or on a branch with no upstream, one line saying so, and exit 0. With arguments, `pull.remote` (see Hooks) |
| `just dev front` | Each script in `FRONT_SCRIPTS` |
| `just dev store` | `STORE_DEV`, on the host |
| `just dev logs` | The same log as `just logs` |

The front end's package manager comes from `packageManager` in `package.json`, else from the lock file: `package-lock.json` (npm), `pnpm-lock.yaml` (pnpm) or `yarn.lock` (Yarn).

**Laravel** (`type: laravel`)

| Recipe | Runs |
| --- | --- |
| `just doctor` | Also: `.env` or `ENV_TEMPLATE` present, `APP_KEY` set; and, while the project runs, `storage` and `bootstrap/cache` writable, PHP and its extensions matching `composer.json` (`composer check-platform-reqs`), the database answering (`artisan db:show`), every DDEV daemon running, Horizon running when a daemon runs it; notes when `config/horizon.php` has no block for the app's environment, or Chokidar is missing for Horizon's reload |
| `just setup [--no-seed]` | Also: `.env` from `ENV_TEMPLATE` when missing, and a key when `APP_KEY` is empty; migrations, with seeding (`SEED_COMMAND`, else `artisan db:seed`) on the first run only, unless `--no-seed`. A first run means the migrations table doesn't exist; when the database can't be reached, `setup` stops instead of guessing; the storage link, replaced if stale; Filament's assets, and Horizon's when the project publishes them and the installed Horizon still has `horizon:publish` (a failure there is only a warning). `PUBLISH_ASSETS=no` skips this. A project that commits Filament's published files sees them change after an upgrade, as expected |
| `just update` | Also: `artisan migrate`, `artisan optimize:clear`, and the package assets as in `setup` |
| `just reset` | Asks, naming the database type and saying that data entered by hand goes too; stops the DDEV daemons (Horizon after `horizon:terminate`); then `artisan migrate:fresh`, the seeding (`SEED_COMMAND`, else `artisan db:seed`), Redis emptied when the project has a `redis` service, `artisan optimize:clear`, the storage link; starts the daemons again, even when a step failed |
| `just test [args]` | `artisan test`, unless `TEST_COMMAND` is set. First it checks the database `phpunit.xml` names (MySQL, MariaDB or PostgreSQL) exists, and stops with a message when it doesn't |
| `just format` | Pint |
| `just lint` | Pint in test mode, then PHPStan when it is installed |
| `just console` | `artisan tinker` |
| `just clear [part]` | `optimize:clear`, or `cache:clear`, `config:clear`, `route:clear`, `view:clear` |
| `just optimize` | `artisan optimize` |
| `just db migrate` / `seed` | `artisan migrate`, `artisan db:seed` |
| `just logs` | The app's log: `artisan pail` when Pail is installed, else `storage/logs/laravel.log` followed |
| `just dev logs` | The app's log, and the web container's log beside it, which carries the DDEV daemons' output |
| `just dev queue` | Horizon when it is installed, the app's queue connection is `redis` and `config/horizon.php` has a block for the app's environment (or `'*'`): `artisan horizon:listen`, which restarts on code changes, when Chokidar is installed; else `artisan horizon`, with a warning that it won't reload. Otherwise `artisan queue:listen` on `DEV_QUEUES`. Refused when a queue worker already runs as a DDEV daemon |
| `just queue status` | `artisan queue:monitor` on the queues, the number of failed jobs, and whether the worker daemons run. The queues: when Horizon runs them (as for `just dev queue`), its supervisors for the app's environment, merged with its defaults; else `DEV_QUEUES`, which must then list every queue. Every step prints the list and its source |
| `just queue failed` | `artisan queue:failed`: time, id, connection, queue and class |
| `just queue retry <id>` / `all` | `artisan queue:retry`; `all` asks (`CONFIRM=retry-all`) |
| `just queue clear [<queue>]` / `--failed` | `artisan queue:clear` on that queue or each one in the list; `artisan queue:flush` for failed jobs. Each asks, naming the exact queues (`CONFIRM=clear`, `CONFIRM=clear-failed`) |
| `just queue reload` | Horizon run by a daemon: `artisan horizon:terminate`, then DDEV starts it again. Other worker daemons: `artisan queue:restart`, so each finishes its job and supervisord starts it again. The scheduler is left alone |
| `just queue watch` | As `just dev queue`. Refused, naming the command that stops it, when a worker already runs as a DDEV daemon |
| `just dev schedule` | `artisan schedule:work`. Refused when the scheduler already runs as a DDEV daemon |
| `just security code` | A scan for risky patterns: raw SQL built from a variable, shell commands or `eval` with a variable, `unserialize`, mass assignment from all input, mass-assignment protection turned off, unescaped Blade output, weak hashes |
| `just security config` | A key in `.env.example`, debug on by default, session cookies readable by scripts, sent without HTTPS or sent cross-site, nothing forcing HTTPS |

**WordPress** (`type: wordpress`)

Two layouts are supported, told apart by the files at the project's root:

- **A plugin repository:** the repository is the plugin. A PHP file at its root has a `Plugin Name:` header. The local site lives in DDEV's docroot (`docroot: wordpress`), which git ignores; `just setup` downloads WordPress into it and links the repository into `wp-content/plugins/<folder>`. The folder is `WP_PLUGIN_SLUG`, else the project folder's name.
- **A site repository:** the repository is the site, with WordPress in the docroot. Its own code is in `wp-content/mu-plugins` and `wp-content/themes`, plus the folders listed in `SECURITY_PATHS`.
- **Several plugins that depend on each other** use the site layout, or the plugin layout with a `setup.local` hook that brings in the others. The plugin layout links one plugin only.

Not covered: Bedrock (`type: wp-bedrock`), and a theme repository.

**The plugin link points back at the repository,** which holds the local site: a loop. Every tool the profile runs leaves the docroot out: the security scan, `phpcs`, `phpcbf` and `release`. Mutagen syncs the link as a link (tested: the container sees the same relative link). Tools the project sets up itself must leave the docroot out too: Xdebug path mappings, Composer's class map (`autoload.exclude-from-classmap`), an editor's index.

| Recipe | Runs |
| --- | --- |
| `just doctor` | Also: the layout, WordPress core present, the plugin linked and active, the site installed and the database answering; DDEV's PHP against the plugin's `Requires PHP`, with a note that CI should cover that lowest version too; `svn` in the web container when the tests need it; the docroot listed in `.distignore` |
| `just setup [--no-seed]` | Also: WordPress core when missing (`wp core download`); the plugin link; `wp core install` with the demo admin (`WP_ADMIN_USER`, `WP_ADMIN_PASSWORD`) when the site isn't installed yet; the plugin and `WP_PLUGINS` activated, installing those from the plugin directory when missing; `SEED_COMMAND` on the first run only, unless `--no-seed`. When the database can't be reached, the install fails and `setup` stops |
| `just update` | Also: core and the plugin link when missing, `wp core update-db`, `wp cache flush` |
| `just reset` | Refuses unless the site's database host is DDEV's (`db`, or `db:<port>`), and also when the site sets its environment type (`WP_ENVIRONMENT_TYPE`) to `production` or `staging`. WordPress reports `production` when no type is set; that default isn't refused. Then asks; a snapshot; `wp db reset`, then the install and activation as in `setup`, and `SEED_COMMAND` when set |
| `just test [args]` | PHPUnit with the project's own `phpunit.xml(.dist)` and the WordPress test library, as `wp scaffold plugin-tests` sets it up: the first run creates the test database (`WP_TESTS_DB`, `wordpress_test`), never the site's, and installs the library with `bin/install-wp-tests.sh`. That installer needs `svn` in the web container: `webimage_extra_packages: [subversion]` in `.ddev/config.yaml`. The profile never scaffolds and never writes a PHPUnit or phpcs file |
| `just format` | `phpcbf` |
| `just lint` | `phpcs`, then PHPStan when it is installed. Both use the project's ruleset (`phpcs.xml.dist` and the like), else the WordPress standard. `.ddev/`, and in a plugin repository the local site and `releases/`, are always left out |
| `just console` | `wp shell` |
| `just clear [part]` | `wp cache flush`, `wp transient delete --all` and `wp rewrite flush`, or one of them: `cache`, `transients`, `routes` |
| `just logs` | `wp-content/debug.log` followed |
| `just security code` | A scan of the project's own code: `$wpdb` queries built from a variable without `$wpdb->prepare()`, request data printed as is, request data stored (`update_option`, post meta, `$wpdb->insert`) with no `sanitize_` or `absint` on the line, shell commands or `eval` with a variable, `unserialize`, `extract`, TLS verification turned off, weak hashes. `phpcs` with the WordPress standard finds more (nonces, sanitising, escaping) |
| `just security config` | In a site repository, committed settings files (`wp-config*.php`, leaving out core's sample and the files DDEV writes): passwords and keys in them, debug turned on, no `DISALLOW_FILE_EDIT`. A plugin repository holds no site settings |
| `just release` | From a tag that matches the plugin's `Version` (the tag alone outside a plugin), with a clean working tree. `RELEASE_COMMAND` builds the package when set, after checking that no file git ignores lies in the sources it packs (`RELEASE_SOURCES`, else every tracked top-level folder but `.ddev/`); otherwise a plugin repository is packed from its tracked files into `<folder>/` inside the zip, leaving out what `.distignore` lists. Ignored and untracked files never go in. Then `unzip -t` and a SHA-256 checksum beside the zip. `just release tag` stays the project's own |

`optimize` and `db migrate`/`seed` have no WordPress section.

**Craft CMS** (`type: craftcms`)

Covered: a site repository, with Craft at the project's root. A standalone plugin repository isn't covered yet (see Not covered).

| Recipe | Runs |
| --- | --- |
| `just doctor` | Also: `.env` or a template present, `CRAFT_SECURITY_KEY` set; and, while the project runs, `storage` writable, PHP and its extensions matching `composer.json`, Craft installed (`craft install/check`), and a note when the project config has changes not applied yet |
| `just setup [--no-seed]` | Also: `.env` from `ENV_TEMPLATE`, else Craft's `.env.example.dev`, when missing; the app ID and security key when `CRAFT_SECURITY_KEY` is empty (`craft setup/keys`, whose output isn't shown: the key is never printed). When Craft isn't installed yet, `craft install/craft` with the demo admin (`CRAFT_ADMIN_USER`, `CRAFT_ADMIN_PASSWORD`), which applies the project config, then `SEED_COMMAND` unless `--no-seed`; otherwise `craft up` (migrations and project config). When the database can't be reached, the install fails and `setup` stops |
| `just update` | Also: `craft up`, then `craft clear-caches/all` |
| `just reset` | Refuses unless Craft's database host is DDEV's (`db`, or `db:<port>`), read from the connection Craft resolves (a DSN or the server settings), and unless Craft's environment is `dev`, `development`, `local` or unset. `CRAFT_ENVIRONMENT` is free text, so any other value (`prod`, `live`, `stage`) refuses. Then asks; stops the DDEV daemons; a snapshot; `craft db/drop-all-tables`; the install as in `setup`; `SEED_COMMAND` when set; the caches cleared; the daemons started again, even when a step failed |
| `just test [args]` | Pest, else PHPUnit, else Codeception, from `vendor/bin`, unless `TEST_COMMAND` is set |
| `just format` | ECS with `--fix` (`craftcms/ecs`, with the project's `ecs.php`) |
| `just lint` | ECS, then PHPStan when it is installed |
| `just console` | `craft shell` |
| `just clear [part]` | `craft clear-caches/all`, or `cache` (data caches) or `templates` (compiled templates) |
| `just db migrate` / `seed` | `craft migrate/all`; `SEED_COMMAND`, since Craft has no seeding of its own |
| `just logs` | The newest three files in `storage/logs` (Craft names them by date), as they are when the command starts |
| `just security code` | A scan of `modules`, `src`, `config` and `SECURITY_PATHS`: SQL built from a variable (`createCommand`, `where`), shell commands or `eval` with a variable, `unserialize`, weak hashes; and `|raw` in Twig templates |
| `just security config` | A security key in a settings template, dev mode or admin changes on in `.env.example.production`, and dev mode or admin changes always on in `config/general.php` |

`optimize` has no Craft section.

**Releases.** The package goes to `RELEASE_DIR` (`releases/`; git must ignore it). `RELEASE_COMMAND` runs on the host, from the DDEV folder, with `RELEASE_VERSION`, `RELEASE_SLUG`, `RELEASE_DIR` and `RELEASE_PACKAGE` (`<dir>/<folder>-<version>.zip`) set. It should write the zip to `RELEASE_PACKAGE`; when it keeps its own file name, the one new zip in `RELEASE_DIR` is taken, and several new zips stop the release. Build steps the default packing needs (none, usually) go in `release.before`.

**Tests on an old PHP.** A plugin that supports PHP 7.4 needs PHPUnit 7 to 9 with `yoast/phpunit-polyfills`, the versions the WordPress test library accepts; a newer PHPUnit pulled in later won't run there. Run that PHP in CI; `just doctor` notes when DDEV's PHP is newer than the plugin's `Requires PHP`.

`just dev` with no parts runs every local part that applies: `front` when there is a front end, `queue` when no queue daemon runs, and `logs`. `DEV_PARTS` replaces that list.

The storage link is relative when `symfony/filesystem` is installed, and absolute otherwise.

## Security findings

- **Each finding is one line:** severity, rule id, file and line, what to do.
- **High and medium findings fail `just security`.** Low ones are reported only. The closing line names where the failures came from: `2 to fix: composer audit, secrets`.
- **In `just check` the pattern scans report only:** findings from `code` and `config` are printed but never fail `check`. Committed secrets (`secrets`, and keys `config` finds such as `app-key-example`) and the dependency audit (`deps`) still do. Run `just security` to check strictly.
- **A line accepted on purpose** carries a comment with `security-ok:` and the reason, and is skipped: `md5($id); // security-ok: cache key only`. A marker with no reason after it doesn't count. A project that already uses another marker lists it in `SECURITY_OK_MARKERS`. A marker accepts every finding on its line, whatever the reason says: keep such lines short.
- **Order:** the findings, then `security.local` only when the checks passed, then the verdict line. `security.always` runs either way.
- **First run on an older codebase:** expect findings in code written before the scan existed. Mark the accepted ones with a reason, and fix the rest; until then `just security` fails on them, while `just check` only reports them.
- **Raw SQL with bindings** (`whereRaw("{$column} like ?", [$value])`) is a low `sql-raw` finding: a column name from code is safe, and the values are bound. Mark it `security-ok:` when it is. Raw SQL built from a variable with no bindings stays high.
- **Each finding names its rule,** a stable id in brackets: `high    [unserialize] app/Old.php:2  …`. Rewording the advice in a later version changes no id.
- **A baseline accepts an older codebase's existing findings at once.** Set `SECURITY_BASELINE` (for example `scripts/security-baseline.tsv`, relative to the DDEV folder) and run `just security --baseline`, or name the file: `just security --baseline scripts/security-baseline.tsv`, which then says to set `SECURITY_BASELINE` to it. It prints what it accepted, by severity, and writes one line per file, rule and line: the file, the rule id, a SHA-256 of the line's trimmed text, and how many identical lines it accepts. The line's text itself is never written, so the committed file can't copy a secret from the code. No line numbers: moving code or editing other lines keeps a finding accepted, while editing the line, or adding one more identical line than the count, shows it again.
- **The baseline is committed, reviewed like code, and written again only on purpose.** `--baseline` refuses when the file exists. `just security --baseline --update` rewrites it and lists each change with its count (`+1`, `-1`), so the commit's reviewer sees what was accepted. `just security` counts the accepted findings, and, when both `code` and `config` ran, the entries no longer found, so the file can shrink; neither fails the run.
- **Private keys committed under `.ddev/`** (`id_rsa`, `id_ed25519`, `id_ecdsa`, `*.pem`, `*.key`, `*.p12`) are a high finding for every project type (`key-committed`, in `secrets`): `homeadditions` is copied into the container's home. Like other committed secrets, they are never accepted by the baseline.
- **A test value that looks like a token** (a sample JWT in a test) is accepted like any other line, with `security-ok:` and the reason on its line.
- **Secrets are never printed.** `doctor`, `security` and `setup` name the settings (`CRAFT_SECURITY_KEY`, `WP_ADMIN_PASSWORD`, `CRAFT_ADMIN_PASSWORD`), never their values. The demo admin passwords go to the installers on standard input, never on a command line, where `ps` would show them.
- **DDEV's own `.ddev/.env*` files** hold local values, so they count as committed settings only when one holds a key, secret, token or password with a value. The one value accepted is DDEV's local `db`, and only for database variables (`DB_*`, `CRAFT_DB_*`): an `API_TOKEN` of `db` still counts.
- **Committed secrets are never accepted:** a committed settings file, a key in `.env.example`, a password or key in `wp-config*.php`, a token in the code. `--baseline` covers `code` and `config`: it prints the secrets `config` finds and exits 1. A project with keys in git adopts `just security` strictly only after removing and rotating them, which is its owner's work.
- **"Nothing forces HTTPS" has a folder and no line,** so the baseline keeps it with an empty text. When the edge (a CDN or proxy) enforces HTTPS, set `HTTPS_AT_EDGE=yes` instead.
- **Other audits keep their own baselines.** A project that runs another audit tool (from `lint.local`, say) keeps that tool's own accepted list; this baseline covers only the profile's scans.
- **The working files** sit next to the baseline, never in the system temp folder, and are removed however the run ends.
- **Function rules match bare calls only** (`system(`, `\system(`): not a method or static call (`->system(`, `::system(`), a function declaration, a variable function (`$system(`) or a namespaced function of the same name. This holds for `shell-exec`, `unserialize`, `extract` and `weak-hash`.
- **The code scan matches patterns.** It finds the common mistakes quickly; it doesn't follow data through the app the way a full analyser does.

## Adding a framework

Each script that depends on the framework has a `case "$(project_type)"` with one section per DDEV project type. To cover another type (for example `drupal`), add a section to each of those scripts and a table to this file. Until then, those recipes stop and name the script to add it to.

## Not covered

These stay the project's own scripts, as the spec says for profiles:

- Remote groups: `deploy`, `infra`, `edge`, `servers`, `publish`, `upload`. `just clear <env>` runs the project's `clear.remote`.
- Data from an environment: `just fetch`, and `just pull <env>` and `just pull front` beyond running the project's `pull.remote`. A project that always needs `just pull front` calls it from its `setup.local` and `update.local` hooks.
- `code` and `config` outside Laravel, WordPress and Craft CMS: add the project's scanners to `scripts/security`. A full secrets scanner, history included: set `SECRETS_COMMAND`.
- `just release tag`, and `just release` without `RELEASE_COMMAND` outside a WordPress plugin repository.
- A standalone Craft CMS plugin repository. An outline for when one is needed: the local site requires the plugin as a Composer path repository (symlinked), and `setup` runs `craft plugin/install <handle>` with the handle from `extra.handle` in the plugin's `composer.json`; `release` runs the checks only, since a Craft plugin ships as a Composer package from a tag, with no zip; `publish` is the tag push; Craft versions are covered by a CI matrix. A plugin developed inside a larger repository (path repositories in a packages folder) uses the site layout.
- Upgrading with Yarn 2 or later, which upgrades by package name: `ddev exec yarn up <package>`.
