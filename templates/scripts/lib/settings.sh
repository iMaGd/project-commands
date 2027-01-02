#!/usr/bin/env bash
# Settings (SPEC.md, "Settings and environments"). Source it from a script in scripts/:
#
#   source "$(dirname "$0")/lib/settings.sh"
#
# It reads scripts/settings.env, then scripts/settings.local.env, one KEY=value per line. The
# local file wins over the committed one, and a variable already set in the environment wins over
# both. Then it offers:
#
#   tool_env <env> [group]    The tool's own name for a spec environment: TOOL_ENV_<GROUP>_<ENV>
#                             when set, else TOOL_ENV_<ENV>. "-" prints nothing: the tool's own
#                             default environment, asked for on purpose.
#   check_infra_target <t>    Refuse an infra target settings don't list or with no module folder.
#   settings_host_values      Print the settings whose value looks like an IP address or host name.

SETTINGS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Keys the files have set, so a later line or file can replace them. A key set in the
# environment before the files were read is never replaced.
SETTINGS_FROM_FILES=" "

read_settings_file() {
    local file="$1" line key value
    [ -f "$file" ] || return 0
    while IFS= read -r line || [ -n "$line" ]; do
        case "$line" in ''|'#'*) continue ;; esac
        key="${line%%=*}"
        value="${line#*=}"
        # Quotes that wrap the whole value are dropped; quotes inside it are kept.
        case "$value" in \"*\") value="${value#\"}"; value="${value%\"}" ;; esac
        case "$key" in *[!A-Z0-9_]*|'') echo "${file#"$SETTINGS_DIR/"}: can't read \"$line\"." >&2; exit 1 ;; esac
        case "$SETTINGS_FROM_FILES" in
            *" $key "*) ;;
            *) [ -z "${!key+x}" ] || continue; SETTINGS_FROM_FILES="$SETTINGS_FROM_FILES$key " ;;
        esac
        export "$key=$value"
    done < "$file"
}

# The committed file, then the local one: the last value read wins.
load_settings() {
    read_settings_file "$SETTINGS_DIR/settings.env"
    read_settings_file "$SETTINGS_DIR/settings.local.env"
}
load_settings

# The settings key for a name: upper case, dashes as underscores (preprod -> PREPROD).
settings_key() {
    printf '%s' "$1" | tr 'a-z-' 'A-Z_'
}

# tool_env <env> [group]: prints the tool's own name for that environment. TOOL_ENV_<GROUP>_<ENV>
# (TOOL_ENV_EDGE_PROD) wins over TOOL_ENV_<ENV> for that group. The value "-" means the tool's own
# default environment (a command line run with no --env) and prints nothing, so pass the flag only
# when there is a name:
#
#   name=$(tool_env prod edge)
#   some-tool deploy ${name:+--env "$name"}
#
# A missing or empty mapping refuses: never fall back to the tool's default by accident, since for
# some tools it is production.
tool_env() {
    local key group_key="" value
    key="TOOL_ENV_$(settings_key "$1")"
    [ -z "${2:-}" ] || group_key="TOOL_ENV_$(settings_key "$2")_$(settings_key "$1")"
    if [ -n "$group_key" ] && [ -n "${!group_key:-}" ]; then
        value="${!group_key}"
    elif [ -n "${!key:-}" ]; then
        value="${!key}"
    else
        echo "No ${group_key:+$group_key or }$key in scripts/settings.env: map $1 to the tool's own environment name, or to - for the tool's default. Nothing changed." >&2
        exit 1
    fi
    [ "$value" = "-" ] || printf '%s\n' "$value"
}

# check_infra_target <target>: the target must be an environment in ENVIRONMENTS or a free name in
# INFRA_TARGETS, and have its module folder in INFRA_DIR.
check_infra_target() {
    local target="$1" listed=""
    case " ${ENVIRONMENTS:-} ${INFRA_TARGETS:-} " in *" $target "*) listed=1 ;; esac
    if [ -z "$listed" ]; then
        echo "Unknown infra target \"$target\": list it in ENVIRONMENTS or INFRA_TARGETS in scripts/settings.env. Nothing changed." >&2
        exit 1
    fi
    if [ ! -d "${INFRA_DIR:-infra}/$target" ]; then
        echo "No module folder ${INFRA_DIR:-infra}/$target for infra target \"$target\". Nothing changed." >&2
        exit 1
    fi
}

# settings_host_values: prints "KEY" for every setting in the committed and local files whose value
# looks like an IPv4 or IPv6 address, a URL or user@host, or a dotted host name. File names with a
# common extension (.env.example, composer.lock) and reserved or local-only domains (example.com,
# *.test, *.ddev.site) don't count. Never prints the values.
settings_host_values() {
    local file line key value last word
    # A subshell, so turning globbing off for the word split doesn't reach the caller.
    (set -f
    for file in "$SETTINGS_DIR/settings.env" "$SETTINGS_DIR/settings.local.env"; do
        [ -f "$file" ] || continue
        while IFS= read -r line || [ -n "$line" ]; do
            case "$line" in ''|'#'*) continue ;; esac
            key="${line%%=*}"
            value="${line#*=}"
            case "$value" in \"*\") value="${value#\"}"; value="${value%\"}" ;; esac
            [ -n "$value" ] || continue
            if printf '%s' "$value" | grep -qE '(^|[^0-9.])([0-9]{1,3}\.){3}[0-9]{1,3}([^0-9.]|$)|[0-9a-fA-F]{1,4}::?[0-9a-fA-F]{1,4}:'; then
                printf '%s\n' "$key"
                continue
            fi
            # Reserved and local-only domains never name a real host: example.com, *.test,
            # *.localhost, *.invalid, *.local, *.ddev.site.
            value=$(printf '%s' "$value" | sed -E 's/([A-Za-z0-9-]+\.)*(example\.(com|org|net)|[A-Za-z0-9-]+\.(test|localhost|invalid|local)|ddev\.site)([^A-Za-z0-9.-]|$)/\5/g')
            if printf '%s' "$value" | grep -qE '[a-z][a-z0-9+.-]*://[^/[:space:]]|[A-Za-z0-9._-]+@[A-Za-z0-9-]+\.'; then
                printf '%s\n' "$key"
                continue
            fi
            # Dotted names: every word of the value that is name.name(.name) with a last label of
            # letters that isn't a file extension.
            for word in $value; do
                printf '%s' "$word" | grep -qE '^([A-Za-z0-9-]+\.)+[A-Za-z]{2,}$' || continue
                last="${word##*.}"
                case "$(printf '%s' "$last" | tr 'A-Z' 'a-z')" in
                    env|example|dist|json|tsv|csv|txt|lock|yaml|yml|xml|php|sh|md|zip|gz|tar|neon|js|mjs|ts|css|scss|sql|log|conf|ini|local|hcl|tf|tfvars|html|twig|vue|py|rb|go|toml|key|pem) continue ;;
                esac
                printf '%s\n' "$key"
                break
            done
        done < "$file"
    done) | sort -u
}
