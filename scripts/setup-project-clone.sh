#!/usr/bin/env bash
# scripts/setup-project-clone.sh
# Creates a fresh clone from the project template for the current agent.
# After cloning, resets the remote origin to the real GitHub repo URL
# (from <PROJECT>_REPO_URL in .env) so push/pull go to GitHub, not the
# local template.
#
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

# Auto-detect PROJECT_ROOT if not set in .env
PROJECT_ROOT="${PROJECT_ROOT:-$(cd "$SCRIPT_DIR/.." && pwd)}"

# ─── Resolve template path (relative to PROJECT_ROOT or absolute) ───────────
TEMPLATE_VAR="${PROJECT_KEY}_PROJECT_TEMPLATE"
TEMPLATE_PATH="${!TEMPLATE_VAR:-}"
if [[ -z "$TEMPLATE_PATH" ]]; then
  echo "Error: $TEMPLATE_VAR not set in environment" >&2
  exit 1
fi
# Make relative paths relative to PROJECT_ROOT
if [[ "$TEMPLATE_PATH" != /* ]]; then
  TEMPLATE_PATH="$PROJECT_ROOT/$TEMPLATE_PATH"
fi

if [[ ! -d "$TEMPLATE_PATH" ]]; then
  echo "Error: Template path does not exist: $TEMPLATE_PATH" >&2
  exit 1
fi

# ─── Resolve project clone path (relative to PROJECT_ROOT or absolute) ────
PROJECT_PATH_VAR="${PROJECT_KEY}_PROJECT_PATH"
PROJECT_PATH="${!PROJECT_PATH_VAR:-}"
if [[ -z "$PROJECT_PATH" ]]; then
  echo "Error: $PROJECT_PATH_VAR not set in environment" >&2
  exit 1
fi
if [[ "$PROJECT_PATH" != /* ]]; then
  PROJECT_PATH="$PROJECT_ROOT/$PROJECT_PATH"
fi

# ─── Resolve repo URL (for setting remote after clone) ────────────────────
REPO_URL_VAR="${PROJECT_KEY}_REPO_URL"
REPO_URL="${!REPO_URL_VAR:-}"

echo "=== Setting up project clone for $PROJECT_KEY ==="
echo "Template:  $TEMPLATE_PATH"
echo "Target:    $PROJECT_PATH"
echo "Repo URL:  ${REPO_URL:-(not set — will keep template remote)}"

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

# Reset remote to the real GitHub repo URL so push/pull go to GitHub
if [[ -n "$REPO_URL" ]]; then
  echo "Setting remote origin to $REPO_URL"
  git -C "$PROJECT_PATH" remote set-url origin "$REPO_URL"
fi

# Copy .env.example to .env in the clone if it doesn't exist
if [[ -f "$PROJECT_PATH/.env.example" && ! -f "$PROJECT_PATH/.env" ]]; then
  echo "Creating .env from .env.example"
  cp "$PROJECT_PATH/.env.example" "$PROJECT_PATH/.env"
fi

echo "=== Project clone ready at $PROJECT_PATH ==="