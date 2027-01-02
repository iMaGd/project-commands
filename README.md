# Project commands

One set of [`just`](https://just.systems) command names for every project, whatever stack runs underneath. Move between projects and type the same words: `just setup`, `just test`, `just dev`, `just deploy stage`.

The full rules are in [SPEC.md](SPEC.md).

## Quick start

1. Install just 1.60.0 or later (see [Installing just](#installing-just)).
2. Copy `templates/justfile` and `templates/scripts/` into your project's root. If a profile matches your local stack, copy its `scripts/` over them (see [Profiles](#profiles)).
3. Fill in the scripts your project needs, and delete the recipes it doesn't. Never rename them.
4. Run `just` to see the list.

```console
$ just setup            # first run after cloning
$ just dev              # run the watchers while you work
$ just test             # the tests, the way CI runs them
$ just deploy stage     # deploy to stage
$ just deploy prod rollback
```

## Installing just

| System | Command |
| --- | --- |
| macOS (Homebrew) | `brew install just` |
| Debian 13, Ubuntu 24.04 and their derivatives | `apt install just` |

Then check the version with `just --version`: this spec needs 1.60.0 or later, and system package repositories can lag behind. Other systems and package managers are listed in just's manual under [Packages](https://just.systems/man/en/packages.html).

## Cheatsheet

Every shared command on one page. `<env>` is `stage`, `preprod` or `prod`; `<target>` is whatever the command acts on. [SPEC.md](SPEC.md) has what each one must and must never do.

**Everyday (local)**

```
just                      list the recipes
just doctor               check this machine, change nothing
just setup                first run after cloning (safe to repeat)
just update               after a pull: dependencies and database changes
just reset                rebuild the local database and demo data (asks)
just start | stop | restart
just logs                 follow the local logs
just test [args]          the tests, the way CI runs them
just format [path…]       fix formatting
just lint [path…]         report problems, change nothing
just check                every check CI runs before a deploy
just build [front]        production build locally
just console [db|cache]   interactive session in the app, or its database or cache
just console <command…>   one command of the framework's command line
just shell                shell in the local environment (alias: just ssh)
```

With several apps in one repository, `test`, `lint` and `format` cover them all; `--only <name>` picks one.

**Development, caches and security**

```
just dev [part…]          run the watchers: front, store, queue, schedule, logs
just clear [part]         clear local caches: cache, config, routes, views
just clear <env> [part]   clear caches on an environment
just optimize             build the caches as production does
just security [part]      static checks: code, secrets, deps, config
```

**Git and data**

```
just pull                 pull the current branch
just pull front           download built front-end assets
just pull <env> db|files  download and apply an environment's data
just fetch <env> db|files download only
just db export [file]     write a local database copy into dumps/
just db import <file>     import a fetched or exported database copy
```

**Deploy, infra and edge**

```
just deploy <env>                    deploy (asks on prod)
just deploy <env> plan|rollback|releases|env-setup|env|logs|status|diagnose|backup|restore-test
just deploy <env> run "<command>"    one command on the deployed app
just deploy build                    build the deploy package only
just infra <target> init|plan|apply|output|validate|raw
just edge <env> [plan|rollback|purge|secret|logs|status]
```

**Servers (action first)**

```
just servers find <term>
just servers ping <target>
just servers run <target> "<command>"
just servers patch <target>
just servers reboot <target> [--ec2|--vultr|…]
just servers report <target>
just servers logs <target> [--since 6h|--follow]
just servers diagnose <target>
```

**Releases**

```
just release                 build the release package from the current tag
just release check           try the build from the working tree, keep nothing
just release tag <version>   set the version and tag
just publish <target>        send to a public repository (wporg, npm…)
just upload <target>         copy to private storage (dropbox…)
```

**Other groups**

```
just db migrate | seed
just queue status | failed | retry <id>|all | clear [<queue>|--failed] | reload | watch
just deps outdated | upgrade
```

**Project recipes, when a project has them** (shapes the spec sets, not shared names)

```
just access <account> grant [--for 1h] | revoke | lock
just deploy <env> finish     a project's own step inside a shared group
```

Put them in the "Project recipes" section at the end of the template's justfile: a group named after the job, with subcommands, never reusing a shared name.

**Settings**

```
scripts/settings.env                  committed; no secrets, hosts or addresses
scripts/settings.local.env            this machine only, git-ignored
scripts/settings.local.env.example    the keys a fresh clone fills in
```

Remote changes ask for the target's name to be typed. Without a terminal, set `CONFIRM=<target>` for that one command.

## Profiles

A profile fills in the scripts for one local stack. The recipe names never change; only what runs underneath.

| Profile | Local stack | Frameworks |
| --- | --- | --- |
| [`profiles/ddev/`](profiles/ddev/PROFILE.md) | DDEV | Any DDEV project for the basics; Laravel, WordPress (a plugin or a site) and Craft CMS in full |

## How it fits together

- **The justfile only names things.** Each recipe calls a script in `scripts/`.
- **The scripts do the work,** with the project's own tools (containers, npm, a framework's command line). CI calls the same scripts and never needs just.
- **Safety lives in the scripts.** `scripts/lib/confirm.sh` asks for a target's name before a remote change on production, and accepts `CONFIRM=<target>` when there's no terminal. CI passes without asking only in a job whose environment is that target.

## Adopting it

- **Copy once, then own it.** just can't import a file from a URL, and a copied justfile works on a fresh clone before anything is installed.
- **Settings live in `scripts/settings.env`,** committed and free of secrets and hosts. `scripts/settings.local.env` overrides it on one machine; merge `templates/.gitignore` into yours so it, and the `releases/`, `dumps/` and `reports/` folders, stay out of git.
- **Scripts your framework ships** (a package manager's `setup` or `dev` script) stay. A recipe may call one when it does the same job, never alongside its own steps for that job.
- **`just release` needs a tag.** A project that builds from its working tree today adds `just release tag` first, and uses `just release check` until then.
- **Several apps in one repository** are listed in settings (`APPS`, `PACKAGES`); bare recipes cover them all and `--only <name>` picks one.
- **Delete the scripts of recipes you removed,** after each copy of the template or a profile: copying brings them back. A profile's `just doctor` lists the scripts no recipe calls.
- **Say which version you follow** in the comment at the top of your justfile: `# Follows project-commands v0.14.0`.
- **Point your agents at it.** Add a line to your `AGENTS.md` or `CLAUDE.md` linking to the version of `SPEC.md` you follow.
- **Keep it out of production.** The justfile and `scripts/` are development tools: leave them out of your deploy package. `export-ignore` in `.gitattributes` covers `git archive` only. Check how your package is built (`tar --exclude`, rsync filters, a Dockerfile's `.dockerignore`) and leave them out there.

## What's here

| Path | What it is |
| --- | --- |
| `SPEC.md` | The naming rules and every shared command |
| `AGENTS.md` | How the spec came about and how to maintain it, for people and AI agents |
| `templates/justfile` | Every shared recipe, each calling its script |
| `templates/scripts/` | A stub per recipe, `settings.env` and `settings.local.env.example`, plus `lib/confirm.sh` for typed confirmation, `lib/settings.sh` to read the settings, `lib/redact.sh` to redact output from a private `prod`, and `lib/gitlab.sh` to start a protected GitLab CI deploy |
| `templates/.gitignore` | What every project keeps out of git |
| `examples/containers/` | Scripts for a project whose services run in containers |
| `examples/npm-only/` | Scripts for a project with a package manager alone |
| `examples/plugin/` | Release and publish scripts for a plugin |
| `examples/ci-deploy/` | A deploy script that starts a protected CI deploy job and follows it |
| `profiles/ddev/` | Filled-in scripts for projects that run locally in DDEV |

## Versions

The spec uses semantic versioning. A change to a name or its meaning is a new major version; a new command is a minor version. See [CHANGELOG.md](CHANGELOG.md).

## Licence

MIT. See [LICENSE](LICENSE).
