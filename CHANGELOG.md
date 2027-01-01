# Changelog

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
