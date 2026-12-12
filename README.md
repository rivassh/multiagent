# Multi-Agent Coordination System (Git-Swarm Protocol)

A **distributed, collision-safe multi-agent coordination system** for software development teams using Git as the single source of truth (SSOT). Agents operate autonomously across machines/IDEs with strict role separation (Author ≠ QA ≠ Reviewer) and Two-Phase Locking via TTL-backed leases.

## System Overview

| Aspect | Implementation |
|--------|----------------|
| **Coordination Bus** | Git remote (`origin/main`) — only channel for state & communication |
| **State Partitions** | `sima`, `candash` (HR), `shared` (OMR), `processmaker` — isolated lease/task/log |
| **Task Namespaces** | `TASK-NNN` (SIMA), `task-wbs-NNN` (WBS), `TASK-HR-NNN` (HR), `TASK-OMR-NNN` (OMR), `TASK-PM-NNN` (PM) |
| **Identity** | `YOUR_ID=ses_<32hex>` (session ID); auto-generated or via `YOUR_ID` env/file |
| **Lease TTL** | 120s (configurable via `LEASE_TTL_SECONDS`) |
| **Role Separation** | Enforced: Dev → QA → Review → Stage → DONE (no agent wears multiple hats) |

---

## Quick Start

```bash
# 1. Clone coordination repo
cd /home/hamid/multiagent4

# 2. Set your agent identity (optional; auto-generated if omitted)
export YOUR_ID="ses_$(openssl rand -hex 16)"   # or echo "ses_xxx" > YOUR_ID

# 3. Verify environment
./gitops.sh status
./gitops.sh tasks

# 4. Run planning (decomposes REQUIREMENT.md → atomic tasks)
./gitops.sh plan

# 5. Claim an actionable task
./gitops.sh claim-task

# 6. Phase 1.5: Setup project workspace
./gitops.sh get-project-key <task-id>           # → SIMA|CANDASH|OMR|PROCESSMAKER
./gitops.sh setup-project-clone <project-key>   # fresh clone at ${KEY}_PROJECT_PATH
./gitops.sh create-task-branch <task-id>        # branch task/<task-id> in project repo

# 7. Phase 2: Autonomous execution (NO LEASE)
cd ${PROJECT_KEY}_PROJECT_PATH
./gitops.sh dev <task-id>      # TDD: Red→Green→Refactor
# ... work in project repo ...

# 8. Phase 3: Atomic handoff (WITH LEASE)
./gitops.sh handoff-dev <task-id> NEEDS_QA      # Dev done → QA
./gitops.sh handoff-qa <task-id> NEEDS_REVIEW   # QA passed → Review
./gitops.sh handoff-review <task-id> DONE       # Review approved → DONE

# 9. Phase 3.5: Stage deploy & verify
./gitops.sh deploy-to-stage <task-id>
./gitops.sh run-stage-tests <task-id>
./gitops.sh release-stage-lock <task-id>
```

---

## Architecture

### State Partitions (`state/<partition>/`)
```
state/
├── sima/               # SIMA project
│   ├── tasks.json      # Task queue (TASK-*, task-wbs-*)
│   ├── leases.json     # Lease manifest
│   └── team_log.md     # Append-only ledger
├── candash/            # HR / Candash subproject
│   ├── tasks.json      # Task queue (TASK-HR-*)
│   ├── leases.json
│   └── team_log.md
├── shared/             # OMR / Shared subproject
│   ├── tasks.json      # Task queue (TASK-OMR-*)
│   ├── leases.json
│   └── team_log.md
├── processmaker/       # ProcessMaker subproject
│   ├── tasks.json      # Task queue (TASK-PM-*)
│   ├── leases.json
│   └── team_log.md
├── project-mapping.json  # namespace_prefix → project_key
└── stage-locks/        # File-based stage deployment locks
```

### Project Mapping (`state/project-mapping.json`)
```json
{
  "version": 1,
  "mappings": [
    {"namespace_prefix": "task-wbs-", "project_key": "SIMA"},
    {"namespace_prefix": "TASK-", "project_key": "SIMA"},
    {"namespace_prefix": "TASK-HR-", "project_key": "CANDASH"},
    {"namespace_prefix": "TASK-OMR-", "project_key": "OMR"},
    {"namespace_prefix": "TASK-PM-", "project_key": "PROCESSMAKER"}
  ]
}
```
Resolved via `scripts/get-project-key.sh <task-id>` (longest prefix wins).

### Template Project (`sima-wbs2/`)
- **Template repo**: Contains `scripts/stage-deploy.sh`, `scripts/stage-test.sh`
- **Agent workspaces**: `multiagent1..5/` each with `sima-blackbox-tests` submodule
- **Env resolution**: `.env.example` uses generic vars (`${SIMA_PROJECT_PATH}`, `${SIMA_STAGE_PATH}`, etc.) resolved via project-mapping

