#!/usr/bin/env bash
# Redaction for read-only output from a private prod (SPEC.md, "Deploy recipes"). Source it, then
# pipe the output through it:
#
#   source "$(dirname "$0")/lib/settings.sh"
#   source "$(dirname "$0")/lib/redact.sh"
#   remote_status "$env" | redact_for "$env"
#
#   redact_for <env>   Redact when <env> is prod, or an edge target listed as name:prod in
#                      EDGE_TARGETS, and PROD_PRIVATE is yes; pass through otherwise.
#   redact             Always redact.
#
# It replaces emails with [email], IPv4 and IPv6 addresses with [ip], and account ids (12-digit
# numbers, 32-character hex ids) with [account], then says on stderr how many it redacted. Names
# and URLs are the project's to add: they differ too much to guess. Lines pass through one by one,
# so followed logs keep flowing.

redact() {
    LC_ALL=C awk '
        # Replace every match of re in s whose surroundings pass ok(), counting them.
        function sub_all(s, re, label, kind,    out, pre, hit, rest) {
            out = ""
            while (match(s, re)) {
                pre = substr(s, 1, RSTART - 1)
                hit = substr(s, RSTART, RLENGTH)
                rest = substr(s, RSTART + RLENGTH)
                if (ok(kind, hit, substr(pre, length(pre)), substr(rest, 1, 1))) {
                    out = out pre label
                    n++
                } else {
                    out = out pre hit
                }
                s = rest
            }
            return out s
        }
        # A match counts only as a whole word, and an IPv6 address needs a letter or "::" or
        # several groups, so times (12:30:45) and versions stay.
        function ok(kind, hit, before, after,    colons) {
            if (kind == "ip6") {
                if (before ~ /[0-9A-Za-z:.]/ || after ~ /[0-9A-Za-z:]/) return 0
                colons = gsub(/:/, ":", hit)
                return (hit ~ /::/ || colons >= 5 || (colons >= 3 && hit ~ /[a-fA-F]/))
            }
            if (kind == "ip4") return before !~ /[0-9.]/ && after !~ /[0-9]/
            if (kind == "id") return before !~ /[0-9A-Za-z]/ && after !~ /[0-9A-Za-z]/
            return 1
        }
        {
            line = $0
            line = sub_all(line, "[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\\.[A-Za-z0-9-]+)*\\.[A-Za-z][A-Za-z]+", "[email]", "email")
            line = sub_all(line, "[0-9]+\\.[0-9]+\\.[0-9]+\\.[0-9]+", "[ip]", "ip4")
            line = sub_all(line, "[0-9A-Fa-f]*:[0-9A-Fa-f:]*:[0-9A-Fa-f]*", "[ip]", "ip6")
            line = sub_all(line, "[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]", "[account]", "id")
            line = sub_all(line, "[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]", "[account]", "id")
            print line
            fflush()
        }
        END { if (n) printf "Redacted %d %s (PROD_PRIVATE).\n", n, (n == 1 ? "identity" : "identities") > "/dev/stderr" }'
}

redact_for() {
    local env="$1" entry
    # An edge target listed as name:prod in EDGE_TARGETS follows prod.
    for entry in ${EDGE_TARGETS:-}; do
        [ "${entry%%:*}" = "$1" ] && [ "$entry" != "${entry%%:*}" ] && env="${entry#*:}"
    done
    if [ "$env" = "prod" ] && [ "${PROD_PRIVATE:-}" = "yes" ]; then redact; else cat; fi
}
