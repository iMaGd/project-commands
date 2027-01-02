#!/usr/bin/env bash
# Helpers for the DDEV profile. Source it from a script that has changed into the project root.

# ---- Settings ----------------------------------------------------------------------------------

# The project's scripts/ folder, as an absolute path: scripts may change into DDEV_ROOT.
SCRIPTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# The repository root, where the justfile lives. Hooks get both.
REPO_ROOT="$(cd "$SCRIPTS_DIR/.." && pwd)"
export SCRIPTS_DIR REPO_ROOT

# Read scripts/settings.env, then scripts/settings.local.env (the template's lib/settings.sh).
# A variable already set in the environment wins.
source "$SCRIPTS_DIR/lib/settings.sh"
: "${ENV_TEMPLATE:=.env.example}"
: "${FRONT_SCRIPTS:=dev}"
: "${DEV_QUEUES:=default}"
: "${STORE_DEV:=}"
: "${STORE_CHECK:=}"
: "${IGNORE_PLATFORM_REQS:=}"
: "${DDEV_ROOT:=}"
: "${TEST_COMMAND:=}"
: "${SEED_COMMAND:=}"
: "${SECURITY_PATHS:=}"
: "${SECURITY_OK_MARKERS:=}"
: "${HTTPS_AT_EDGE:=}"
: "${HOST_NODE_VERSION:=}"
: "${HOST_TOOLS:=}"
: "${PUBLISH_ASSETS:=}"
: "${WP_PLUGIN_SLUG:=}"
: "${WP_PLUGINS:=}"
: "${WP_TITLE:=Local site}"
: "${WP_ADMIN_USER:=admin}"
: "${WP_ADMIN_PASSWORD:=admin}"
: "${WP_ADMIN_EMAIL:=admin@example.com}"
: "${WP_TESTS_DB:=wordpress_test}"
: "${CRAFT_ADMIN_USER:=admin}"
: "${CRAFT_ADMIN_PASSWORD:=password}"
: "${CRAFT_ADMIN_EMAIL:=admin@example.com}"
: "${CRAFT_SITE_NAME:=Local site}"
: "${RELEASE_COMMAND:=}"
: "${SECURITY_BASELINE:=}"
: "${SECRETS_COMMAND:=}"
: "${RELEASE_DIR:=releases}"
: "${RELEASE_SOURCES:=}"
: "${APPS:=}"
: "${PACKAGES:=}"

# ---- Project -----------------------------------------------------------------------------------

# Move into the DDEV project (DDEV_ROOT when it lives in a subfolder), stop unless it is one, and
# move to the folder DDEV registered for it.
require_project() {
    enter_ddev_root
    [ -f .ddev/config.yaml ] || { echo "No .ddev/config.yaml in $PWD: run ddev config first, or set DDEV_ROOT in scripts/settings.env." >&2; exit 1; }
    enter_approot
}

# Change into DDEV_ROOT, a folder relative to the repository root, when it is set.
enter_ddev_root() {
    [ -n "$DDEV_ROOT" ] || return 0
    cd "$SCRIPTS_DIR/../$DDEV_ROOT" 2>/dev/null || { echo "DDEV_ROOT is $DDEV_ROOT, but there is no such folder." >&2; exit 1; }
}

# The folder DDEV registered for this project. Reads DDEV's own project list (an internal file,
# in ~/.ddev or the XDG config folder); falls back to ddev list -j. Prints nothing when unknown.
registered_approot() {
    local name file root
    name=$(project_name)
    for file in "$HOME/.ddev/project_list.yaml" "${XDG_CONFIG_HOME:-$HOME/.config}/ddev/project_list.yaml"; do
        [ -f "$file" ] || continue
        root=$(awk -v name="$name:" '
            $1 == name && /^[^[:space:]]/ { found = 1; next }
            /^[^[:space:]]/ { found = 0 }
            found && $1 == "approot:" { sub(/^[[:space:]]*approot:[[:space:]]*/, ""); gsub(/^["\047]|["\047][[:space:]]*$/, ""); print; exit }
        ' "$file")
        [ -n "$root" ] && { echo "$root"; return 0; }
    done
    { ddev list -j 2>/dev/null </dev/null || true; } | tr '{' '\n' | { grep -F "\"name\":\"$name\"" || true; } |
        sed -n 's/.*"approot":"\([^"]*\)".*/\1/p' | head -n 1
}

# DDEV refuses to start a project from a path spelled with other capitals than the one it
# registered (Projects and projects on a case-insensitive disk). Move to the registered spelling.
enter_approot() {
    local root
    root=$(registered_approot)
    [ -n "$root" ] && [ "$root" != "$PWD" ] || return 0
    if [ "$(printf '%s' "$root" | tr '[:upper:]' '[:lower:]')" = "$(printf '%s' "$PWD" | tr '[:upper:]' '[:lower:]')" ]; then
        cd "$root"
    fi
}

# The project type from .ddev/config.yaml: laravel, php, wordpress and so on.
project_type() {
    sed -n "s/^type:[[:space:]]*[\"']\{0,1\}\([a-z0-9-]*\).*/\1/p" .ddev/config.yaml | head -n 1
}

# The DDEV project name: name in .ddev/config.yaml, else the folder name.
project_name() {
    local name
    name=$(sed -n "s/^name:[[:space:]]*[\"']\{0,1\}\([^\"']*\).*/\1/p" .ddev/config.yaml | head -n 1)
    echo "${name:-$(basename "$PWD")}"
}

# Stop for a project type the calling script has no section for.
not_covered() {
    echo "just $1 has no section for DDEV project type \"$(project_type)\": add one to scripts/$1." >&2
    exit 1
}

# True when the project's containers are running.
is_running() {
    ddev describe -j 2>/dev/null </dev/null | grep -q '"status_desc":"running"'
}

# Start the project only when it isn't running: ddev start rebuilds the containers every time.
ensure_started() {
    is_running || ddev start
}

# The project's services that exist but aren't running, one per line.
services_not_running() {
    docker ps -a --filter "label=com.docker.compose.project=ddev-$(project_name)" \
        --format '{{.Label "com.docker.compose.service"}} {{.State}}' 2>/dev/null | awk '$2 != "running" { print $1 }'
}

# True when the project has a service with this name (redis, for example).
has_service() {
    docker ps -a --filter "label=com.docker.compose.project=ddev-$(project_name)" \
        --filter "label=com.docker.compose.service=$1" --format x 2>/dev/null | grep -q x
}

# run_hook <recipe> before|after [args…]: run scripts/<recipe>.before, or scripts/<recipe>.local
# (the after hook), when the project has one. The hook gets the recipe's arguments and runs from
# the DDEV project's folder, with the settings, SCRIPTS_DIR and REPO_ROOT in its environment.
# Running the before step also arms scripts/<recipe>.always, which runs when the recipe ends,
# passed or failed, with the recipe's exit status as $1 and RECIPE_STATUS.
run_hook() {
    local recipe="$1" when="$2" hook
    shift 2
    case "$when" in
        before)
            HOOK_RECIPE="$recipe"
            HOOK_ARGS=("$@")
            trap 'recipe_exit $?' EXIT
            trap 'exit 130' INT
            trap 'exit 143' TERM
            hook="$SCRIPTS_DIR/$recipe.before" ;;
        after)  hook="$SCRIPTS_DIR/$recipe.local" ;;
        *) echo "run_hook: use before or after." >&2; exit 1 ;;
    esac
    [ -e "$hook" ] || return 0
    [ -x "$hook" ] || { echo "scripts/${hook##*/} isn't executable: run chmod +x scripts/${hook##*/}." >&2; exit 1; }
    echo "Running scripts/${hook##*/}"
    "$hook" "$@"
}

