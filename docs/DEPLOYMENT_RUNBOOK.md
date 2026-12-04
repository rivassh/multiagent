# SIMA Deployment Runbook

## Prerequisites
- Docker + Docker Compose
- `.env` configured (DB, Redis, app keys)

## Environment Setup
1. Copy `.env.example` to `.env` and fill secrets.
2. Ensure DB/Redis containers are running.

## Build & Start
```bash
docker compose -f docker-compose.dev.yml --profile db --profile cache up -d
docker compose -f docker-compose.dev.yml --profile app up -d sima-app
```

## Database Migrations
```bash
php artisan migrate --force
```

## Health Checks
- `GET /up` -> 200
- `GET /api/v1/health` -> healthy

## Blackbox Tests
```bash
cd sima-blackbox-tests
BASE_URL=http://host.docker.internal:8016 docker compose up --build --abort-on-container-exit tester
```

## Rollback
- Checkout previous image/tag
- Re-run migrations rollback if needed
- Restart services

## Notes
- Stage path: `../sima-dev`
- Do not prune Docker images/volumes without approval.