---

## Task Lifecycle (Strict TDD + Gates)

```
TODO → IN_PROGRESS → NEEDS_QA → NEEDS_REVIEW → IN_REVIEW → DONE
                    ↓ FAIL           ↓ FAIL
                  REVISE ──────────────────────┘
```
| Status | Meaning | Next Valid |
|--------|---------|------------|
| `TODO` | Created, ready | `IN_PROGRESS` |
| `IN_PROGRESS` | Author implementing | `NEEDS_QA`, `REVISE` |
| `NEEDS_QA` | Awaiting QA claim | `QA_PASSED`, `REVISE` |
| `QA_PASSED` | QA approved | `NEEDS_REVIEW` |
| `NEEDS_REVIEW` | Awaiting review claim | `IN_REVIEW` |
| `IN_REVIEW` | Reviewer reviewing | `DONE`, `REVISE` |
| `DONE` | All gates passed (incl. stage) | — |
| `REVISE` | Rejected, needs fix | `IN_PROGRESS` |

**Dependencies**: `depends_on` must reference same-namespace tasks in `DONE`; cross-namespace deps are invalid.

---

## gitops.sh Command Reference

### Phase 1 — Planning & Lease Management
| Command | Description |
|---------|-------------|
| `plan [scope]` | Decompose REQUIREMENT.md delta → atomic tasks in `state/<scope>/tasks.json` |
| `claim-task [scope]` | Claim first actionable task (TODO/REVISE, deps satisfied) |
| `claim-qa [scope]` | Claim QA for `NEEDS_QA` task |
| `claim-review [scope]` | Claim review for `NEEDS_REVIEW` task |
| `release-lease [scope]` | Release held lease |

### Phase 1.5 — Project Workspace Setup
| Command | Description |
|---------|-------------|
| `get-project-key <task-id>` | Resolve task → project key (SIMA/CANDASH/OMR/PROCESSMAKER) |
| `setup-project-clone <key>` | Fresh clone at `${KEY}_PROJECT_PATH` from `${KEY}_PROJECT_TEMPLATE` |
| `create-task-branch <task-id>` | Create `task/<task-id>` branch in project repo |

### Phase 2 — Autonomous Execution (NO LEASE HELD)
| Command | Description |
|---------|-------------|
| `dev <task-id>` | **Red→Green→Refactor**: write failing tests, minimal impl, verify |
| `qa <task-id>` | Validate against acceptance criteria + blackbox tests; verdict `QA_PASSED`/`QA_FAILED` |
| `review <task-id>` | Code review for anti-patterns, regressions, security; verdict `PASS`/`FAIL` |

### Phase 3 — Atomic State Handoff (WITH LEASE)
| Command | Valid Statuses |
|---------|----------------|
| `handoff-dev <task-id> <status>` | `NEEDS_QA`, `REVISE` |
| `handoff-qa <task-id> <status>` | `NEEDS_REVIEW`, `REVISE` |
| `handoff-review <task-id> <status>` | `DONE`, `REVISE` |

### Phase 3.5 — Stage Deploy & Verify
| Command | Description |
|---------|-------------|
| `deploy-to-stage <task-id>` | Acquire stage lock → checkout task branch → run project's `stage-deploy.sh` |
| `run-stage-tests <task-id>` | Run project's `stage-test.sh` against `BASE_URL` (from `.env`) |
| `release-stage-lock <task-id>` | Release stage deployment lock |

### Info Commands
| Command | Description |
|---------|-------------|
| `status [scope]` | Git status, current lease, actionable tasks |
| `tasks [scope]` | All tasks with status, assignees, blocked state |
| `leases [scope]` | Current lease manifest |
| `logs [scope]` | Team log (last 50 lines) |

**Scopes**: `sima` (default), `hr`/`candash`, `omr`/`shared`, `pm`/`processmaker`

---

## Role Contracts (`.roles/`)

| Role | Playbook | Responsibility |
|------|----------|----------------|
| Product Owner | `product-owner.md` | Requirements, prioritization |
| Scrum Master | `scrum-master.md` | Process facilitation |
| Architect/CTO | `architect-cto.md` | Technical specs, architecture |
| Frontend Dev | `frontend-dev.md` | UI implementation |
| Backend Dev | `backend-dev.md` | API, services, data |
| QA Engineer | `qa-engineer.md` | Validation, blackbox tests |
| Code Reviewer | `code-reviewer.md` | Code review, security |

Loaded via `.roles/load_role.sh <role>`.

---

## Environment Variables