# run_remote <recipe> <args…>: hand a remote branch the profile doesn't cover (just clear <env>,
# just pull <env> db) to the project's scripts/<recipe>.remote, with every argument, from the
# repository root. It never returns when the hook exists: the recipe ends with the hook's exit
# status. Without a hook it returns, and the recipe says what isn't covered. Long environment
# names are refused first.
run_remote() {
    local recipe="$1" hook="$SCRIPTS_DIR/$1.remote"
    shift
    case "${1:-}" in
        production) echo "Unknown environment \"production\": did you mean prod?" >&2; exit 1 ;;
        staging) echo "Unknown environment \"staging\": did you mean stage?" >&2; exit 1 ;;
    esac
    [ -e "$hook" ] || return 0
    [ -x "$hook" ] || { echo "scripts/$recipe.remote isn't executable: run chmod +x scripts/$recipe.remote." >&2; exit 1; }
    cd "$REPO_ROOT"
    exec "$hook" "$@"
}

# Runs when a recipe that armed its hooks ends: the project's cleanup (RECIPE_CLEANUP), then
# scripts/<recipe>.always, then a Mutagen sync for recipes whose hooks change files the container
# reads (RECIPE_SYNC_AT_END). The recipe keeps its exit status unless a step here fails after
# the recipe passed.
recipe_exit() {
    local status="$1" hook
    trap - EXIT INT TERM
    if [ -n "${RECIPE_CLEANUP:-}" ]; then "$RECIPE_CLEANUP" || true; fi
    hook="$SCRIPTS_DIR/${HOOK_RECIPE:-none}.always"
    if [ -x "$hook" ]; then
        echo "Running scripts/${hook##*/}"
        RECIPE_STATUS="$status" "$hook" "$status" "${HOOK_ARGS[@]+"${HOOK_ARGS[@]}"}" || { [ "$status" -ne 0 ] || status=1; }
    fi
    if [ -n "${RECIPE_SYNC_AT_END:-}" ]; then
        mutagen_sync || { [ "$status" -ne 0 ] || status=1; }
    fi
    exit "$status"
}

# ---- Dependencies ------------------------------------------------------------------------------

# True when Composer pulls a package over SSH, so the container needs the host's keys.
needs_ssh() {
    grep -qsE '"url"[[:space:]]*:[[:space:]]*"(git@|ssh://)' composer.json composer.local.json
}

# The git@ and ssh:// repository URLs in composer.json and composer.local.json, one per line.
ssh_repositories() {
    grep -ohsE '"url"[[:space:]]*:[[:space:]]*"(git@|ssh://)[^"]*"' composer.json composer.local.json |
        sed 's/.*"\([^"]*\)"$/\1/' | sort -u
}

# Service names .env uses as hosts (*_HOST values without dots), one per line.
env_service_hosts() {
    [ -f .env ] || return 0
    sed -E 's/[[:space:]]+#.*$//' .env | sed -n 's/^[A-Z0-9_]*_HOST=["'"'"']\{0,1\}\([A-Za-z0-9_-]*\)["'"'"']\{0,1\}[[:space:]]*$/\1/p' |
        grep -vx localhost | sort -u
}

# Load the host's SSH keys into DDEV when Composer needs them and none is loaded.
ensure_ssh() {
    needs_ssh || return 0
    ddev exec ssh-add -l >/dev/null 2>&1 || ddev auth ssh
}

