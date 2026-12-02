#!/usr/bin/env bash
# scripts/get-project-key.sh
# Resolves task ID to project key using state/project-mapping.json
# Usage: get-project-key.sh <task-id>

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

TASK_ID="${1:-}"
if [[ -z "$TASK_ID" ]]; then
  echo "Usage: $0 <task-id>" >&2
  exit 1
fi

MAPPING_FILE="$PROJECT_ROOT/state/project-mapping.json"
if [[ ! -f "$MAPPING_FILE" ]]; then
  echo "Error: Mapping file not found at $MAPPING_FILE" >&2
  exit 1
fi

# Use jq to find matching namespace prefix (longest match wins)
PROJECT_KEY=$(jq -r --arg task_id "$TASK_ID" '
  [.mappings[] 
   | select(.namespace_prefix as $prefix | $task_id | startswith($prefix))
   | {project_key, prefix_len: (.namespace_prefix | length)}]
  | sort_by(.prefix_len) | reverse | .[0].project_key // empty
' "$MAPPING_FILE")

if [[ -z "$PROJECT_KEY" ]]; then
  echo "Error: No project mapping found for task ID: $TASK_ID" >&2
  exit 1
fi

echo "$PROJECT_KEY"