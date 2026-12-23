<p align="center">
  <img src="frontend/public/icon-512.png" alt="Audiós logo" width="120" />
</p>

<h1 align="center">Audiós</h1>

Audiós is a self-hosted podcast ad remover. Add a show once, then subscribe to its private RSS feed in your podcast app. Audiós processes new episodes as they arrive.

<p align="center">
  <img src="docs/screenshots/dashboard.png" alt="Audiós library with four sample podcasts and a Copy feed URL button for each show" width="1000" />
</p>

## Getting started

**Audiós runs in Docker on Linux, Windows and macOS.** This guide uses two containers on one computer. Audiós downloads episodes, cuts the audio with FFmpeg and serves private feeds. [Speaches](https://speaches.ai/installation/) runs Whisper locally on the CPU. No dedicated GPU is required.

**Gemini handles ad detection separately.** It receives the full timestamped transcript, show and episode titles, and any detection hints. The audio stays on your computer during processing. You also need internet access to download models, search for shows and fetch episodes.

[Docker setup](#1-start-audiós-in-docker) · [Local transcription](#2-connect-local-whisper) · [Gemini](#3-set-up-gemini-for-ad-detection) · [First episode](#4-process-your-first-episode) · [Phone subscriptions](#5-listen-on-your-phone) · [Troubleshooting](#troubleshooting)

### What you need

- An AMD64 (x86-64) or ARM64 computer with space for models and episodes. Keep it awake for processing and streaming.
- Git and a current [Docker installation with Compose](https://docs.docker.com/compose/install/). The containers include FFmpeg and Python.
- A [Gemini API key](https://aistudio.google.com/apikey) for this example. Check your project's [usage limits](https://ai.google.dev/gemini-api/docs/rate-limits) and [pricing](https://ai.google.dev/gemini-api/docs/pricing). You can also use [local ad detection](docs/advanced-setup.md#local-ad-detection).

| System | Where to run the commands |
|---|---|
| Linux | Use a terminal with Docker Engine and the Compose plugin. |
| Windows | Use Docker Desktop in Linux container mode with the [WSL 2 backend and integration](https://docs.docker.com/desktop/features/wsl/). Run the commands in your WSL terminal from your Linux home directory (`cd ~`). |
| macOS | Start Docker Desktop and use Terminal. [WhisperMLX on Apple Silicon](docs/advanced-setup.md#whispermlx-on-apple-silicon) is an optional alternative to CPU transcription. |

### 1. Start Audiós in Docker

These instructions are for a **fresh install**. If you're upgrading from Hushcast, [read the upgrade notes](docs/advanced-setup.md#upgrading-from-hushcast) first.

Run these commands as your regular user. The [Compose override](docs/compose.gemini.yaml) limits dashboard access to this computer during setup. The last line enables the Whisper container. Skip that line for [an existing transcription server](docs/advanced-setup.md#use-an-existing-transcription-server) or [WhisperMLX](docs/advanced-setup.md#whispermlx-on-apple-silicon).

```bash
git clone https://github.com/sepezz/audios.git
cd audios
cp docs/compose.gemini.yaml docker-compose.override.yml
printf 'PUID=%s\nPGID=%s\n' "$(id -u)" "$(id -g)" > .env
mkdir -m 700 secrets
touch secrets/gemini_api_key
chmod 600 secrets/gemini_api_key
echo 'COMPOSE_PROFILES=whisper' >> .env
```

Open `secrets/gemini_api_key` in a plain-text editor. Paste just the Gemini key on one line and save without a file extension. Docker mounts the file read-only in Audiós. If you're using local ad detection, leave the file empty.

Start the containers. Run this and all remaining Docker commands from the `audios` directory.

```bash
docker compose up -d --build --wait
```

Open [http://localhost:4874](http://localhost:4874) on the computer running Docker. Enter a username, choose and confirm a password, then click **Create login**. For a server without a browser, use an [SSH tunnel](docs/advanced-setup.md#manage-a-server-over-ssh).

### 2. Connect local Whisper

If you skipped the Whisper container, follow the [alternative transcription instructions](docs/advanced-setup.md#use-an-existing-transcription-server) and continue with step 3.

For the Docker example, [download the model](https://speaches.ai/usage/model-discovery/) once. This command asks the Whisper container to save it in a Docker volume.

```bash
docker compose exec -T audios curl -fsS -X POST http://whisper:8000/v1/models/Systran/faster-whisper-base
```

When the download finishes, open **Settings → Transcription** and enter these values.

| Field | Docker example |
|---|---|
| Base URL | `http://whisper:8000/v1` |
| Model | `Systran/faster-whisper-base` |
| API key | Leave blank |
| Word timestamps | On |
| Diarize speakers | Off |

Choose **Test connection**, then **Save settings**. The name `whisper` works [inside the Docker network](https://docs.docker.com/compose/how-tos/networking/). In a container, `localhost` points back to that same container.

### 3. Set up Gemini for ad detection

In **Settings → Ad detection**, change **Mode** from **Legacy local detection and verification** to **Whole episode inventory**. Check these fields under **Whole episode provider**.

| Field | Value |
|---|---|
| Base URL | `https://generativelanguage.googleapis.com/v1beta/openai` |
| Model | `gemini-3.8-flash` (the app default) or a [compatible model](https://ai.google.dev/gemini-api/docs/models) your project can use |
| API key file path | `/run/secrets/gemini_api_key` |

Set **Gemini local quota safeguards** at or below your project's limits and click **Save settings**. This mode checks the full transcript in a single pass and skips legacy verification.

**Test connection** under **Ad detection (LLM)** tests only the legacy provider. Skip that section and use an episode to check Gemini.

### 4. Process your first episode

1. Go to **Podcasts → Add podcast**. Search by name or paste an RSS URL. Leave **Whitelisted** unchecked and select **Add podcast**.
2. On the show's page, choose a short episode and click **Process**. Existing episodes start as **skipped** so adding a show won't queue its entire archive.
3. Open the episode to follow transcription, ad detection and cutting. When it says **processed**, try **Download processed MP3** on the show's page.

Only processed episodes appear in the private feed. New episodes are queued automatically when Audiós next polls the show.

### 5. Listen on your phone

For a trusted home network, use a podcast app that fetches private RSS feeds directly. Apps that rely on cloud servers to fetch feeds cannot reach your home network address.

1. Find the computer running Docker in your router's connected devices. Use its **local IPv4 address** everywhere you see `192.168.1.50` below. On Windows, use the Windows computer's network address. Reserving the address in your router helps keep subscription links working.
2. In `docker-compose.override.yml`, uncomment the second port mapping and replace the example IP. Keep the existing indentation.

   ```yaml
   ports: !override
     - "127.0.0.1:4874:4874"
     - "192.168.1.50:4874:4874"
   ```

3. Add this line to `.env`, keeping all existing lines.

   ```dotenv
   AUDIOS_PUBLIC_URL=http://192.168.1.50:4874
   ```

4. Save both files and run `docker compose up -d --wait`. Join the same home network on your phone and open `http://192.168.1.50:4874/healthz` with your computer's IP. Look for `"ok":true`.
5. Refresh [the dashboard](http://localhost:4874) on your computer. Click **Copy subscribe URL** on the show or **Copy feed URL** in the library. Add that link by URL in your podcast app. Look for the show with `[Audiós]` before its name.

**Keep the link private.** It contains a secret token and travels over unencrypted HTTP. Keep the dashboard and transcription service off the public internet. Continue managing Audiós at `http://localhost:4874` on your computer.

## Troubleshooting

| Symptom | What to check |
|---|---|
| Compose rejects `!override` | Update [Docker Compose](https://docs.docker.com/reference/compose-file/merge/#replace-value). Run commands from `audios` with both Compose files present. |
| Whisper connection fails | Run `docker compose ps`. For Docker transcription, check that `whisper` is healthy and the URL matches step 2. If missing, check `COMPOSE_PROFILES=whisper` in `.env` and run `docker compose up -d --wait`. |
| Model missing | Repeat the model download in step 2 and check that the model ID matches. |
| Transcription times out | For long episodes on a slower CPU, increase **Settings → Transcription → Timeout (s)** and save. |
| Gemini key error | Check the file with the command below. After replacing it, run `docker compose up -d --force-recreate --wait audios`. |
| Waiting for Gemini quota | Audiós resumes automatically when quota becomes available. See **Settings → Ad detection** for usage and reset times. |
| Feed is empty | Process one existing episode and wait for **processed**. Check title exclusions. |
| Phone cannot play an episode | Try the health URL from step 5. Check the host firewall, Wi-Fi and IP address. Copy the feed link again if it still contains `localhost`. |

Check the Gemini file without displaying its contents. A successful check prints `Key file readable`.

```bash
docker compose exec --user audios audios sh -c 'test -r /run/secrets/gemini_api_key && test -s /run/secrets/gemini_api_key && echo "Key file readable"'
```

After a reboot, the example containers restart when Docker starts unless you stopped them manually. Run `docker compose logs --tail=50` to inspect startup problems. Remove private URLs and credentials before sharing logs.

## Review and correct cuts

Open an episode to inspect its processing stages and transcript. Mark missed ads or restore show content, then choose **Reprocess → Re-remove ads** to apply the edits. **Distill hints** can send corrections to Gemini to suggest guidance for future episodes. Review suggestions before saving them.

<p align="center">
  <img src="docs/screenshots/episode-progress.png" alt="Sample episode with original duration, time removed and processing stages" width="1000" />
</p>

<p align="center">
  <img src="docs/screenshots/transcript.png" alt="Sample transcript with flagged ad blocks and an overview for jumping between them" width="1000" />
</p>

### Automatically exclude episodes

Open a show and expand **Feed settings**. Enter one phrase per line under **Exclude episode titles containing**, then click **Save**. A match such as `Bonus episode` or `Trailer` ignores capitalisation and hides both existing and future matches from the feed. Remove a phrase and save to allow those episodes again.

## More guides

[Advanced setup and local alternatives](docs/advanced-setup.md) · [Two-factor authentication](docs/two-factor-authentication.md) · [Email alerts](docs/email-notifications.md) · [Database backups](docs/sqlite-maintenance.md) · [Development](docs/advanced-setup.md#development)

## Upstream

Audiós is based on [msitt/hushcast](https://github.com/msitt/hushcast). The [public mirror](https://github.com/sepezz/audios) is updated from checked source after CI passes.

## License

[AGPL-3.0](LICENSE)
