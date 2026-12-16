# Sargam Star AI lyric alignment worker

The Flutter and web uploaders write dual-track audio into the existing private
Supabase Storage bucket `song-catalog` and insert a `song_catalog` row. Plain
lyrics are stored in `plain_lyrics` with `sync_status = processing`.

## Runtime

WhisperX, PyTorch, Demucs and librosa are native ML/audio dependencies. They
must run in a trusted long-lived CPU/GPU worker; they are not suitable for a
Supabase Edge Function's constrained Deno runtime.

Use Python 3.11 on a Linux host. Install system audio dependencies (ffmpeg),
then:

```bash
python -m venv .venv
. .venv/bin/activate
pip install -r workers/requirements.txt
export SUPABASE_URL="https://YOUR_PROJECT_REF.supabase.co"
export SUPABASE_SERVICE_ROLE_KEY="YOUR_SERVER_ONLY_SECRET_KEY"
python workers/align_lyrics_worker.py
```

Never put the service-role/secret key in Flutter, the web portal, GitHub Pages,
or a client-side environment variable. Store it in the worker host's secret
manager. Keep the Storage bucket and song catalog policies restricted as they
are now.

## Processing

1. Worker claims rows with `sync_status = processing`.
2. It uses `original_audio_path` when supplied. Otherwise Demucs attempts to
   isolate a vocal stem from the karaoke track.
3. WhisperX forced-aligns the uploader's exact text and emits per-line
   `start_ms` / `end_ms`, plus millisecond LRC start markers.
4. librosa PYIN emits a compact reference `pitch_map` of time (ms), MIDI note
   and confidence.
5. Worker writes `auto_synced_lrc`, `aligned_lyrics`, `pitch_map` and
   `sync_status = ready`. Unreliable alignments are marked `failed`; the
   app does not invent evenly-spaced timestamps.

## Important limits

- An original vocal master is strongly recommended. Demucs cannot reliably
  recover vocals from every already-instrumental/karaoke mix.
- Forced alignment is language/model dependent. Review low-confidence songs
  before publishing them as fully synchronized.
- The pitch map is the reference vocal's contour, not a live singer score.
  Live mic pitch scoring needs a separate low-latency microphone pitch stream
  and must be implemented per platform without opening a second competing mic
  capture (especially in the existing LiveKit Party Room path).
