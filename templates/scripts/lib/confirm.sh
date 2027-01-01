#!/usr/bin/env bash
# Typed confirmation for commands that change something remote (SPEC.md, "Recipes that change
# something remote"). Source it, then call:
#
#   confirm_target <target> "<what changes>"
#
# - In CI (CI=true) it passes: protected branches guard production there.
# - CONFIRM=<target> passes only when it names that exact target; any other value stops.
# - In a terminal it asks for the target's name to be typed.
# - Without a terminal and without CONFIRM it stops.

confirm_target() {
    local target="$1" what="$2" typed

    if [ "${CI:-}" = "true" ]; then
        return 0
    fi

    echo "This changes $what." >&2

    if [ -n "${CONFIRM:-}" ]; then
        if [ "$CONFIRM" = "$target" ]; then
            return 0
        fi
        echo "CONFIRM names \"$CONFIRM\", not $target. Nothing changed." >&2
        exit 1
    fi

    if [ -t 0 ]; then
        read -r -p "Type $target to go on: " typed
        if [ "$typed" = "$target" ]; then
            return 0
        fi
        echo "That isn't $target. Nothing changed." >&2
        exit 1
    fi

    echo "$target asks for its name to be typed: run this in a terminal, or set CONFIRM=$target. Nothing changed." >&2
    exit 1
}

# Refuse long environment names instead of accepting them as aliases (SPEC.md, rule 6).
check_env_name() {
    case "$1" in
        stage|preprod|prod) return 0 ;;
        production) echo "Unknown environment \"production\": did you mean prod?" >&2 ;;
        staging) echo "Unknown environment \"staging\": did you mean stage?" >&2 ;;
        *) echo "Unknown environment \"$1\": use stage, preprod or prod." >&2 ;;
    esac
    exit 1
}