# The front end's package manager: packageManager in package.json, else the lock file.
front_manager() {
    [ -f package.json ] || return 1
    local pm
    pm=$(sed -n 's/.*"packageManager"[[:space:]]*:[[:space:]]*"\([a-z]*\)@.*/\1/p' package.json | head -n 1)
    if [ -z "$pm" ]; then
        if [ -f package-lock.json ]; then pm=npm
        elif [ -f pnpm-lock.yaml ]; then pm=pnpm
        elif [ -f yarn.lock ]; then pm=yarn
        else return 1
        fi
    fi
    echo "$pm"
}

# True when the project has a locked front end.
has_front() {
    front_manager >/dev/null
}

# How many front-end lock files the project has.
lock_count() {
    local n=0 f
    for f in package-lock.json pnpm-lock.yaml yarn.lock; do [ -f "$f" ] && n=$((n + 1)); done
    echo "$n"
}

# front_cmd install|outdated|upgrade|audit|run <script>: the command, for the project's manager.
front_cmd() {
    local pm berry=""
    pm=$(front_manager)
    [ "$pm" = yarn ] && [ -f .yarnrc.yml ] && berry=1
    case "$pm:$1" in
        npm:install)   echo "ddev exec npm ci" ;;
        pnpm:install)  echo "ddev exec pnpm install --frozen-lockfile" ;;
        yarn:install)  if [ -n "$berry" ]; then echo "ddev exec yarn install --immutable"; else echo "ddev exec yarn install --frozen-lockfile"; fi ;;
        *:outdated)    echo "ddev exec $pm outdated" ;;
        npm:upgrade|pnpm:upgrade) echo "ddev exec $pm update" ;;
        yarn:upgrade)  if [ -n "$berry" ]; then echo "Yarn 2 and later upgrade by name: run ddev exec yarn up <package>." >&2; return 1; fi
                       echo "ddev exec yarn upgrade" ;;
        yarn:audit)    if [ -n "$berry" ]; then echo "ddev exec yarn npm audit"; else echo "ddev exec yarn audit"; fi ;;
        *:audit)       echo "ddev exec $pm audit" ;;
        *:run)         echo "ddev exec $pm run $2" ;;
        *) echo "front_cmd: unknown action \"$1\" for $pm." >&2; return 1 ;;
    esac
}

# Run a front_cmd command.
run_front() {
    local cmd
    cmd=$(front_cmd "$@")
    $cmd
}

# ---- Laravel -----------------------------------------------------------------------------------

# Stop unless the Laravel app is set to local.
require_local_app() {
    grep -q '^APP_ENV=local' .env 2>/dev/null || { echo "APP_ENV in .env isn't local. Nothing changed." >&2; exit 1; }
}

# The DDEV daemons from web_extra_daemons in .ddev/config*.yaml, one "name<TAB>command" per line.
daemons() {
    awk '
        function value(s) { sub(/^[^:]*:[[:space:]]*/, "", s); gsub(/^["\047]|["\047][[:space:]]*$/, "", s); return s }
        function flush() { if (name != "") print name "\t" cmd; name = ""; cmd = "" }
        FNR == 1 { flush(); inblock = 0 }
        /^[[:space:]]*#/ || /^[[:space:]]*$/ { next }
        /^[^[:space:]-]/ { flush(); inblock = ($1 == "web_extra_daemons:"); next }
        !inblock { next }
        /^[[:space:]]*-/ { flush(); sub(/^[[:space:]]*-[[:space:]]*/, "") }
        /^[[:space:]]*name:/ { name = value($0) }
        /^[[:space:]]*command:/ { cmd = value($0) }
        END { flush() }
    ' .ddev/config*.yaml 2>/dev/null
}

# True when the project runs DDEV daemons.
has_daemons() {
    [ -n "$(daemons)" ]
}

# True when a daemon's name or command matches the pattern.
daemon_matches() {
    daemons | grep -qE "$1"
}

# True when a queue worker already runs as a DDEV daemon.
has_queue_daemon() {
    daemon_matches '(^(horizon|queue)\b|artisan[[:space:]]+(horizon([[:space:]]|$)|queue:(work|listen)))'
}

# True when Horizon runs as a DDEV daemon.
has_horizon_daemon() {
    daemon_matches '(^horizon\b|artisan[[:space:]]+horizon([[:space:]]|$))'
}

# True when the scheduler already runs as a DDEV daemon.
has_schedule_daemon() {
    daemon_matches '(^(schedule|scheduler)\b|artisan[[:space:]]+schedule:(work|run))'
}

# Restart the DDEV daemons so long-running workers load the new code. Horizon gets
# horizon:terminate, which lets running jobs finish before supervisord starts it again; every other
# daemon is restarted by name. A failure is reported and never stops the calling recipe.
restart_daemons() {
    local name cmd bad
    has_daemons || return 0
    while IFS=$'\t' read -r name cmd; do
        if printf '%s' "$cmd" | grep -qE 'artisan[[:space:]]+horizon([[:space:]]|$)'; then
            echo "Stopping Horizon after its running jobs; DDEV starts it again."
            ddev artisan horizon:terminate </dev/null || echo "Warning: horizon:terminate failed; restart the project with ddev restart." >&2
            # Start it when it wasn't running, so update never leaves Horizon stopped.
            ddev exec supervisorctl start "webextradaemons:$name" </dev/null >/dev/null 2>&1 || true
        else
            ddev exec supervisorctl restart "webextradaemons:$name" </dev/null || echo "Warning: the $name daemon didn't restart." >&2
        fi
    done < <(daemons)
    sleep 3
    bad=$(daemons_not_running | tr '\n' ' ')
    [ -z "$bad" ] || echo "Warning: daemons not running: $bad(see ddev exec supervisorctl status)." >&2
    return 0
}

