#!/bin/bash
# claim_task.sh - Claim a task for the current agent
# Usage: ./scripts/claim_task.sh <task-id>

set -e

if [ $# -eq 0 ]; then
    echo "Usage: $0 <task-id>"
    echo "Example: $0 TASK-REFACTOR-011"
    exit 1
fi

TASK_ID="$1"
YOUR_ID="${YOUR_ID:-}"
if [ -z "$YOUR_ID" ] && command -v kilo >/dev/null 2>&1; then YOUR_ID="$(kilo session list --json 2>/dev/null | jq -r '.[0].id // empty')"; fi
if [ -z "$YOUR_ID" ] && [ -f YOUR_ID ]; then YOUR_ID="$(cat YOUR_ID)"; fi
case "$YOUR_ID" in ses_*) ;; *) echo "ERROR: YOUR_ID must be a real ses_* session id (AGENTS.md Identity). Got: '$YOUR_ID'" >&2; exit 1;; esac
COORDINATION_BRANCH="master"

TASKS_JSON=$(cat state/tasks.json)

NEW_TASKS=$(echo "$TASKS_JSON" | jq --arg id "$TASK_ID" --arg holder "$YOUR_ID" '
  .tasks |= map(
    if .id == $id then
      .status = "IN_PROGRESS" |
      .assigned_to = $holder |
      .attempts = (.attempts + 1)
    else
      .
    end
  )
')

echo "$NEW_TASKS" > state/tasks.json

git add state/tasks.json
git commit -m "chore(claim): claim $TASK_ID by $YOUR_ID"
git push origin "$COORDINATION_BRANCH"

echo "Task $TASK_ID claimed successfully"