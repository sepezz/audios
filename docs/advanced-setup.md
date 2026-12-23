# Advanced setup for Audiós

[Return to the local setup guide](../README.md#getting-started)

## Local alternatives

- **Other computers** can run Audiós with a local OpenAI-compatible transcription server. It must support `/audio/transcriptions` with `verbose_json` and timestamps. Use a base URL the container can reach and the model ID that server provides.
- **Local ad detection** is available under **Legacy local detection and verification**. Configure your local chat completions server under **Ad detection (LLM)** and test it there. Candidate verification is optional in this mode. The whole episode provider fields are unused. If you copied the example override, remove the `secrets` sections at both levels before skipping the Gemini key file.

## Storage and configuration

The [base Compose file](../docker-compose.yml) maps `./config` to `/config` for the database and settings, and `./data` to `/data` for audio, transcripts and scratch files. Preserve both directories and your secrets across updates. Follow the [SQLite backup instructions](sqlite-maintenance.md) before moving data.

| Setting | How to change it |
|---|---|
| `AUDIOS_PUBLIC_URL` | Set in `.env` to the base address for feeds and audio. Defaults to `http://localhost:4874`. |
| `AUDIOS_ALLOWED_ORIGIN` | Set in `.env` to the exact browser origin used to manage Audiós, including the port. Defaults to `http://localhost:4874`. |
| `AUDIOS_SECURE_COOKIES` | Defaults to `false` for local HTTP. Set to `true` in `.env` for HTTPS. |
| `PUID`, `PGID` | The example override reads these from `.env`. The image defaults to 1000 for both. If changing them, update ownership of existing files. |

The base Compose file passes only the three `AUDIOS_*` settings above. The [example environment file](../.env.example) also lists options for other deployments. The container only receives variables passed through the Compose service. Set `AUDIOS_LOG_LEVEL`, `AUDIOS_AUTH`, `AUDIOS_TOTP_KEY_FILE` or `AUDIOS_SMTP_PASSWORD_FILE` explicitly in the service's `environment` when needed. Mount any required files read-only. Change host storage paths in `volumes` and the published port in `ports`. If you change `AUDIOS_PORT` inside the container, update the port mapping too.

## Authentication and reverse proxies

Create the login before allowing other devices to connect. See [two-factor authentication](two-factor-authentication.md) and [email notifications](email-notifications.md) for optional integrations. Regenerating the feed token under **Settings → Account** invalidates all existing subscription URLs.

If you use a reverse proxy, keep the dashboard and API protected. For HTTPS, set `AUDIOS_PUBLIC_URL` to the address podcast clients use, `AUDIOS_ALLOWED_ORIGIN` to the dashboard origin, and `AUDIOS_SECURE_COOKIES=true`. Only set `AUDIOS_AUTH=disabled` when the proxy enforces authentication and clients cannot bypass it. Allow podcast apps to reach `/p/*` using the feed token without an interactive login. Preserve `Range` requests so playback can seek. The optional `/healthz` endpoint reports server health.

## Upgrading from Hushcast

Back up first. Stop the previous container before starting Audiós. Keep the same config and data volumes, public URL and secret files to preserve subscriptions, account settings and recovery codes. Existing installs continue using `hushcast.db` in place. New installs create `audios.db`. Leave the database filename unchanged.

The app accepts older `HUSHCAST_*` names. Within each configuration source, `AUDIOS_*` takes precedence. The Compose service is now `audios`. If you override the startup command, use `audios.main:app`.

## Development

For a source checkout, install [uv](https://docs.astral.sh/uv/), Node 24 and FFmpeg. Run the backend from the repository root in one terminal.

```bash
uv sync
uv run pytest
AUDIOS_ALLOWED_ORIGIN=http://localhost:5173 uv run uvicorn audios.main:app --reload --port 4874
```

Start the Vite frontend in another terminal. Open `http://localhost:5173`. Vite proxies `/api` and `/p` to the backend.

```bash
cd frontend
npm ci
npm run dev
```

The database migrates on startup. After changing `models.py`, generate a migration against a development database and commit it with the model change.

```bash
uv run alembic revision --autogenerate -m "describe the change"
uv run alembic upgrade head
```