# Daemons supervisord reports as anything but RUNNING or STARTING, one "name STATE" per line.
# supervisorctl status exits non-zero whenever a program isn't running: that is what's being
# asked here, so its exit status is ignored.
daemons_not_running() {
    { ddev exec supervisorctl status 2>/dev/null </dev/null || true; } |
        awk '/^webextradaemons:/ && $2 != "RUNNING" && $2 != "STARTING" { sub(/^webextradaemons:/, "", $1); print $1 " " $2 }'
}

# ---- Apps, packages and paths ---------------------------------------------------------------

# parse_only [args…]: takes --only <name> out of the arguments. Sets ONLY (empty when not given)
# and ARGS (the rest, as an array). The DDEV project itself is "main"; other names come from APPS
# and PACKAGES.
parse_only() {
    check_app_names
    ONLY=""
    ARGS=()
    while [ "$#" -gt 0 ]; do
        case "$1" in
            --only) [ -n "${2:-}" ] || { echo "--only needs a name: main, or one from APPS or PACKAGES." >&2; exit 1; }
                ONLY="$2"; shift 2 ;;
            --only=*) ONLY="${1#--only=}"; shift ;;
            *) ARGS+=("$1"); shift ;;
        esac
    done
    [ -z "$ONLY" ] || [ "$ONLY" = "main" ] || case " $APPS $PACKAGES " in *" $ONLY "*) ;; *)
        echo "Unknown name \"$ONLY\" for --only: use main, or one from APPS or PACKAGES in scripts/settings.env." >&2; exit 1 ;;
    esac
}

# wants <name>: true when the recipe should act on that name (no --only, or --only names it).
wants() {
    [ -z "$ONLY" ] || [ "$ONLY" = "$1" ]
}

# The settings value APP_<NAME>_<FIELD> for an app (dashes become underscores).
app_setting() {
    local key
    key="APP_$(settings_key "$1")_$2"
    printf '%s' "${!key:-}"
}

# A folder relative to the repository root, as a path relative to the DDEV project. Fails for a
# folder outside it.
ddev_relative() {
    local path="${1#./}"
    path="${path%/}"
    [ -n "$DDEV_ROOT" ] || { printf '%s' "${path:-.}"; return 0; }
    case "$path" in
        "${DDEV_ROOT%/}") printf '.' ;;
        "${DDEV_ROOT%/}"/*) printf '%s' "${path#"${DDEV_ROOT%/}"/}" ;;
        *) return 1 ;;
    esac
}

# check_app_names: every APPS name is lower case letters, digits and dashes, and no two map to
# the same settings key (legacy-edge and legacy_edge would both be APP_LEGACY_EDGE_…).
check_app_names() {
    local app keys=" " key
    for app in $APPS; do
        case "$app" in *[!a-z0-9-]*|-*|main) echo "App name \"$app\" in APPS: use lower case letters, digits and dashes, and not main." >&2; exit 1 ;; esac
        key=$(settings_key "$app")
        case "$keys" in *" $key "*) echo "Two apps in APPS map to the same settings key APP_${key}_…: rename one." >&2; exit 1 ;; esac
        keys="$keys$key "
    done
}

# run_app <name> <test|lint|format> [args…]: runs that app's command, from the repository root on
# the host (APP_<NAME>_RUNS=host) or from the DDEV project's root in DDEV (the default), with the
# arguments quoted onto it. An empty command means the app has none: skipped without a word.
# RUNS covers these local recipes only; an app's deploys live in the project's own scripts.
run_app() {
    local name="$1" kind="$2" cmd runs node have quoted=""
    shift 2
    cmd=$(app_setting "$name" "$(settings_key "$kind")")
    [ -n "$cmd" ] || return 0
    runs=$(app_setting "$name" RUNS)
    echo "== $name ($kind)"
    [ "$#" -eq 0 ] || quoted=" $(printf '%q ' "$@")"
    if [ "$runs" = "host" ]; then
        node=$(app_setting "$name" NODE)
        if [ -n "$node" ]; then
            have=$(node --version 2>/dev/null | sed 's/^v//; s/\..*//')
            [ -n "$have" ] && [ "$have" -ge "$node" ] || { echo "App $name needs Node $node or later on the host; it has ${have:-none}." >&2; return 1; }
        fi
        (cd "$REPO_ROOT" && bash -c "$cmd$quoted")
    else
        ddev exec "$cmd$quoted" </dev/null
    fi
}

# read_paths: sets PATHS (an array) from ARGS, as paths relative to the DDEV project. Exits on a
# path that doesn't exist or lies outside it.
read_paths() {
    local list line
    PATHS=()
    [ "${#ARGS[@]}" -gt 0 ] || return 0
    list=$(ddev_paths "${ARGS[@]}") || exit 1
    while IFS= read -r line; do PATHS+=("$line"); done <<< "$list"
}

