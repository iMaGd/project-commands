#!/usr/bin/env bash
# Helpers for the DDEV profile. Source it from a script that has changed into the project root.

# Stop unless this is a DDEV project.
require_project() {
    [ -f .ddev/config.yaml ] || { echo "No .ddev/config.yaml here: run ddev config first." >&2; exit 1; }
}

# The project type from .ddev/config.yaml: laravel, php, wordpress and so on.
project_type() {
    sed -n "s/^type:[[:space:]]*[\"']\{0,1\}\([a-z0-9-]*\).*/\1/p" .ddev/config.yaml | head -n 1
}

# Stop for a project type the calling script has no section for.
not_covered() {
    echo "just $1 has no section for DDEV project type \"$(project_type)\": add one to scripts/$1." >&2
    exit 1
}

# True when the project has a locked front end.
has_front() {
    [ -f package-lock.json ]
}

# Stop unless the Laravel app is set to local.
require_local_app() {
    grep -q '^APP_ENV=local' .env 2>/dev/null || { echo "APP_ENV in .env isn't local. Nothing changed." >&2; exit 1; }
}

# True when the project's containers are running.
is_running() {
    ddev describe -j 2>/dev/null | grep -q '"status_desc":"running"'
}

# Start the project only when it isn't running: ddev start rebuilds the containers every time.
ensure_started() {
    is_running || ddev start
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
    else
        echo "ddev logs --follow --tail 20"
    fi
}
