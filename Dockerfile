# check=skip=JSONArgsRecommended
# Shell-form CMD is deliberate (${AUDIOS_PORT} expansion; exec handles signals)

# --- stage 1: build the SPA ---
FROM node:24-slim AS frontend
WORKDIR /build
COPY frontend/package.json frontend/package-lock.json ./
RUN npm ci
COPY frontend/ ./
# vite.config.ts reads the app version from ../backend/audios/__init__.py
COPY backend/audios/__init__.py /backend/audios/__init__.py
RUN npm run build

# --- stage 2: install python deps ---
FROM ghcr.io/astral-sh/uv:python3.14-bookworm-slim AS deps
WORKDIR /app
ENV UV_COMPILE_BYTECODE=1 UV_LINK_MODE=copy
COPY pyproject.toml uv.lock ./
COPY backend/ ./backend/
RUN uv sync --frozen --no-dev

# --- stage 3: runtime ---
FROM python:3.14-slim-bookworm
RUN apt-get update \
    && apt-get install -y --no-install-recommends ffmpeg curl gosu \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd -g 1000 audios \
    && useradd -u 1000 -g 1000 -M -s /usr/sbin/nologin audios \
    && mkdir -p /config /data \
    && chown audios:audios /config /data
WORKDIR /app
COPY --from=deps --chown=audios:audios /app/.venv ./.venv
COPY --chown=audios:audios backend/ ./backend/
COPY --from=frontend --chown=audios:audios /build/dist ./frontend/dist
COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh
# Shared defaults for the web process and docker exec. Environment settings
# (including legacy names) have higher priority than this file.
RUN chmod +x /usr/local/bin/docker-entrypoint.sh \
    && printf '%s\n' 'AUDIOS_CONFIG_DIR=/config' 'AUDIOS_DATA_DIR=/data' > /app/.env
ENV PATH="/app/.venv/bin:$PATH" \
    PUID=1000 \
    PGID=1000
# /config: SQLite DB + settings
# /data: audio, transcripts, scratch
# Runs as root until the entrypoint drops to PUID:PGID (default 1000:1000).
VOLUME /config /data
EXPOSE 4874
HEALTHCHECK --interval=30s --timeout=5s --start-period=15s \
    CMD curl -fsS "http://127.0.0.1:${AUDIOS_PORT:-${HUSHCAST_PORT:-4874}}/healthz" || exit 1
ENTRYPOINT ["docker-entrypoint.sh"]
CMD exec uvicorn audios.main:app --host 0.0.0.0 --port "${AUDIOS_PORT:-${HUSHCAST_PORT:-4874}}"
