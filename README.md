<p align="center">
  <img src="frontend/public/icon-512.png" alt="Audiós logo" width="120" />
</p>

<h1 align="center">Audiós</h1>

Audiós is a self-hosted podcast ad remover. Add a show once, then subscribe to its private RSS feed in your podcast app. Audiós processes new episodes as they arrive.

<p align="center">
  <img src="docs/screenshots/dashboard.png" alt="Audiós library with four sample podcasts and a Copy feed URL button for each show" width="1000" />
</p>

## Getting started

**On your Mac**, WhisperMLX transcribes episodes. Audiós uses FFmpeg to cut the audio, saves the results and serves your private feeds. You can listen over home Wi-Fi without a public domain.

**Gemini handles ad detection separately.** It receives the full timestamped transcript, show and episode titles, and any detection hints. Audio stays local during processing. You also need internet access to download models, search the podcast directory and fetch episodes.

[Local setup](#1-start-whisper-on-your-mac) · [Gemini](#3-set-up-gemini-for-ad-detection) · [First episode](#4-process-your-first-episode) · [Listen on your phone](#5-listen-on-your-phone) · [Troubleshooting](#troubleshooting)

### What you need

- An **Apple Silicon Mac** with space for models and episodes. Keep the Mac awake while processing or streaming.
- [Docker Desktop](https://docs.docker.com/desktop/setup/install/mac-install/) running with a current version of Docker Compose.
- Git, [uv](https://docs.astral.sh/uv/) and FFmpeg. If you use [Homebrew](https://brew.sh/), run `brew install git uv ffmpeg`.
- A [Gemini API key](https://aistudio.google.com/apikey) for ad detection. Check your project's [usage limits](https://ai.google.dev/gemini-api/docs/rate-limits) and [pricing](https://ai.google.dev/gemini-api/docs/pricing).

These steps are for a fresh install. Existing Hushcast users should [read the upgrade notes](docs/advanced-setup.md#upgrading-from-hushcast) first.

### 1. Start Whisper on your Mac

In Terminal, install the [WhisperMLX service with resumable jobs](https://github.com/sepezz/whispermlx-asr-service/tree/1b7b1366b30b8bbe91b673fe7a8c1c651489e9d9). It runs directly on macOS so Whisper can use the Mac's GPU.

```bash
git clone https://github.com/sepezz/whispermlx-asr-service.git
cd whispermlx-asr-service
git switch --detach 1b7b1366b30b8bbe91b673fe7a8c1c651489e9d9
uv sync --python 3.13 --frozen
DEVICE=cpu PRELOAD_MODEL=large-v3-turbo uv run --frozen uvicorn app.main:app --host 127.0.0.1 --port 9001
```

`DEVICE=cpu` moves supporting tasks off the GPU. Whisper itself still runs on Apple Silicon. Wait for the model to download and check that [Whisper health](http://127.0.0.1:9001/health) says `healthy`. **Leave this window open.**

### 2. Start Audiós and connect local Whisper

In a **second Terminal window**, run these commands as your regular user. The [Compose override](docs/compose.gemini.yaml) keeps the app private to your Mac during setup.

```bash
git clone https://github.com/sepezz/audios.git
cd audios
cp docs/compose.gemini.yaml docker-compose.override.yml
printf 'PUID=%s\nPGID=%s\n' "$(id -u)" "$(id -g)" > .env
mkdir -m 700 secrets
touch secrets/gemini_api_key
chmod 600 secrets/gemini_api_key
open -e secrets/gemini_api_key
```

TextEdit opens an empty file for Gemini. Paste just the API key on one line and save. Keep the filename `gemini_api_key` with no extension. Docker mounts this file read-only for step 3. In the same Terminal window, start Audiós.

```bash
docker compose up -d --build --wait
```

Open [Audiós on your Mac](http://localhost:4874). Enter a username, choose and confirm a password, then click **Create login**.

In **Settings → Transcription**, enter the following values.

| Field | Value |
|---|---|
| Base URL | `http://host.docker.internal:9001/v1` |
| Model | `large-v3-turbo` |
| API key | Leave blank |
| Word timestamps | On |
| Diarize speakers | Off |

Choose **Test connection**, then **Save settings**. Use [`host.docker.internal`](https://docs.docker.com/desktop/features/networking/networking-how-tos/) here because `localhost` inside Docker points back to the container.

### 3. Set up Gemini for ad detection

In **Settings → Ad detection**, change **Mode** from **Legacy local detection and verification** to **Whole episode inventory**. Check these fields under **Whole episode provider**.

| Field | Value |
|---|---|
| Base URL | `https://generativelanguage.googleapis.com/v1beta/openai` |
| Model | `gemini-3.8-flash` or a [compatible model](https://ai.google.dev/gemini-api/docs/models) available to your project |
| API key file path | `/run/secrets/gemini_api_key` |

Keep the HTTPS endpoint and the key file path. Set quota safeguards at or below your project's limits and click **Save settings**. Gemini checks the whole transcript in one request. Legacy verification is skipped.

**Test connection** under **Ad detection (LLM)** tests only the legacy provider. Skip that section and use an episode to check Gemini.

### 4. Process your first episode

1. Go to **Podcasts → Add podcast**. Search by name or paste an RSS URL. Leave **Whitelisted** unchecked and select **Add podcast**.
2. On the show's page, choose a short episode and click **Process**. Existing episodes start as **skipped** so adding a show won't queue its entire archive.
3. Open the episode to follow transcription, ad detection and cutting. When it says **processed**, try **Download processed MP3** on the show's page.

Only processed episodes appear in the private feed. New episodes are queued automatically when Audiós next polls the show.

### 5. Listen on your phone

On a phone, `localhost` means the phone itself. Use your Mac’s local IP address instead. These steps assume a trusted home network and a podcast app that fetches RSS feeds directly.

1. Find the Mac's local IP address in **System Settings → Network → Wi-Fi → Details → TCP/IP**. The example below uses `192.168.1.50`. Use your Mac's address in both files.
2. From the `audios` directory, run `open -e docker-compose.override.yml .env`. In `docker-compose.override.yml`, remove the `# ` before the second port mapping and replace the example IP. Keep the indentation as shown in the file.

   ```yaml
   ports: !override
     - "127.0.0.1:4874:4874"
     - "192.168.1.50:4874:4874"
   ```

3. Add the following line to `.env`, keeping the existing `PUID` and `PGID` lines.

   ```dotenv
   AUDIOS_PUBLIC_URL=http://192.168.1.50:4874
   ```

4. Save both files and run `docker compose up -d --wait` in the `audios` directory. On the phone, join the same Wi-Fi and open `http://192.168.1.50:4874/healthz` with your Mac's IP. Look for `"ok":true`.
5. Refresh [Audiós on the Mac](http://localhost:4874). Click **Copy subscribe URL** on the show or **Copy feed URL** in the library. Add the link by URL in your podcast app. Look for the show with `[Audiós]` before its name.

**Keep the link private.** It contains a secret token and travels over unencrypted HTTP. Keep ports 4874 and 9001 off the public internet. Apps that fetch feeds through their own servers cannot reach a home network address.

**After a restart**, start Docker Desktop and run the last command in step 1 from the `whispermlx-asr-service` directory. Audiós restarts with Docker unless you stopped it manually.

## Troubleshooting

| Symptom | What to check |
|---|---|
| Compose rejects `!override` | Update Docker Desktop. Run commands from the `audios` directory with both Compose files present. |
| Whisper connection fails | Check [Whisper health](http://127.0.0.1:9001/health). Restart the last command in step 1 from `whispermlx-asr-service` if needed. Check the `/v1` suffix in Transcription. |
| Gemini key error | The file must be readable and non-empty. Check it with the command below. After replacing it, run `docker compose up -d --force-recreate --wait`. |
| Waiting for Gemini quota | Audiós resumes automatically when quota becomes available. See **Settings → Ad detection** for usage and reset times. |
| Feed is empty | Process one existing episode and wait for **processed**. Check title exclusions. |
| Phone cannot play an episode | Try the health URL from step 5. Check Wi-Fi, the Mac's IP address and the feed URL. Reserving the Mac's IP in your router prevents address changes. |

Check the Gemini file without displaying its contents. A successful check prints `Key file readable`.

```bash
docker compose exec --user audios audios sh -c 'test -r /run/secrets/gemini_api_key && test -s /run/secrets/gemini_api_key && echo "Key file readable"'
```

For startup problems, run `docker compose ps` and `docker compose logs --tail=50 audios`. Remove private URLs and credentials before sharing logs.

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