# app_paths <app>: ARGS, which must lie inside the app's folder (APP_<NAME>_DIR, else its name),
# one per line, relative to where its commands run: the repository root on the host, the DDEV
# project's root in DDEV.
app_paths() {
    local dir path rel
    dir=$(app_setting "$1" DIR); dir="${dir:-$1}"; dir="${dir%/}"
    for path in "${ARGS[@]+"${ARGS[@]}"}"; do
        path="${path#./}"
        case "$path" in
            "$dir"|"$dir"/*) ;;
            *) echo "$path isn't inside app $1 ($dir)." >&2; return 1 ;;
        esac
        if [ "$(app_setting "$1" RUNS)" = "host" ]; then
            printf '%s\n' "$path"
        else
            rel=$(ddev_relative "$path") || { echo "$path is outside the DDEV project." >&2; return 1; }
            printf '%s\n' "$rel"
        fi
    done
}

# tool_version <command> [ddev]: the first version number (x.y or x.y.z) the command prints for
# --version (or -V), on the host or in DDEV.
tool_version() {
    local out
    if [ "${2:-}" = "ddev" ]; then
        out=$(ddev exec "$1 --version 2>&1 || $1 -V 2>&1" </dev/null 2>/dev/null || true)
    else
        out=$({ "$1" --version 2>&1 || "$1" -V 2>&1; } || true)
    fi
    printf '%s' "$out" | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?' | head -1
}

# version_at_least <have> <need>: true when have >= need, comparing dotted numbers.
version_at_least() {
    [ "$(printf '%s\n%s\n' "$2" "$1" | sort -t. -k1,1n -k2,2n -k3,3n | head -1)" = "$2" ]
}

# package_dir <entry>: a PACKAGES entry's folder relative to the DDEV project. Fails without a word
# when the folder or its composer.json is missing: it is absent on fresh clones and in CI.
package_dir() {
    [ -f "$REPO_ROOT/$1/composer.json" ] || return 1
    ddev_relative "$1" || { echo "Package $1 is outside the DDEV project: skipped." >&2; return 1; }
}

# The PACKAGES folders that exist, one per line, for the security code scan.
package_scan_dirs() {
    local pkg
    for pkg in $PACKAGES; do package_dir "$pkg" || true; echo; done | grep . || true
}

# True when a package's composer.json has that script (test, lint).
package_has_script() {
    grep -qE "\"$2\"[[:space:]]*:" "$1/composer.json" 2>/dev/null &&
        sed -n '/"scripts"[[:space:]]*:/,/^[[:space:]]*}/p' "$1/composer.json" | grep -qE "\"$2\"[[:space:]]*:"
}

# ddev_paths <path…>: paths relative to the repository root, as paths relative to the DDEV
# project, one per line. Fails for a path that doesn't exist or lies outside the DDEV project.
ddev_paths() {
    local path rel
    for path in "$@"; do
        [ -e "$REPO_ROOT/$path" ] || { echo "No such path: $path (paths are relative to the repository root)." >&2; return 1; }
        rel=$(ddev_relative "$path") || { echo "$path is outside the DDEV project." >&2; return 1; }
        printf '%s\n' "$rel"
    done
}

# ---- Mutagen -----------------------------------------------------------------------------------

# True when the project syncs its files with Mutagen.
uses_mutagen() {
    ddev describe -j 2>/dev/null </dev/null | grep -q '"mutagen_enabled":true'
}

# Finish syncing files between the host and the container, when Mutagen is on. A failed sync
# fails the calling recipe: tests, builds and formatting on out-of-step files mislead.
mutagen_sync() {
    uses_mutagen || return 0
    ddev mutagen sync </dev/null >/dev/null 2>&1 && return 0
    echo "ddev mutagen sync failed: the host and the container may be out of step (see ddev mutagen status)." >&2
    return 1
}

# The PHP requirements composer check-platform-reqs reports as not met, one per line, leaving out
# those in IGNORE_PLATFORM_REQS. Stops with an error when the check itself can't run.
platform_problems() {
    local out rc=0 unmet
    out=$(ddev exec composer check-platform-reqs --no-dev --no-ansi 2>/dev/null </dev/null) || rc=$?
    unmet=$(printf '%s\n' "$out" | awk '$NF == "missing" || $NF == "failed" { print $1 }')
    # A failed run that names no requirement means the check itself didn't run.
    [ "$rc" -eq 0 ] || [ -n "$unmet" ] || return 1
    printf '%s\n' "$unmet" | awk -v ignore=" $IGNORE_PLATFORM_REQS " 'NF && index(ignore, " " $1 " ") == 0'
}

# A value from the app's own configuration (app.env, queue.default), as Laravel resolves it.
app_config() {
    { ddev artisan config:show "$1" 2>/dev/null </dev/null || true; } | awk -v key="$1" '$1 == key { print $NF; exit }'
}

# True when config/horizon.php has a block for this environment, or a '*' block.
horizon_covers_env() {
    grep -qE "^[[:space:]]*['\"]($1|\*)['\"][[:space:]]*=>" config/horizon.php 2>/dev/null
}

# True when the installed Horizon has horizon:listen, which restarts Horizon on code changes.
horizon_can_listen() {
    [ -d node_modules/chokidar ] && grep -rqs "horizon:listen" vendor/laravel/horizon/src/Console
}

# True when Horizon runs the app's queues: installed, the queue connection is redis, and
# config/horizon.php has a block for the app's environment.
uses_horizon() {
    [ -d vendor/laravel/horizon ] && [ "$(app_config queue.default)" = "redis" ] &&
        horizon_covers_env "$(app_config app.env)"
}

# The app's queues as connection:queue pairs, one per line, and QUEUE_SOURCE saying where the
# list came from. With Horizon: its supervisors for the app's environment (or '*'), merged with
# its defaults. Otherwise DEV_QUEUES, where a bare name uses the app's default connection.
# Call it as: queue_pairs > file, or pairs=$(queue_pairs) with QUEUE_SOURCE read from queue_source.
queue_source() {
    if uses_horizon; then echo "Horizon's config for environment $(app_config app.env)"; else echo "DEV_QUEUES in scripts/settings.env"; fi
}
queue_pairs() {
    local default q
    if uses_horizon; then
        ddev exec 'php -r '"'"'require "vendor/autoload.php"; $app = require "bootstrap/app.php"; $app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
            $c = config("horizon"); $envs = $c["environments"] ?? []; $env = config("app.env");
            foreach ($envs[$env] ?? $envs["*"] ?? [] as $name => $s) {
                $m = array_merge($c["defaults"][$name] ?? [], $s);
                foreach ((array) ($m["queue"] ?? ["default"]) as $q) { echo ($m["connection"] ?? "redis"), ":", $q, "\n"; }
            }'"'" </dev/null 2>/dev/null | grep -E '^[A-Za-z0-9_.-]+:[A-Za-z0-9_.:-]+$' | awk '!seen[$0]++' | grep . ||
            echo "Couldn't read the queues from config/horizon.php (see php artisan horizon:list)." >&2
        return 0
    fi
    default=$(app_config queue.default)
    for q in $DEV_QUEUES; do
        case "$q" in *:*) echo "$q" ;; *) echo "$default:$q" ;; esac
    done
}

# Seed the database: SEED_COMMAND when set, else Laravel's database seeder.
seed_database() {
    if [ -n "$SEED_COMMAND" ]; then
        bash -c "$SEED_COMMAND"
    else
        ddev artisan db:seed --no-interaction
    fi
}

# Publish the front-end files of packages that ship them, so panels don't render unstyled after
# an upgrade: Filament's assets, and Horizon's when the project publishes them.
publish_package_assets() {
    [ "$PUBLISH_ASSETS" != "no" ] || return 0
    if [ -d vendor/filament/filament ]; then ddev artisan filament:assets; fi
    # Recent Horizon serves its assets without publishing and deprecates the command: guard it,
    # and never fail on it.
    if [ -d public/vendor/horizon ] && grep -rqs "horizon:publish" vendor/laravel/horizon/src/Console; then
        ddev artisan horizon:publish || echo "Warning: horizon:publish failed; Horizon's dashboard may use old assets." >&2
    fi
    return 0
}

# Whether the migrations table exists: prints yes or no. Fails when the database can't be
# reached, so a brief outage is never mistaken for a first run.
migrations_table_exists() {
    local out
    out=$(ddev artisan tinker --execute '$m = config("database.migrations"); $t = is_array($m) ? ($m["table"] ?? "migrations") : ($m ?: "migrations"); echo Illuminate\Support\Facades\Schema::hasTable($t) ? "yes" : "no";' 2>/dev/null </dev/null) || return 1
    case "$out" in
        *yes*) echo yes ;;
        *no*)  echo no ;;
        *) return 1 ;;
    esac
}

# ddev_error <output>: a failed DDEV command's error in a few plain lines, without the usage page
# and container commands DDEV adds: the database's own errors when there are any, else DDEV's
# "Error:" line up to its container command, else the last line.
ddev_error() {
    local plain lines
    plain=$(printf '%s\n' "$1" | sed -E 's/\x1b\[[0-9;]*m//g')
    lines=$(printf '%s\n' "$plain" | sed -E 's/^stderr: //' | grep -E '^(ERROR|FATAL|psql: error|mysql: |ERROR [0-9])' | awk '!seen[$0]++' | head -n 3)
    [ -n "$lines" ] || lines=$(printf '%s\n' "$plain" | grep -E '^Error:' | sed -E 's/: composeCmd failed.*//' | head -n 1)
    [ -n "$lines" ] || lines=$(printf '%s\n' "$plain" | grep . | tail -n 1)
    printf '%s\n' "$lines"
}