| Variable | Default | Purpose |
|----------|---------|---------|
| `YOUR_ID` | `user-hostname-pid` | Agent identity (ses_*) |
| `COORDINATION_BRANCH` | `main` | Git coordination branch |
| `LEASE_TTL_SECONDS` | `120` | Lease time-to-live |
| `MAX_RETRIES` | `10` | Lease acquire retries |
| `BACKOFF_BASE_SECONDS` | `2` | Exponential backoff base |
| `BACKOFF_MAX_SECONDS` | `30` | Max backoff |

---

## Project-Specific Deployment (Phase 3.5)

Each project repo owns its deploy/test scripts:

```
<project-repo>/
├── scripts/
│   ├── stage-deploy.sh   # Build, migrate, start on stage
│   └── stage-test.sh     # Run tests against BASE_URL
└── .env                  # BASE_URL, DB creds, etc.
```

Coordination repo only orchestrates: `deploy-to-stage.sh` → `run-stage-tests.sh` → merge to base branch on PASS.

---

## IDE / Agent Compatibility

**Fully IDE-agnostic** — requires only `bash`, `git`, `jq`, `docker`.

| Agent/IDE | Usage |
|-----------|-------|
| **Kiro** | Terminal → `./gitops.sh ...` |
| **VS Code** | Integrated Terminal → `./gitops.sh ...` |
| **Cursor** | Terminal → `./gitops.sh ...` |
| **Claude Code** | Terminal → `./gitops.sh ...` |
| **Qoder / Mimo (any CLI)** | Terminal → `./gitops.sh ...` |
| **Raw shell** | `./gitops.sh ...` |

No IDE-specific hooks or extensions required.

---

## Key Protocols (from AGENTS.md)

1. **SSOT**: Git remote is the ONLY coordination bus. No local state persists without commit.
2. **2PL**: No state mutation without active lease (`state/<partition>/leases.json`).
3. **Append-Only**: `team_log.md` never rewritten.
4. **Role Separation**: Author ≠ QA ≠ Reviewer per task.
5. **TDD**: Red (failing test) → Green (minimal impl) → Refactor.
6. **Phase 3.5 replaces Phase 4/5**: Deploy → Test → Merge to base branch.

---

## Troubleshooting

| Issue | Resolution |
|-------|------------|
| `get-project-key.sh` jq error | Ensure `state/project-mapping.json` has valid `mappings[]` array |
| Lease acquire timeout | Check for zombie lease (expired >120s) — force-broken automatically |
| Push rejected | `gitops.sh` auto-rebases once; manual `git pull --rebase` if persistent |
| Stage deploy fails | Verify project's `stage-deploy.sh`/`stage-test.sh` and `.env` `BASE_URL` |
| Cross-namespace dep | Invalid — `depends_on` must match active scope pattern |

---

## Testing the System

```bash
# Verify jq query works for all namespaces
./scripts/get-project-key.sh task-wbs-001   # → SIMA
./scripts/get-project-key.sh TASK-123       # → SIMA
./scripts/get-project-key.sh TASK-HR-456    # → CANDASH
./scripts/get-project-key.sh TASK-OMR-789   # → OMR
./scripts/get-project-key.sh TASK-PM-999    # → PROCESSMAKER

# Full cycle dry-run
./gitops.sh plan
./gitops.sh claim-task
./gitops.sh get-project-key <claimed-task>
# ... continue per workflow ...
```

---

## Directory Structure (Coordination Repo)

```
multiagent4/
├── AGENTS.md                 # Protocol specification (this system's constitution)
├── REQUIREMENT.md            # Source requirements (append-only captures)
├── docs/SPEC.md              # Technical specs, API contracts
├── .env.example              # Generic path/URL templates
├── docker-compose.yml        # Root orchestration
├── gitops.sh                 # Main command interface (NEW)
├── scripts/
│   ├── get-project-key.sh    # Task → project key resolver
│   ├── setup-project-clone.sh
│   ├── create-task-branch.sh
│   ├── deploy-to-stage.sh
│   ├── run-stage-tests.sh
│   └── release-stage-lock.sh
├── state/
│   ├── project-mapping.json  # Namespace → project key
│   ├── stage-locks/          # Stage deployment locks
│   ├── sima/                 # SIMA partition
│   ├── candash/              # HR partition
│   ├── shared/               # OMR partition
│   └── processmaker/         # PM partition
├── .roles/                   # Role playbooks
└── sima-wbs2/                # Template project (submodule in agent workspaces)
```

---

## Security & Integrity

- **Never** commit `.env`, secrets, tokens
- **Never** force-push coordination branch
- **Always** acquire lease before mutating `state/*/tasks.json`
- **Verify** role separation: reviewer ≠ author ≠ QA per task
- **Journal** all handoffs in `team_log.md` with timestamps

---

## Getting Help

- `./gitops.sh help` — full command list
- `AGENTS.md` — protocol specification
- `docs/SPEC.md` — technical architecture
- `state/<partition>/team_log.md` — audit trail
- Run `./gitops.sh status` and `./gitops.sh tasks` for current state