# Test Suite Baseline & CI Report (task-wbs-003)

Generated: 2026-12-02 (UTC) by `ses_dca72fa2cffeM2CHLEEw3JjAzQ`
Runner: `scripts/run_tests.sh` (`npm test`)

## Suites

| Suite | Location | Framework | Status |
|-------|----------|-----------|--------|
| Python feature | `tests/Feature/test_*.py` | unittest | PASS (9 tests) |
| Baseline acceptance | `tests/Feature/test_baseline_runner.py` | unittest | PASS (5 tests) |
| JavaScript feature | `tests/Feature/*.test.cjs` | node:test | SKIP — Node.js not installed |
| Integration | `tests/Integration/zero_phase_roadmap_synthesis_test.py` | standalone script | FAIL — hardcoded path |

## Broken tests / blockers

1. **JavaScript suite cannot run locally** — `node` is not installed in this
   environment (`node: command not found`). The `.cjs` suites use the built-in
   `node:test` runner. CI installs Node 20, so they run there, but local baseline
   is incomplete until Node is available.
2. **Integration script hardcoded an absolute path (fixed)** —
   `tests/Integration/zero_phase_roadmap_synthesis_test.py` now resolves
   `state/tasks.json` relative to the repository root (or `TASKS_JSON_PATH`),
   so it runs both inside and outside the container. It is still not
   unittest-discoverable (module-level functions, no `TestCase`).
3. **CI did not cover the coordination branch** — `.github/workflows/protocol.yml`
   and `.gitea/workflows/protocol.yml` triggered only on `[main, develop]`, while
   the active coordination branch is `master`. Fixed: both now include `master`.
4. **No unified test entrypoint** — the repo had only `validate:*` scripts and no
   `npm test`. Fixed: added `test` / `test:baseline` running `scripts/run_tests.sh`.

## How to reproduce

```sh
npm test            # or: bash scripts/run_tests.sh
```

## Follow-ups (not in scope for task-wbs-003)

- Install Node.js (>=18) to enable the JS suite locally.
- Make the integration script path configurable (env var / arg) and/or convert it
  to a `unittest.TestCase` so `unittest discover` finds it.
- Add a `junit`/artifact-producing wrapper for CI reporting.