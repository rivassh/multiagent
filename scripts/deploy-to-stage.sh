#!/usr/bin/env bash
# scripts/deploy-to-stage.sh
# Deploys a task branch to the stage environment
# Usage: deploy-to-stage.sh <task-id>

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

# Get stage path from environment variable
STAGE_PATH_VAR="${PROJECT_KEY}_STAGE_PATH"
STAGE_PATH="${!STAGE_PATH_VAR:-}"
if [[ -z "$STAGE_PATH" ]]; then
  echo "Error: $STAGE_PATH_VAR not set in environment" >&2
  exit 1
fi

# Get stage lock TTL
STAGE_LOCK_TTL="${STAGE_LOCK_TTL_SECONDS:-1800}"

# Lock file path
LOCK_DIR="$PROJECT_ROOT/state/stage-locks"
LOCK_FILE="$LOCK_DIR/${PROJECT_KEY}.lock"
LOCK_HOLDER="deploy-${TASK_ID}-$(date +%s)"

echo "=== Deploying $TASK_ID to $PROJECT_KEY stage ==="
echo "Stage path: $STAGE_PATH"

# Acquire stage lock with retry
echo "Acquiring stage lock..."
MAX_WAIT=300  # 5 minutes max wait
WAITED=0
while [[ $WAITED -lt $MAX_WAIT ]]; do
  if [[ ! -f "$LOCK_FILE" ]]; then
    # Try to create lock atomically
    mkdir -p "$LOCK_DIR"
    if (set -C; echo "$LOCK_HOLDER" > "$LOCK_FILE") 2>/dev/null; then
      # Lock acquired, write full lock info
      cat > "$LOCK_FILE" <<EOF
{
  "holder": "$LOCK_HOLDER",
  "task_id": "$TASK_ID",
  "project_key": "$PROJECT_KEY",
  "acquired_at": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
  "expires_at": "$(date -u -d "+${STAGE_LOCK_TTL} seconds" +"%Y-%m-%dT%H:%M:%SZ")"
}
EOF
      echo "Stage lock acquired: $LOCK_FILE"
      break
    fi
  else
    # Check if lock expired
    if [[ -f "$LOCK_FILE" ]]; then
      EXPIRES_AT=$(jq -r '.expires_at // empty' "$LOCK_FILE" 2>/dev/null || echo "")
      if [[ -n "$EXPIRES_AT" ]]; then
        EXPIRES_EPOCH=$(date -d "$EXPIRES_AT" +%s 2>/dev/null || echo 0)
        NOW_EPOCH=$(date +%s)
        if [[ $NOW_EPOCH -gt $EXPIRES_EPOCH ]]; then
          echo "Lock expired, removing stale lock"
          rm -f "$LOCK_FILE"
          continue
        fi
      fi
    fi
  fi
  echo "Waiting for stage lock... (${WAITED}s/${MAX_WAIT}s)"
  sleep 5
  WAITED=$((WAITED + 5))
done

if [[ $WAITED -ge $MAX_WAIT ]]; then
  echo "Error: Timed out waiting for stage lock" >&2
  exit 1
fi

# Deploy to stage
echo "Deploying to stage at $STAGE_PATH..."
cd "$STAGE_PATH"

# Fetch and checkout task branch
git fetch origin
BRANCH_NAME="task/$TASK_ID"

if git show-ref --verify --quiet "refs/remotes/origin/$BRANCH_NAME"; then
  git checkout "$BRANCH_NAME"
else
  echo "Error: Branch $BRANCH_NAME not found on origin" >&2
  "$SCRIPT_DIR/release-stage-lock.sh" "$TASK_ID" || true
  exit 1
fi

# Run project-specific stage deploy script
DEPLOY_SCRIPT="$STAGE_PATH/scripts/stage-deploy.sh"
if [[ -f "$DEPLOY_SCRIPT" ]]; then
  echo "Running stage deploy script: $DEPLOY_SCRIPT"
  chmod +x "$DEPLOY_SCRIPT"
  "$DEPLOY_SCRIPT"
else
  echo "Warning: No stage-deploy.sh found at $DEPLOY_SCRIPT" >&2
  # Default Laravel deploy
  if [[ -f "composer.json" ]]; then
    composer install --no-dev --optimize-autoloader
    if [[ -f "artisan" ]]; then
      php artisan migrate --force
    fi
  fi
fi

echo "=== Stage deployment complete for $TASK_ID ==="