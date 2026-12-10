#!/bin/bash
# Release lease for partitioned state
# Usage: ./release_lease_partitioned.sh [scope]

set -e

YOUR_ID="${YOUR_ID:-}"
if [ -z "$YOUR_ID" ] && command -v kilo >/dev/null 2>&1; then YOUR_ID="$(kilo session list --json 2>/dev/null | jq -r '.[0].id // empty')"; fi
if [ -z "$YOUR_ID" ] && [ -f YOUR_ID ]; then YOUR_ID="$(cat YOUR_ID)"; fi
case "$YOUR_ID" in ses_*) ;; *) echo "ERROR: YOUR_ID must be a real ses_* session id (AGENTS.md Identity). Got: '$YOUR_ID'" >&2; exit 1;; esac
COORDINATION_BRANCH="master"
SCOPE="${1:-global}"

# Map scope to partition
case "$SCOPE" in
  sima) PARTITION="sima" ;;
  hr) PARTITION="candash" ;;
  omr) PARTITION="shared" ;;
  pm) PARTITION="processmaker" ;;
  *) PARTITION="global" ;;
esac

if [ "$PARTITION" = "global" ]; then
  LEASES_FILE="state/leases.json"
  RESOURCE="tasks.json"
else
  LEASES_FILE="state/$PARTITION/leases.json"
  RESOURCE="$PARTITION/tasks.json"
fi

git fetch origin && git checkout master && git pull --rebase origin master

# Remove our lease
if [ -f "$LEASES_FILE" ]; then
  LEASES_JSON=$(cat "$LEASES_FILE")
  NEW_LEASES=$(echo "$LEASES_JSON" | jq --arg holder "$YOUR_ID" --arg resource "$RESOURCE" 'del(.leases[] | select(.resource==$resource and .holder==$holder))')
  echo "$NEW_LEASES" > "$LEASES_FILE"

  git add "$LEASES_FILE"
  git commit -m "chore(lock): release $RESOURCE lease by $YOUR_ID"
  git push origin "$COORDINATION_BRANCH"
fi

echo "Lease released successfully for $RESOURCE"