# Stop the DDEV daemons: Horizon after horizon:terminate, the rest by name. start_daemons undoes it.
stop_daemons() {
    local name cmd
    has_daemons || return 0
    while IFS=$'\t' read -r name cmd; do
        if printf '%s' "$cmd" | grep -qE 'artisan[[:space:]]+horizon([[:space:]]|$)'; then
            ddev artisan horizon:terminate </dev/null >/dev/null 2>&1 || true
        fi
        ddev exec supervisorctl stop "webextradaemons:$name" </dev/null >/dev/null 2>&1 || echo "Warning: the $name daemon didn't stop." >&2
    done < <(daemons)
    return 0
}

# Start every DDEV daemon again.
start_daemons() {
    has_daemons || return 0
    ddev exec supervisorctl start 'webextradaemons:*' </dev/null >/dev/null 2>&1 || echo "Warning: some daemons didn't start: see ddev exec supervisorctl status." >&2
    return 0
}

# The app's database driver (mysql, mariadb, pgsql, sqlite), as Laravel resolves it.
database_driver() {
    local connection
    connection=$(app_config database.default)
    app_config "database.connections.$connection.driver"
}

# Empty Redis: through the add-on's command when it is installed.
flush_redis() {
    if [ -f .ddev/commands/redis/redis-cli ]; then
        ddev redis-cli FLUSHALL
    else
        ddev exec -s redis redis-cli FLUSHALL
    fi
}

# The command that follows the app's own log. Laravel: Pail when installed, else the log file.
# Other types: the web container's log.
app_log_command() {
    if [ "$(project_type)" = "laravel" ]; then
        if [ -d vendor/laravel/pail ]; then
            echo "ddev artisan pail"
        else
            echo "ddev exec tail -n 20 -F storage/logs/laravel.log"
        fi
    elif [ "$(project_type)" = "craftcms" ]; then
        # Craft writes dated logs (web-<date>.log, console-<date>.log): follow the newest three,
        # as they are when the command starts. No logs yet: the web container's log.
        local files
        files=$(cd storage/logs 2>/dev/null && ls -t -- *.log 2>/dev/null | head -n 3 | sed 's|^|storage/logs/|' | tr '\n' ' ')
        if [ -n "$files" ]; then echo "ddev exec tail -n 20 -F $files"; else echo "ddev logs --follow --tail 20"; fi
    elif [ "$(project_type)" = "wordpress" ]; then
        local docroot
        docroot=$(wp_docroot)
        echo "ddev exec tail -n 20 -F ${docroot:+$docroot/}wp-content/debug.log"
    else
        echo "ddev logs --follow --tail 20"
    fi
}

