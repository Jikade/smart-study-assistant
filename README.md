# Smart Study Assistant

Monorepo của hệ thống Smart Study Assistant.

## Structure

- frontend/ - Web frontend
- backend/ - FastAPI backend

## Run with Docker

1. Copy `.env.example` to `.env` and set `JWT_SECRET_KEY` (the file says how to make one).
2. Run `docker compose up -d --build`, then open http://localhost:5173.

PostgreSQL and Ollama only accept connections from this computer.
