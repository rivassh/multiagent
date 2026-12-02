#!/usr/bin/env bash
# scripts/setup-project-clone.sh
# Creates a fresh clone from the project template for the current agent
# Usage: setup-project-clone.sh <project_key>

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

PROJECT_KEY="${1:-}"
if [[ -z "$PROJECT_KEY" ]]; then
  echo "Usage: $0 <project_key>" >&2
  exit 1
fi

# Load environment variables from .env if it exists
if [[ -f "$PROJECT_ROOT/.env" ]]; then
  # shellcheck disable=SC1090
  source "$PROJECT_ROOT/.env"
fi

# Get template path from environment variable
TEMPLATE_VAR="${PROJECT_KEY}_PROJECT_TEMPLATE"
TEMPLATE_PATH="${!TEMPLATE_VAR:-}"
if [[ -z "$TEMPLATE_PATH" ]]; then
  echo "Error: $TEMPLATE_VAR not set in environment" >&2
  exit 1
fi

if [[ ! -d "$TEMPLATE_PATH" ]]; then
  echo "Error: Template path does not exist: $TEMPLATE_PATH" >&2
  exit 1
fi

# Get project path from environment variable
PROJECT_PATH_VAR="${PROJECT_KEY}_PROJECT_PATH"
PROJECT_PATH="${!PROJECT_PATH_VAR:-}"
if [[ -z "$PROJECT_PATH" ]]; then
  echo "Error: $PROJECT_PATH_VAR not set in environment" >&2
  exit 1
fi

# Resolve absolute project path
PROJECT_PATH="$PROJECT_ROOT/$PROJECT_PATH"

echo "=== Setting up project clone for $PROJECT_KEY ==="
echo "Template: $TEMPLATE_PATH"
echo "Target:   $PROJECT_PATH"

# Remove existing clone if present
if [[ -d "$PROJECT_PATH" ]]; then
  echo "Removing existing clone at $PROJECT_PATH"
  rm -rf "$PROJECT_PATH"
fi

# Create parent directory
mkdir -p "$(dirname "$PROJECT_PATH")"

# Clone the template
echo "Cloning from template..."
git clone "$TEMPLATE_PATH" "$PROJECT_PATH"

# Copy .env.example to .env in the clone if it doesn't exist
if [[ -f "$PROJECT_PATH/.env.example" && ! -f "$PROJECT_PATH/.env" ]]; then
  echo "Creating .env from .env.example"
  cp "$PROJECT_PATH/.env.example" "$PROJECT_PATH/.env"
fi

echo "=== Project clone ready at $PROJECT_PATH ==="