# in_own_group <run_dir> <name> <command>: the command, changed so what it starts in the container
# (ddev exec, ddev artisan) runs in its own process group there, with the group's id saved as
# <run_dir>/<name>. Other commands come back unchanged. stop_groups <run_dir> ends those groups:
# stopping ddev exec on the host leaves the container's processes running.
in_own_group() {
    local run_dir="$1" name="$2" cmd="$3" inner=""
    case "$cmd" in
        "ddev exec "*)    inner="${cmd#ddev exec }" ;;
        "ddev artisan "*) inner="php artisan ${cmd#ddev artisan }" ;;
    esac
    if [ -z "$inner" ]; then echo "$cmd"; return 0; fi
    echo "ddev exec \"mkdir -p $run_dir && setsid -w bash -c 'echo \\\$\\\$ > $run_dir/$name; exec $inner'\""
}

stop_groups() {
    ddev exec "for f in $1/*; do [ -f \"\$f\" ] && kill -TERM -- -\"\$(cat \"\$f\")\" 2>/dev/null || true; done; rm -rf $1; true" >/dev/null 2>&1 </dev/null || true
}

# Link public/storage, replacing a stale link. Relative when symfony/filesystem is installed.
link_storage() {
    if [ -d vendor/symfony/filesystem ]; then
        ddev artisan storage:link --relative --force
    else
        ddev artisan storage:link --force
    fi
}

# ---- WordPress ---------------------------------------------------------------------------------

# The docroot from .ddev/config.yaml, where WordPress lives ("" means the project folder).
wp_docroot() {
    sed -n "s/^docroot:[[:space:]]*[\"']\{0,1\}\([^\"']*\).*/\1/p" .ddev/config.yaml | head -n 1
}

# The plugin's main file: a top-level PHP file with a "Plugin Name:" header. Empty for a site.
wp_main_file() {
    local f
    for f in *.php; do
        [ -f "$f" ] && head -n 30 "$f" | grep -qE '^[[:space:]*#@/]*Plugin Name:' && { echo "$f"; return 0; }
    done
    return 0
}

# plugin (the repository is a plugin, developed in a local site in the docroot) or site.
wp_layout() {
    [ -n "$(wp_main_file)" ] && echo plugin || echo site
}

# The plugin's folder name under wp-content/plugins: WP_PLUGIN_SLUG, else the project folder's name.
wp_plugin_slug() {
    echo "${WP_PLUGIN_SLUG:-$(basename "$PWD")}"
}

# A header value from the plugin's main file (Version, Requires PHP).
wp_header() {
    local main
    main=$(wp_main_file)
    [ -n "$main" ] || return 0
    head -n 30 "$main" | sed -n "s/^[[:space:]*#@/]*$1:[[:space:]]*\(.*\)$/\1/p" | head -n 1 | tr -d '\r' | sed 's/[[:space:]]*$//'
}

# Plugin layout: link the repository into the local site's plugins folder, unless something is
# there already (a project may mount it instead). The link is relative, so it works in the
# container and on the host.
wp_link_plugin() {
    [ "$(wp_layout)" = "plugin" ] || return 0
    local docroot plugins target
    docroot=$(wp_docroot)
    [ -n "$docroot" ] || { echo "A plugin repository needs WordPress in its own docroot (docroot: wordpress in .ddev/config.yaml)." >&2; return 1; }
    plugins="$docroot/wp-content/plugins"
    mkdir -p "$plugins"
    [ -e "$plugins/$(wp_plugin_slug)" ] || [ -L "$plugins/$(wp_plugin_slug)" ] && return 0
    target=$(printf '%s' "$plugins" | sed 's|[^/][^/]*|..|g')
    ln -s "$target" "$plugins/$(wp_plugin_slug)"
    echo "Linked the plugin into $plugins/$(wp_plugin_slug)"
}

# Download WordPress when the docroot has no core files yet.
wp_ensure_core() {
    local docroot
    docroot=$(wp_docroot)
    [ -f "${docroot:-.}/wp-includes/version.php" ] && return 0
    ddev wp core download --skip-content
}

# Install the local site with the demo admin, then activate the plugins. The password goes in on
# standard input (WP-CLI's --prompt), never on a command line, which ps shows. --quiet, because
# --prompt prints the whole command back, password included; errors still show.
wp_install() {
    local url
    url=$(ddev exec 'printf %s "$DDEV_PRIMARY_URL"' </dev/null)
    printf '%s\n' "$WP_ADMIN_PASSWORD" | ddev wp core install --url="$url" \
        --title="$WP_TITLE" --admin_user="$WP_ADMIN_USER" --prompt=admin_password \
        --admin_email="$WP_ADMIN_EMAIL" --skip-email --quiet
    echo "Installed WordPress at $url."
}

# Activate the repository's plugin (plugin layout) and WP_PLUGINS, installing those from the
# plugin directory when missing.
wp_activate_plugins() {
    local plugin
    if [ "$(wp_layout)" = "plugin" ]; then ddev wp plugin activate "$(wp_plugin_slug)"; fi
    for plugin in $WP_PLUGINS; do
        ddev wp plugin is-installed "$plugin" 2>/dev/null || ddev wp plugin install "$plugin"
        ddev wp plugin activate "$plugin"
    done
    return 0
}

