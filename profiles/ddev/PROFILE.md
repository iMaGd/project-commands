# DDEV profile

Follows project-commands v0.5.1.

Scripts for projects that run locally in [DDEV](https://ddev.readthedocs.io). The recipe names and their meanings are the ones in [SPEC.md](../../SPEC.md); only what runs underneath is filled in.

## What the machine needs

- just 1.60.0 or later
- DDEV, with a container runtime it supports, running
- A DDEV project: `.ddev/config.yaml` at the repository root
- For `just dev front`: the dev server's port exposed in `.ddev/config.yaml` (`web_extra_exposed_ports`), or the browser can't reach it
- For the `store` part: the platform's command line installed on the host and signed in

`just doctor` checks these. It also reports DDEV services that aren't running, SSH keys Composer needs, several front-end lock files, and repositories added by `composer.local.json`.

## Adopting it

1. Copy `templates/justfile` and `templates/scripts/` into the project root.
2. Copy `profiles/ddev/scripts/` over `scripts/`. It adds `scripts/lib/ddev.sh`, `scripts/profile.env`, and replaces the stubs it fills in.
3. Set what differs in `scripts/profile.env`.
4. Run `just doctor`, then `just setup`.

The scripts read the project type from `type:` in `.ddev/config.yaml`. A recipe with no section for that type stops and names the script to add one to.

## Settings

`scripts/profile.env` holds the project's settings, one `KEY=value` per line. Commit it: it holds no secrets. A variable set in the environment wins over the file, for one run: `FRONT_SCRIPTS=dev just dev front`.

| Setting | Default | Meaning |
| --- | --- | --- |
| `ENV_TEMPLATE` | `.env.example` | The file `just setup` copies to `.env` when there is none |
| `DEV_PARTS` | Every local part that applies | What `just dev` runs with no parts named |
| `FRONT_SCRIPTS` | `dev` | The `package.json` scripts the `front` part runs side by side |
| `DEV_QUEUES` | `default` | The queues the `queue` part listens on, in order. Not used when the part runs Horizon |
| `STORE_DEV` | Empty | The command for the `store` part |
| `STORE_CHECK` | Empty | A command that succeeds when the `store` part's command line is signed in; `just doctor` runs it |
| `IGNORE_PLATFORM_REQS` | Empty | PHP requirements the project skips on purpose (`ext-imagick ext-intl`); `just doctor` leaves them out of its check |

## Hooks

When the project has `scripts/setup.local`, `scripts/update.local` or `scripts/reset.local`, the matching recipe runs it as its last step. A hook holds the project's own steps (downloading built front-end assets, publishing a package's files) so the profile's scripts stay as they are. A hook must be executable.

## Extra rules

- **Every tool runs inside DDEV,** never the PHP, Composer or Node installed on the host. The one exception is the `store` part: an app-store platform's command line runs on the host, because it needs the browser and its own sign-in.
- **`just stop` stops this project only,** never other DDEV projects.
- **`just reset` and `just db import` take a DDEV snapshot first,** so `ddev snapshot restore` brings the database back. The snapshot covers the database only: not Redis, and not files in object storage. Both ask by typed name: `reset` and `import`, or `CONFIRM=reset` and `CONFIRM=import` without a terminal.
- **`just reset` refuses to run unless the app is set to local** (`APP_ENV=local` for Laravel).
- **`just dev` leaves nothing running,** on the host or in the container, after Ctrl-C or after one watcher stops.
- **`just dev` never starts the `store` part by default.** A platform's dev session can change the app's remote settings (its URLs, for example), so it runs only when named: `just dev store`, or in `DEV_PARTS`.
- **A worker never runs twice.** `just dev queue` and `just dev schedule` are refused when the same worker already runs as a DDEV daemon (`web_extra_daemons`).
- **The registered folder wins.** DDEV refuses to start a project from a path spelled with other capitals than the one it registered (`Projects` and `projects`). The scripts move to the registered spelling, and `just doctor` notes it. This corrects capitals only: a symlinked path is left alone. The registered folder comes from DDEV's own project list (`~/.ddev/project_list.yaml`, or the same file in the XDG config folder), an internal file, with `ddev list` as the fallback.

## What each recipe runs

**Any DDEV project**

