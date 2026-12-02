#!/usr/bin/env bash
# scripts/create-task-branch.sh
# Creates a task branch in the project repository
# Usage: create-task-branch.sh <task-id>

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

# Get project path from environment variable
PROJECT_PATH_VAR="${PROJECT_KEY}_PROJECT_PATH"
PROJECT_PATH="${!PROJECT_PATH_VAR:-}"
if [[ -z "$PROJECT_PATH" ]]; then
  echo "Error: $PROJECT_PATH_VAR not set in environment" >&2
  exit 1
fi

# Resolve absolute project path
PROJECT_PATH="$PROJECT_ROOT/$PROJECT_PATH"

if [[ ! -d "$PROJECT_PATH" ]]; then
  echo "Error: Project path does not exist: $PROJECT_PATH" >&2
  echo "Run setup-project-clone.sh first" >&2
  exit 1
fi

BRANCH_NAME="task/$TASK_ID"

echo "=== Creating task branch for $TASK_ID in $PROJECT_KEY ==="
echo "Project path: $PROJECT_PATH"
echo "Branch name:  $BRANCH_NAME"

cd "$PROJECT_PATH"

# Fetch latest from origin
git fetch origin

# Check if branch already exists locally or remotely
if git show-ref --verify --quiet "refs/heads/$BRANCH_NAME"; then
  echo "Branch $BRANCH_NAME already exists locally, checking out"
  git checkout "$BRANCH_NAME"
elif git show-ref --verify --quiet "refs/remotes/origin/$BRANCH_NAME"; then
  echo "Branch $BRANCH_NAME exists on origin, checking out"
  git checkout -b "$BRANCH_NAME" "origin/$BRANCH_NAME"
else
  echo "Creating new branch $BRANCH_NAME from origin/develop"
  # Get base branch from environment
  BASE_BRANCH_VAR="${PROJECT_KEY}_BASE_BRANCH"
  BASE_BRANCH="${!BASE_BRANCH_VAR:-develop}"
  git checkout -b "$BRANCH_NAME" "origin/$BASE_BRANCH"
fi

echo "=== Task branch ready: $BRANCH_NAME ==="