# DDEV profile

Follows project-commands v0.4.0.

Scripts for projects that run locally in [DDEV](https://ddev.readthedocs.io). The recipe names and their meanings are the ones in [SPEC.md](../../SPEC.md); only what runs underneath is filled in.

## What the machine needs

- just 1.60.0 or later
- DDEV, with a container runtime it supports, running
- A DDEV project: `.ddev/config.yaml` at the repository root
- For `just dev front`: the dev server's port exposed in `.ddev/config.yaml` (`web_extra_exposed_ports`), or the browser can't reach it

`just doctor` checks all of these.

## Adopting it

1. Copy `templates/justfile` and `templates/scripts/` into the project root.
2. Copy `profiles/ddev/scripts/` over `scripts/`. It adds `scripts/lib/ddev.sh` and replaces the stubs it fills in.
3. Run `just doctor`, then `just setup`.

The scripts read the project type from `type:` in `.ddev/config.yaml`. A recipe with no section for that type stops and names the script to add one to.

## Extra rules

- **Every tool runs inside DDEV,** never the PHP, Composer or Node installed on the host.
- **`just stop` stops this project only,** never other DDEV projects.
- **`just reset` and `just db import` take a DDEV snapshot first,** so `ddev snapshot restore` undoes them. Both ask by typed name: `reset` and `import`, or `CONFIRM=reset` and `CONFIRM=import` without a terminal.
- **`just reset` refuses to run unless the app is set to local** (`APP_ENV=local` for Laravel).

## What each recipe runs

**Any DDEV project**

| Recipe | Runs |
| --- | --- |
| `just start` / `stop` / `restart` | `ddev start`, `ddev stop` |
| `just shell` | `ddev ssh` |
| `just logs` | The web container's log: `ddev logs --follow --tail 20` |
| `just setup` / `update` | `ddev start`, then `composer install` and `npm ci` when their lock files exist |
| `just build [front]` | `npm run build` |
| `just db import <file>` | A snapshot, then `ddev import-db` |
| `just deps outdated` / `upgrade` | `composer outdated --direct` and `npm outdated`; `composer update` and `npm update` |
| `just security [deps]` | `composer audit` and `npm audit` |
| `just check` | `lint`, `security`, `test`, then `build` when there is a front end |
| `just pull` | `git pull --ff-only` |
| `just dev logs`, `just dev front` | The same log as `just logs`, `npm run dev` |

**Laravel** (`type: laravel`)

| Recipe | Runs |
| --- | --- |
| `just doctor` | Also: `APP_KEY` set; and, while the project runs, `storage` and `bootstrap/cache` writable, PHP and its extensions matching `composer.json` (`composer check-platform-reqs`), the database answering (`artisan db:show`) |
| `just setup` | Also: `.env` from `.env.example` and a key when missing; migrations, with seeding on the first run only; the storage link |
| `just update` | Also: `artisan migrate` |
| `just reset` | `artisan migrate:fresh --seed` |
| `just test [args]` | `artisan test` |
| `just format` | Pint |
| `just lint` | Pint in test mode, then PHPStan when it is installed |
| `just console` | `artisan tinker` |
| `just clear [part]` | `optimize:clear`, or `cache:clear`, `config:clear`, `route:clear`, `view:clear` |
| `just optimize` | `artisan optimize` |
| `just db migrate` / `seed` | `artisan migrate`, `artisan db:seed` |
| `just logs`, `just dev logs` | The app's log: `artisan pail` when Pail is installed, else `storage/logs/laravel.log` followed |
| `just security code` | A scan for risky patterns: raw SQL built from a variable, shell commands or `eval` with a variable, `unserialize`, mass assignment from all input, mass-assignment protection turned off, unescaped Blade output, weak hashes |
| `just security config` | Committed settings files, a key in `.env.example`, debug on by default, session cookies readable by scripts, sent without HTTPS or sent cross-site, nothing forcing HTTPS |
| `just dev queue`, `just dev schedule` | `artisan queue:listen`, `artisan schedule:work` |

`just dev` with no parts runs `front queue logs`, or the list in `DEV_PARTS`.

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
- Data from an environment: `just pull <env>`, `just fetch`, `just pull front`.
- `just security secrets`, and `code` and `config` outside Laravel: add the project's scanners to `scripts/security`.
- `just release`.