| Recipe | Runs |
| --- | --- |
| `just start` / `stop` / `restart` | `ddev start`, `ddev stop` |
| `just shell` | `ddev ssh` |
| `just logs` | The web container's log: `ddev logs --follow --tail 20` |
| `just setup` / `update` | `ddev start` when stopped; `ddev auth ssh` when Composer needs SSH keys and none is loaded; `composer install`; the front end's install when it has a lock file; then the hook |
| `just build [front]` | The front end's `build` script |
| `just db import <file>` | A snapshot, then `ddev import-db` |
| `just deps outdated` / `upgrade` | `composer outdated --direct` and the front end's `outdated`; `composer update` and the front end's update. `upgrade` refuses while `composer.local.json` is present, because `composer update` would write its local package paths into `composer.lock` |
| `just security [deps]` | `composer audit` and the front end's audit |
| `just check` | `lint`, `security`, `test`, then `build` when there is a front end |
| `just update` | Also, after the hook, restarts every DDEV daemon (`web_extra_daemons`), not only workers, so each loads the new code. A Horizon daemon gets `horizon:terminate`, which lets running jobs finish before DDEV starts it again; every other daemon is restarted by name. A daemon that fails to restart is reported and never stops `update`. With Mutagen, files are synced at the start and again before the restart |
| `just pull` | `git pull --ff-only` |
| `just dev front` | Each script in `FRONT_SCRIPTS` |
| `just dev store` | `STORE_DEV`, on the host |
| `just dev logs` | The same log as `just logs` |

The front end's package manager comes from `packageManager` in `package.json`, else from the lock file: `package-lock.json` (npm), `pnpm-lock.yaml` (pnpm) or `yarn.lock` (Yarn).

**Laravel** (`type: laravel`)

| Recipe | Runs |
| --- | --- |
| `just doctor` | Also: `.env` or `ENV_TEMPLATE` present, `APP_KEY` set; and, while the project runs, `storage` and `bootstrap/cache` writable, PHP and its extensions matching `composer.json` (`composer check-platform-reqs`), the database answering (`artisan db:show`), every DDEV daemon running, Horizon running when a daemon runs it; notes when `config/horizon.php` has no block for the app's environment, or Chokidar is missing for Horizon's reload |
| `just setup` | Also: `.env` from `ENV_TEMPLATE` when missing, and a key when `APP_KEY` is empty; migrations, with seeding on the first run only; the storage link, replaced if stale |
| `just update` | Also: `artisan migrate`, then `artisan optimize:clear` |
| `just reset` | `artisan migrate:fresh --seed`; Redis emptied when the project has a `redis` service; `artisan optimize:clear`; the storage link |
| `just test [args]` | `artisan test` |
| `just format` | Pint |
| `just lint` | Pint in test mode, then PHPStan when it is installed |
| `just console` | `artisan tinker` |
| `just clear [part]` | `optimize:clear`, or `cache:clear`, `config:clear`, `route:clear`, `view:clear` |
| `just optimize` | `artisan optimize` |
| `just db migrate` / `seed` | `artisan migrate`, `artisan db:seed` |
| `just logs` | The app's log: `artisan pail` when Pail is installed, else `storage/logs/laravel.log` followed |
| `just dev logs` | The app's log, and the web container's log beside it, which carries the DDEV daemons' output |
| `just dev queue` | Horizon when it is installed, the app's queue connection is `redis` and `config/horizon.php` has a block for the app's environment (or `'*'`): `artisan horizon:listen`, which restarts on code changes, when Chokidar is installed; else `artisan horizon`, with a warning that it won't reload. Otherwise `artisan queue:listen` on `DEV_QUEUES`. Refused when a queue worker already runs as a DDEV daemon |
| `just dev schedule` | `artisan schedule:work`. Refused when the scheduler already runs as a DDEV daemon |
| `just security code` | A scan for risky patterns: raw SQL built from a variable, shell commands or `eval` with a variable, `unserialize`, mass assignment from all input, mass-assignment protection turned off, unescaped Blade output, weak hashes |
| `just security config` | Committed settings files, a key in `.env.example`, debug on by default, session cookies readable by scripts, sent without HTTPS or sent cross-site, nothing forcing HTTPS |

`just dev` with no parts runs every local part that applies: `front` when there is a front end, `queue` when no queue daemon runs, and `logs`. `DEV_PARTS` replaces that list.

The storage link is relative when `symfony/filesystem` is installed, and absolute otherwise.

## Security findings

- **Each finding is one line:** severity, file and line, what to do.
- **High and medium findings fail the run,** so `just check` stops on them. Low ones are reported only.
- **A line accepted on purpose** carries a comment with `security-ok:` and the reason, and is skipped: `md5($id); // security-ok: cache key only`.
- **The code scan matches patterns.** It finds the common mistakes quickly; it doesn't follow data through the app the way a full analyser does.

## Adding a framework

Each script that depends on the framework has a `case "$(project_type)"` with one section per DDEV project type. To cover another type (for example `wordpress` or `craftcms`), add a section to each of those scripts and a table to this file. Until then, those recipes stop and name the script to add it to.

## Not covered

These stay the project's own scripts, as the spec says for profiles:

- Remote groups: `deploy`, `infra`, `edge`, `servers`, `publish`, `upload`, and `just clear <env>`.
- Data from an environment: `just pull <env>`, `just fetch`, `just pull front`. A project that always needs `just pull front` calls it from its `setup.local` and `update.local` hooks.
- `just security secrets`, and `code` and `config` outside Laravel: add the project's scanners to `scripts/security`.
- `just release`.
- Upgrading with Yarn 2 or later, which upgrades by package name: `ddev exec yarn up <package>`.
