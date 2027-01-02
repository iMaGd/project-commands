#!/usr/bin/env bash
# Start a protected GitLab CI deploy from the laptop (SPEC.md, "Deploy recipes", "Through CI").
# Source it from a script in scripts/, then:
#
#   gitlab_pipeline <sha> [ref]      Print the newest pipeline id for that commit, on that branch
#                                    or tag when given (never a tag's or merge request's pipeline
#                                    for a branch deploy); refuse when none.
#   gitlab_jobs <pipeline>           Print each job, the newest try of each, one per line:
#                                    id, name, stage, status, allow_failure, tab-separated.
#   gitlab_wait_earlier <pipeline>   Wait while jobs run, then refuse unless every job that ran
#                                    passed (jobs allowed to fail don't count). Manual jobs and
#                                    later stages that haven't started are left alone. It can't
#                                    tell that a check is missing: use gitlab_require_jobs too.
#   gitlab_require_jobs <pipeline> <name…>  Refuse unless each named job exists and passed.
#   gitlab_refuse_jobs <pipeline> <name…>   Refuse when any named job ran (a job that skips
#                                    the checks, for example).
#   gitlab_job <pipeline> <name>     Print the id of the job with that name; refuse when none.
#   gitlab_play <job>                Start a manual job.
#   gitlab_follow <job>              Print the job's log as it grows, until it ends; fail unless
#                                    it passed. Ctrl-C stops following, never the job.
#   gitlab_web_url <pipeline|job> <id>  Print the page for a pipeline or a job.
#   gitlab_deployments <environment> [n]  Read-only: the last n (10) deployments to that GitLab
#                                    environment, newest first: id, status, commit, ref, time.
#                                    For just deploy <env> releases.
#
# The token is a secret: GITLAB_TOKEN from the environment or a credential store, never from
# settings. It needs the api scope, and the person needs the right to run the protected job.
# The server and project come from the origin remote (https or SSH). GITLAB_URL and
# GITLAB_PROJECT (the project's path, group/name) in the environment override them.
# Needs curl 7.55 or later and jq on the machine.

gitlab_require() {
    local tool
    for tool in curl jq; do
        command -v "$tool" >/dev/null || { echo "$tool isn't installed: lib/gitlab.sh needs curl and jq." >&2; exit 1; }
    done
    [ -n "${GITLAB_TOKEN:-}" ] || { echo "GITLAB_TOKEN isn't set: export a token with the api scope from your credential store. Nothing changed." >&2; exit 1; }
    if [ -z "${GITLAB_URL:-}" ] || [ -z "${GITLAB_PROJECT:-}" ]; then
        local remote host path
        remote=$(git remote get-url origin 2>/dev/null) || { echo "No origin remote: set GITLAB_URL and GITLAB_PROJECT. Nothing changed." >&2; exit 1; }
        case "$remote" in
            https://*|http://*)
                host="${remote#*://}"; host="${host#*@}"; path="${host#*/}"; host="${host%%/*}" ;;
            ssh://*)
                host="${remote#ssh://}"; host="${host#*@}"; path="${host#*/}"; host="${host%%/*}"; host="${host%%:*}" ;;
            *@*:*)
                host="${remote#*@}"; path="${host#*:}"; host="${host%%:*}" ;;
            *:*)
                # An SSH alias from ~/.ssh/config: the path is there, the web address isn't.
                path="${remote#*:}"
                [ -n "${GITLAB_URL:-}" ] || { echo "The origin remote names an SSH alias, not the server: set GITLAB_URL (https://…) in the environment. Nothing changed." >&2; exit 1; } ;;
            *) echo "Can't read the server from the origin remote: set GITLAB_URL and GITLAB_PROJECT. Nothing changed." >&2; exit 1 ;;
        esac
        # user@alias:path can't be told from user@server:path: set GITLAB_URL for an alias.
        : "${GITLAB_URL:=https://$host}"
        : "${GITLAB_PROJECT:=${path%.git}}"
    fi
    GITLAB_URL="${GITLAB_URL%/}"
}

# gitlab_api <method> <path> [curl args…]: the API answer on stdout; fails with GitLab's message.
gitlab_api() {
    local method="$1" path="$2" project body status
    shift 2
    project=$(printf '%s' "$GITLAB_PROJECT" | jq -sRr @uri)
    # The token goes in through a file descriptor, never curl's arguments, which ps shows to any
    # local user. -H @file needs curl 7.55 or later.
    body=$(curl -sS -X "$method" -w '\n%{http_code}' -H @<(printf 'PRIVATE-TOKEN: %s\n' "$GITLAB_TOKEN") \
        "$GITLAB_URL/api/v4/projects/$project$path" "$@") || { echo "Can't reach $GITLAB_URL." >&2; return 1; }
    status="${body##*$'\n'}"
    body="${body%$'\n'*}"
    case "$status" in
        2*) printf '%s\n' "$body" ;;
        *)
            echo "GitLab answered $status for $method $path: $(printf '%s' "$body" | jq -r '.message // .error // . | tostring' 2>/dev/null | head -c 300)" >&2
            return 1 ;;
    esac
}

gitlab_pipeline() {
    local id ref="" out
    [ -z "${2:-}" ] || ref="&ref=$(printf '%s' "$2" | jq -sRr @uri)"
    out=$(gitlab_api GET "/pipelines?sha=$1$ref&order_by=id&sort=desc&per_page=1") || exit 1
    id=$(printf '%s' "$out" | jq -r '.[0].id // empty')
    [ -n "$id" ] || { echo "No pipeline for ${1:0:12}${2:+ on $2}: push it and let CI start one. Nothing changed." >&2; exit 1; }
    printf '%s\n' "$id"
}

