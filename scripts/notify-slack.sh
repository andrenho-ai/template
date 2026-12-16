#!/usr/bin/env bash
#
# Sends a message to Slack through an incoming webhook.
# Usage: scripts/notify-slack.sh "message"
# Set SLACK_WEBHOOK_URL in the environment (never commit it). Without it, the
# message is only printed.

set -euo pipefail

msg="${*:-}"
[[ -z "$msg" ]] && { echo "usage: $0 message" >&2; exit 1; }

if [[ -z "${SLACK_WEBHOOK_URL:-}" ]]; then
    echo "[notify] $msg"
    exit 0
fi

payload=$(python3 -c 'import json,sys; print(json.dumps({"text": sys.argv[1]}))' "$msg")
curl -fsS -X POST -H 'Content-Type: application/json' --data "$payload" "$SLACK_WEBHOOK_URL" >/dev/null
