# Imagen de PostgreSQL 16 con la extensión pg_cron.
# BASE debe ser la misma imagen que usa hoy el servicio postgres
# del docker-compose.yml de la Unidad 3 (postgres:16 o pgvector/pgvector:pg16).
ARG BASE=postgres:16
FROM ${BASE}

RUN apt-get update \
 && apt-get install -y --no-install-recommends postgresql-16-cron \
 && rm -rf /var/lib/apt/lists/*
