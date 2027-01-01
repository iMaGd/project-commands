# Changelog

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
