# Advanced setup for Audiós

[Return to the local setup guide](../README.md#getting-started)

## Use an existing transcription server

If you already run local Whisper, follow [step 1](../README.md#1-start-audiós-in-docker) without the `echo 'COMPOSE_PROFILES=whisper'` line. That [profile](https://docs.docker.com/compose/how-tos/profiles/) starts the optional Speaches container. Skip its model download in step 2.

In **Settings → Transcription**, use the server's model ID and API key if required. The server must accept OpenAI-compatible `POST /audio/transcriptions` requests with `response_format=verbose_json` and return timestamped segments or words. Turn on **Word timestamps** if supported. Resumable jobs are optional.

| Where the server runs | Example base URL from Audiós |
|---|---|
| Another service named `whisper` on the same Compose network | `http://whisper:8000/v1` |
| Directly on the computer running [Docker Desktop](https://docs.docker.com/desktop/features/networking/networking-how-tos/) | `http://host.docker.internal:9001/v1` |
| Another computer on your trusted home network | `http://192.168.1.60:9001/v1` |

Use your server's actual address, port and API prefix. Audiós adds `/audio/transcriptions` to the base URL. Keep the service private because Audiós sends it episode audio. Choose **Test connection**, then **Save settings**. Continue with [ad detection](../README.md#3-set-up-gemini-for-ad-detection).

### WhisperMLX on Apple Silicon

This option runs Whisper on the Mac's GPU and supports resumable transcription. It requires an Apple Silicon Mac, Docker Desktop, Git, [uv](https://docs.astral.sh/uv/) and FFmpeg on macOS. With [Homebrew](https://brew.sh/), run `brew install git uv ffmpeg`.

In a separate Terminal window, install this version of the [WhisperMLX service with resumable jobs](https://github.com/sepezz/whispermlx-asr-service/tree/1b7b1366b30b8bbe91b673fe7a8c1c651489e9d9).

```bash
git clone https://github.com/sepezz/whispermlx-asr-service.git
cd whispermlx-asr-service
git switch --detach 1b7b1366b30b8bbe91b673fe7a8c1c651489e9d9
uv sync --python 3.13 --frozen
DEVICE=cpu PRELOAD_MODEL=large-v3-turbo uv run --frozen uvicorn app.main:app --host 127.0.0.1 --port 9001
```

`DEVICE=cpu` moves supporting tasks off the GPU. Whisper itself still uses the Mac's GPU. Wait for the model to download and check that [Whisper health](http://127.0.0.1:9001/health) says `healthy`. **Leave this window open.**

Follow the [existing server instructions](#use-an-existing-transcription-server) with `http://host.docker.internal:9001/v1`, model `large-v3-turbo`, a blank API key, **Word timestamps** on and **Diarize speakers** off. After a reboot, run the last command again from `whispermlx-asr-service`.

## Local ad detection

To use your own local language model, leave the key file in [step 1](../README.md#1-start-audiós-in-docker) empty. The example mounts the file even when Gemini is unused. Replace step 3 with these settings.

1. Keep **Settings → Ad detection → Mode** on **Legacy local detection and verification**.
2. Under **Ad detection (LLM)**, replace the default external base URL with your local OpenAI-compatible chat server's base URL. Enter its model and any required key.
3. Choose **Test connection**. Decide whether to enable **Verify candidate ads before cutting** and click **Save settings**. This mode ignores **Whole episode provider**.
4. Continue with [your first episode](../README.md#4-process-your-first-episode).

## Manage a server over SSH

If Docker runs on a server with SSH access, run this command **on your own computer**. Substitute your SSH username and server address.

```bash
ssh -N -L 127.0.0.1:4874:127.0.0.1:4874 user@server
```

Keep the SSH connection open while using [the dashboard](http://localhost:4874). This keeps the browser origin at `http://localhost:4874`. For phones, use the [home network instructions](../README.md#5-listen-on-your-phone) with the server's network address.

## Storage and configuration

The [base Compose file](../docker-compose.yml) maps `./config` to `/config` for the database and settings, and `./data` to `/data` for audio, transcripts and scratch files. Preserve both directories and your secrets across updates. The optional Whisper service caches downloaded models in the `whisper-models` Docker volume. Follow the [SQLite backup instructions](sqlite-maintenance.md) before moving data.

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

To run Audiós outside Docker for development, install [uv](https://docs.astral.sh/uv/), Node 24 and FFmpeg. Run the backend from the repository root in one terminal.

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
