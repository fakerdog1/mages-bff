#!/bin/sh
# Prints the feedback received through wow-bff.com, newest last. Usage: site-feedback/read.sh [how many]
set -eu
host=${BFF_WEBSITE_HOST:-$(cat "$(dirname "$0")/../.secrets/website-host.txt")}
case "$host" in ''|-*|*[!a-zA-Z0-9._-]*) echo "Invalid website SSH alias" >&2; exit 1 ;; esac
count=${1:-50}
case "$count" in *[!0-9]*) echo "Use a numeric message count" >&2; exit 1 ;; esac
ssh "$host" "sudo tail -n $count /var/lib/wow-bff-feedback/feedback.jsonl" | python3 -c '
import sys, json
for line in sys.stdin:
    try: e = json.loads(line)
    except ValueError: continue
    print("-" * 72)
    print(e["at"], "|", e["kind"], "|", e["lang"], "| v" + (e.get("version") or "?"), "|", e.get("game") or "", "|", e.get("contact") or "no contact")
    print(e["message"])
'
