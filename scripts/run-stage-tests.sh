#!/usr/bin/env bash
# scripts/run-stage-tests.sh
# Runs black-box tests on the deployed stage environment
# Usage: run-stage-tests.sh <task-id>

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

# Get BASE_URL for testing
BASE_URL="${BASE_URL:-https://dev2.sima.adlr.ir}"

echo "=== Running stage tests for $TASK_ID ($PROJECT_KEY) ==="
echo "Stage path: $STAGE_PATH"
echo "Base URL:   $BASE_URL"

cd "$STAGE_PATH"

# Run project-specific stage test script
TEST_SCRIPT="$STAGE_PATH/scripts/stage-test.sh"
if [[ -f "$TEST_SCRIPT" ]]; then
  echo "Running stage test script: $TEST_SCRIPT"
  chmod +x "$TEST_SCRIPT"
  "$TEST_SCRIPT" "$BASE_URL" "$TASK_ID"
else
  echo "Warning: No stage-test.sh found at $TEST_SCRIPT" >&2
  echo "Running default health checks..."
  
  # Default health checks
  echo "Checking health endpoint..."
  curl -f -s "$BASE_URL/up" >/dev/null && echo "Health endpoint: OK" || echo "Health endpoint: FAIL"
  
  echo "Checking chat endpoint (expecting 401)..."
  HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" "$BASE_URL/api/v1/chat/completions" || echo "000")
  if [[ "$HTTP_CODE" == "401" ]]; then
    echo "Chat endpoint: OK (401 as expected)"
  else
    echo "Chat endpoint: FAIL (got $HTTP_CODE)"
  fi
fi

echo "=== Stage tests complete for $TASK_ID ==="