# Every job of the pipeline, the newest try of each: id, name, stage, status, allow_failure.
gitlab_jobs() {
    local page=1 out
    while :; do
        out=$(gitlab_api GET "/pipelines/$1/jobs?per_page=100&page=$page") || exit 1
        printf '%s' "$out" | jq -r '.[] | [.id, .name, .stage, .status, .allow_failure] | @tsv'
        [ "$(printf '%s' "$out" | jq length)" -eq 100 ] || break
        page=$((page + 1))
    done
}

gitlab_wait_earlier() {
    local pipeline="$1" jobs busy bad said=""
    while :; do
        jobs=$(gitlab_jobs "$pipeline")
        # Jobs waiting for a stage before them show as created: they start once that stage passes.
        busy=$(printf '%s\n' "$jobs" | awk -F'\t' '$4 ~ /^(running|pending|preparing|waiting_for_resource)$/' | grep -c . || true)
        [ "$busy" -eq 0 ] && break
        [ -n "$said" ] || { echo "Waiting for $busy running job(s) in pipeline $pipeline…" >&2; said=1; }
        sleep 10
    done
    bad=$(printf '%s\n' "$jobs" | awk -F'\t' '$4 ~ /^(failed|canceled)$/ && $5 != "true" { print "  " $2 " (" $3 "): " $4 }')
    if [ -n "$bad" ]; then
        echo "Pipeline $pipeline has jobs that didn't pass. Nothing changed:" >&2
        printf '%s\n' "$bad" >&2
        exit 1
    fi
}

gitlab_require_jobs() {
    local pipeline="$1" jobs name rows missing=""
    shift
    jobs=$(gitlab_jobs "$pipeline")
    for name in "$@"; do
        rows=$(printf '%s\n' "$jobs" | awk -F'\t' -v name="$name" '$2 == name { print $4 }')
        if [ -z "$rows" ]; then
            missing="$missing  $name: not in the pipeline"$'\n'
        elif printf '%s\n' "$rows" | grep -qv '^success$'; then
            missing="$missing  $name: $(printf '%s\n' "$rows" | grep -v '^success$' | head -n 1)"$'\n'
        fi
    done
    if [ -n "$missing" ]; then
        printf 'Pipeline %s lacks jobs that must pass. Nothing changed:\n%s' "$pipeline" "$missing" >&2
        exit 1
    fi
}

gitlab_refuse_jobs() {
    local pipeline="$1" jobs name ran=""
    shift
    jobs=$(gitlab_jobs "$pipeline")
    for name in "$@"; do
        ran="$ran$(printf '%s\n' "$jobs" | awk -F'\t' -v name="$name" '$2 == name && $4 !~ /^(created|manual|skipped|scheduled)$/ { print "  " $2 ": " $4 }')"
    done
    if [ -n "$ran" ]; then
        printf 'Pipeline %s ran jobs that rule out a deploy. Nothing changed:\n%s\n' "$pipeline" "$ran" >&2
        exit 1
    fi
}

gitlab_job() {
    local pipeline="$1" name="$2" jobs row
    jobs=$(gitlab_jobs "$pipeline")
    row=$(printf '%s\n' "$jobs" | awk -F'\t' -v name="$name" '$2 == name' | head -n 1)
    [ -n "$row" ] || { echo "Pipeline $pipeline has no job named $name. Nothing changed." >&2; exit 1; }
    printf '%s\n' "$row" | cut -f1
}

gitlab_play() {
    local status
    status=$(gitlab_api GET "/jobs/$1" | jq -r .status) || exit 1
    [ "$status" = "manual" ] || { echo "Job $1 is $status, not waiting to be started. Nothing changed." >&2; exit 1; }
    gitlab_api POST "/jobs/$1/play" >/dev/null || exit 1
}

gitlab_follow() {
    local job="$1" shown=0 status log
    trap 'echo; echo "Stopped following. The job goes on: $(gitlab_web_url jobs "$job")" >&2; exit 130' INT
    while :; do
        status=$(gitlab_api GET "/jobs/$job" | jq -r .status) || exit 1
        log=$(gitlab_api GET "/jobs/$job/trace") || log=""
        if [ "${#log}" -gt "$shown" ]; then
            printf '%s' "${log:$shown}"
            shown=${#log}
        fi
        case "$status" in
            success) echo; echo "Job $job passed." >&2; trap - INT; return 0 ;;
            failed|canceled|skipped) echo; echo "Job $job $status: $(gitlab_web_url jobs "$job")" >&2; trap - INT; return 1 ;;
        esac
        sleep 5
    done
}

gitlab_web_url() {
    printf '%s/%s/-/%s/%s\n' "$GITLAB_URL" "$GITLAB_PROJECT" "$1" "$2"
}

gitlab_deployments() {
    local env out
    env=$(printf '%s' "$1" | jq -sRr @uri)
    out=$(gitlab_api GET "/deployments?environment=$env&order_by=id&sort=desc&per_page=${2:-10}") || exit 1
    printf '%s' "$out" | jq -r '.[] | [.id, .status, (.sha // "")[0:12], .ref, (.finished_at // .created_at)] | @tsv'
}
