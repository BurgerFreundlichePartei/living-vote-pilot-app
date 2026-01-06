# living-vote-pilot-app (Poetry)

Pilot app repository. Experimental implementation.
Core protocol stays in `living-vote-core-proof`.

## Setup
- `poetry install`
- `poetry run uvicorn backend.api:app --reload --port 8000`

## Frontend
- Open `frontend/index.html`

## Endpoints (Sprint 001)
- POST /issue
- GET  /my-profile?token=...
- POST /update-profile
- GET  /aggregate
