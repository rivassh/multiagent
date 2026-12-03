#!/usr/bin/env bash
# Unified test baseline runner for the git-swarm protocol repo.
# Runs every discoverable suite and reports a consolidated pass/fail summary.
# Exit code is non-zero if any executed suite fails.
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 2

PY="${PYTHON:-python3}"
failures=0
skipped=0

run() {
  local name="$1"; shift
  echo "=== ${name} ==="
  if "$@"; then
    echo "--- ${name}: PASS ---"
  else
    echo "--- ${name}: FAIL ---"
    failures=$((failures + 1))
  fi
  echo
}

skip() {
  local name="$1"; local reason="$2"
  echo "=== ${name} ==="
  echo "--- ${name}: SKIP (${reason}) ---"
  skipped=$((skipped + 1))
  echo
}

# Python feature tests (unittest)
run "python-feature" "$PY" -m unittest \
  tests.Feature.test_chat_markdown_rendering \
  tests.Feature.test_chat_generative_ui_renderer \
  tests.Feature.test_baseline_runner

# JavaScript tests (node:test) — require Node.js
if command -v node >/dev/null 2>&1; then
  run "js-feature" node --test tests/Feature
else
  skip "js-feature" "node not installed"
fi

# Integration script (standalone; resolves state/tasks.json relative to repo root or TASKS_JSON_PATH)
if [ -f tests/Integration/zero_phase_roadmap_synthesis_test.py ]; then
  run "integration" "$PY" tests/Integration/zero_phase_roadmap_synthesis_test.py
fi

echo "==================================="
echo "Baseline summary: ${failures} failed, ${skipped} skipped"
if [ "$failures" -ne 0 ]; then
  exit 1
fi
exit 0