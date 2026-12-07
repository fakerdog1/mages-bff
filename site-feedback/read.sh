#!/bin/sh
# Prints the feedback received through wow-bff.com, newest last. Usage: site-feedback/read.sh [how many]
ssh "${BFF_WEBSITE_HOST:?Set BFF_WEBSITE_HOST}" "sudo tail -n ${1:-50} /var/lib/wow-bff-feedback/feedback.jsonl" | python3 -c '
import sys, json
for line in sys.stdin:
    try: e = json.loads(line)
    except ValueError: continue
    print("-" * 72)
    print(e["at"], "|", e["kind"], "|", e["lang"], "| v" + (e.get("version") or "?"), "|", e.get("game") or "", "|", e.get("contact") or "no contact")
    print(e["message"])
'