# PHPUnit with the WordPress test library, as scaffolded by wp scaffold plugin-tests: create the
# test database and install the library in the container when missing, then run PHPUnit.
wp_run_tests() {
    if [ -f bin/install-wp-tests.sh ] && ! ddev exec test -f /tmp/wordpress-tests-lib/includes/functions.php </dev/null; then
        ddev exec command -v svn >/dev/null 2>&1 </dev/null || {
            echo "The WordPress test library installer needs svn in the web container: add webimage_extra_packages: [subversion] to .ddev/config.yaml, then ddev restart." >&2
            return 1
        }
        ddev exec "mysql -uroot -proot -hdb -e 'CREATE DATABASE IF NOT EXISTS \`$WP_TESTS_DB\`'" </dev/null
        ddev exec bash bin/install-wp-tests.sh "$WP_TESTS_DB" root root db latest true </dev/null
    fi
    ddev exec vendor/bin/phpunit "$@"
}

# phpcs and phpcbf use the project's ruleset (phpcs.xml.dist and the like); without one, the
# WordPress standard over the project. DDEV's own folder is always left out, and so are the local
# site and release packages in a plugin repository; --ignore adds to the ruleset's own patterns.
wp_phpcs_args() {
    local f docroot skip=".ddev/*"
    docroot=$(wp_docroot)
    [ "$(wp_layout)" = "plugin" ] && skip="$skip,${docroot:+$docroot/*,}releases/*"
    for f in .phpcs.xml phpcs.xml .phpcs.xml.dist phpcs.xml.dist; do
        [ -f "$f" ] && { [ -n "$skip" ] && echo "--ignore=$skip"; return 0; }
    done
    echo "--standard=WordPress --extensions=php --ignore=vendor/*,node_modules/*${skip:+,$skip} ."
}

# ---- Craft CMS ---------------------------------------------------------------------------------

# The settings template: ENV_TEMPLATE, else Craft's own .env.example.dev.
craft_env_template() {
    if [ -f "$ENV_TEMPLATE" ]; then echo "$ENV_TEMPLATE"; elif [ -f .env.example.dev ]; then echo .env.example.dev; fi
    return 0
}

craft_installed() {
    ddev craft install/check >/dev/null 2>&1 </dev/null
}

# Install Craft with the demo admin. With a project config in config/project, the install
# applies it. The password goes in on standard input and reaches Craft's installer through the
# environment, never on a command line, which ps shows.
craft_install() {
    local url args
    url=$(ddev exec 'printf %s "$DDEV_PRIMARY_URL"' </dev/null)
    args=$(printf '%q ' --interactive=0 --username="$CRAFT_ADMIN_USER" --email="$CRAFT_ADMIN_EMAIL" \
        --site-name="$CRAFT_SITE_NAME" --site-url="$url" --language=en)
    printf '%s\n' "$CRAFT_ADMIN_PASSWORD" | ddev exec 'IFS= read -r CRAFT_INSTALL_PASSWORD; export CRAFT_INSTALL_PASSWORD
        php -r '"'"'$_SERVER["argv"] = array_merge(["craft", "install/craft", "--password=" . getenv("CRAFT_INSTALL_PASSWORD")], array_slice($argv, 1));
            $_SERVER["argc"] = count($_SERVER["argv"]); require "bootstrap.php";
            $app = require CRAFT_VENDOR_PATH . "/craftcms/cms/bootstrap/console.php"; exit($app->run());'"'"' -- '"$args"
}

# "<database host> <environment>" as Craft itself sees them (config/db.php can override the
# environment's settings). Empty when Craft can't start.
craft_db_and_env() {
    ddev exec 'php -r '"'"'require "bootstrap.php"; $app = require CRAFT_VENDOR_PATH . "/craftcms/cms/bootstrap/console.php";
        preg_match("/host=([^;]+)/", $app->getDb()->dsn, $m); echo ($m[1] ?? "-"), " ", ($app->env ?: "-");'"'" 2>/dev/null </dev/null || true
}

# ---- Tests -------------------------------------------------------------------------------------

# Stop with a clear message when the Laravel tests name a database (DB_DATABASE in phpunit.xml or
# phpunit.xml.dist) on MySQL, MariaDB or PostgreSQL that doesn't exist in DDEV's database.
# SQLite and an unset database are left to the tests.
check_test_database() {
    local file conn name list
    for file in phpunit.xml phpunit.xml.dist; do [ -f "$file" ] && break; done
    [ -f "$file" ] || return 0
    conn=$(sed -n 's/.*name="DB_CONNECTION"[^>]*value="\([^"]*\)".*/\1/p' "$file" | head -1)
    name=$(sed -n 's/.*name="DB_DATABASE"[^>]*value="\([^"]*\)".*/\1/p' "$file" | head -1)
    [ -n "$name" ] && [ "$name" != ":memory:" ] || return 0
    case "$conn" in
        mysql|mariadb) list=$(ddev mysql -N -e 'SHOW DATABASES' </dev/null 2>/dev/null) || return 0 ;;
        pgsql) list=$(ddev exec -s db "psql -U db -d db -Atc 'SELECT datname FROM pg_database'" </dev/null 2>/dev/null) || return 0 ;;
        *) return 0 ;;
    esac
    printf '%s\n' "$list" | grep -qxF "$name" && return 0
    echo "The tests use database $name ($file), which doesn't exist in DDEV's database: create it, for example with a test.before hook." >&2
    exit 1
}
