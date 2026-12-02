#!/usr/bin/env bash
# scripts/release-stage-lock.sh
# Releases the stage lock after testing
# Usage: release-stage-lock.sh <task-id>

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

TASK_ID="${1:-}"
if [[ -z "$TASK_ID" ]]; then
  echo "Usage: $0 <task-id>" >&2
  exit 1
fi

# Load environment variables from .env if it exists
if [[ -f "$PROJECT_ROOT/.env" ]]; then
  # shellcheck disable=SC1090
  source "$PROJECT_ROOT/.env"
fi

# Resolve project key from task ID
PROJECT_KEY="$("$SCRIPT_DIR/get-project-key.sh" "$TASK_ID")"

# Lock file path
LOCK_FILE="$PROJECT_ROOT/state/stage-locks/${PROJECT_KEY}.lock"

echo "=== Releasing stage lock for $TASK_ID ($PROJECT_KEY) ==="

if [[ -f "$LOCK_FILE" ]]; then
  # Verify we own the lock (optional, but good practice)
  HOLDER=$(jq -r '.holder // empty' "$LOCK_FILE" 2>/dev/null || echo "")
  LOCK_TASK_ID=$(jq -r '.task_id // empty' "$LOCK_FILE" 2>/dev/null || echo "")
  
  if [[ "$LOCK_TASK_ID" == "$TASK_ID" ]]; then
    rm -f "$LOCK_FILE"
    echo "Stage lock released: $LOCK_FILE"
  else
    echo "Warning: Lock held by different task ($LOCK_TASK_ID), removing anyway" >&2
    rm -f "$LOCK_FILE"
    echo "Stage lock forcefully released: $LOCK_FILE"
  fi
else
  echo "No lock file found at $LOCK_FILE (already released?)"
fi

echo "=== Stage lock release complete ==="