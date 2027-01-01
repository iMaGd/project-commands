# Project commands

One set of [`just`](https://just.systems) command names for every project, whatever stack runs underneath. Move between projects and type the same words: `just setup`, `just test`, `just dev`, `just deploy stage`.

The full rules are in [SPEC.md](SPEC.md).

## Quick start

1. Install just 1.60.0 or later.
2. Copy `templates/justfile` and `templates/scripts/` into your project's root.
3. Fill in the scripts your project needs, and delete the recipes it doesn't. Never rename them.
4. Run `just` to see the list.

```console
$ just setup            # first run after cloning
$ just dev              # run the watchers while you work
$ just test             # the tests, the way CI runs them
$ just deploy stage     # deploy to stage
$ just deploy prod rollback
```

## How it fits together

- **The justfile only names things.** Each recipe calls a script in `scripts/`.
- **The scripts do the work,** with the project's own tools (containers, npm, a framework's command line). CI calls the same scripts and never needs just.
- **Safety lives in the scripts.** `scripts/lib/confirm.sh` asks for a target's name before a remote change on production, and accepts `CONFIRM=<target>` when there's no terminal.

## Adopting it

- **Copy once, then own it.** just can't import a file from a URL, and a copied justfile works on a fresh clone before anything is installed.
- **Say which version you follow** in the comment at the top of your justfile: `# Follows project-commands v0.1.0`.
- **Point your agents at it.** Add a line to your `AGENTS.md` or `CLAUDE.md` linking to the version of `SPEC.md` you follow.
- **Keep it out of production.** The justfile and `scripts/` are development tools: leave them out of your deploy package (for example with `export-ignore` in `.gitattributes`).

## What's here

| Path | What it is |
| --- | --- |
| `SPEC.md` | The naming rules and every shared command |
| `AGENTS.md` | How the spec came about and how to maintain it, for people and AI agents |
| `templates/justfile` | Every shared recipe, each calling its script |
| `templates/scripts/` | A stub per recipe, plus `lib/confirm.sh` for typed confirmation |
| `examples/containers/` | Scripts for a project whose services run in containers |
| `examples/npm-only/` | Scripts for a project with a package manager alone |
| `examples/plugin/` | Release and publish scripts for a plugin |

## Versions

The spec uses semantic versioning. A change to a name or its meaning is a new major version; a new command is a minor version. See [CHANGELOG.md](CHANGELOG.md).

## Licence

MIT. See [LICENSE](LICENSE).
