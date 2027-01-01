#!/usr/bin/env bash
# Typed confirmation for commands that change something remote (SPEC.md, "Recipes that change
# something remote"). Source it, then call:
#
#   confirm_target <target> "<what changes>"
#
# Source lib/settings.sh first, so the CI_ENV_<TARGET> mappings are read.
#
# - CI passes without asking only when all of these hold: CI=true, no terminal, the CI system's
#   own variable is set, the CI job's environment is <target> (or the name CI_ENV_<TARGET> maps
#   it to in scripts/settings.env), and HEAD is the commit CI is building. GitLab CI and GitHub Actions are known; on GitHub Actions the job sets
#   CI_ENVIRONMENT_NAME to its environment's name. Debug tracing (which prints variables) stops.
#   When only some of these hold, it says which failed and asks as below.
# - CONFIRM=<target> passes only when it names that exact target; any other value stops.
#   Set it for one command, never export it.
# - In a terminal it asks for the target's name to be typed.
# - Without a terminal and without CONFIRM it stops.
#
# CI variables only skip the question. A script never uses them to skip its own checks.

# Prints why CI can't pass without asking, or nothing when it can. Fails on debug tracing.
ci_refusal() {
    local target="$1" env_name="" commit="" head ci_key ci_name

    if [ "${GITLAB_CI:-}" = "true" ]; then
        if [ "${CI_DEBUG_TRACE:-}" = "true" ] || [ "${CI_DEBUG_SERVICES:-}" = "true" ]; then
            echo "Debug tracing is on (CI_DEBUG_TRACE or CI_DEBUG_SERVICES), which prints variables. Nothing changed." >&2
            exit 1
        fi
        env_name="${CI_ENVIRONMENT_NAME:-}"
        commit="${CI_COMMIT_SHA:-}"
    elif [ "${GITHUB_ACTIONS:-}" = "true" ]; then
        if [ "${RUNNER_DEBUG:-}" = "1" ] || [ "${ACTIONS_STEP_DEBUG:-}" = "true" ]; then
            echo "Debug logging is on (RUNNER_DEBUG or ACTIONS_STEP_DEBUG). Nothing changed." >&2
            exit 1
        fi
        env_name="${CI_ENVIRONMENT_NAME:-}"
        commit="${GITHUB_SHA:-}"
    else
        echo "CI=true, but no known CI system's own variable is set"
        return 0
    fi

    if [ -t 0 ]; then
        echo "CI=true, but this runs in a terminal"
        return 0
    fi
    ci_key="CI_ENV_$(printf '%s' "$target" | tr 'a-z-' 'A-Z_')"
    ci_name="${!ci_key:-$target}"
    if [ "$env_name" != "$ci_name" ]; then
        echo "the CI job's environment is \"${env_name:-none}\", not $ci_name"
        return 0
    fi
    head="$(git rev-parse HEAD 2>/dev/null || true)"
    if [ -z "$commit" ] || [ "$head" != "$commit" ]; then
        echo "HEAD isn't the commit CI is building"
        return 0
    fi
}

confirm_target() {
    local target="$1" what="$2" typed reason

    if [ "${CI:-}" = "true" ]; then
        reason="$(ci_refusal "$target")" || exit 1
        if [ -z "$reason" ]; then
            echo "Confirmed by CI for $target." >&2
            return 0
        fi
        echo "Not passing without asking: $reason." >&2
    fi

    echo "This changes $what." >&2

    if [ -n "${CONFIRM:-}" ]; then
        if [ "$CONFIRM" = "$target" ]; then
            echo "Confirmed with CONFIRM=$target." >&2
            return 0
        fi
        echo "CONFIRM names \"$CONFIRM\", not $target. Nothing changed." >&2
        exit 1
    fi

    if [ -t 0 ]; then
        read -r -p "Type $target to go on: " typed || true
        if [ "$typed" = "$target" ]; then
            return 0
        fi
        echo "That isn't $target. Nothing changed." >&2
        exit 1
    fi

    echo "$target asks for its name to be typed: run this in a terminal, or set CONFIRM=$target for this one command. Nothing changed." >&2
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
