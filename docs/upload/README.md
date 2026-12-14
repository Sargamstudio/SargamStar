# Sargam Star Songbook Upload & Import

## Upload portal URL

After the latest GitHub Pages deployment completes, the portal is available at:

`https://sargamstudio.github.io/SargamStar/upload/`

Before using email magic links, add this exact URL to Supabase Dashboard → Authentication → URL Configuration → Redirect URLs:

`https://sargamstudio.github.io/SargamStar/upload/`

The portal uses the existing Supabase project and the publishable key. It does not use Firebase. Users must authenticate again in the external browser using the same Supabase account that opened the link; the `uid` query parameter is checked against the authenticated session and is never treated as proof of identity.

Uploads go to the private `song-catalog` bucket under `<auth.uid()>/...`. The song row is inserted into `public.song_catalog` with `source = user_upload`, `uploaded_by`, category, LRC, license reference and copyright notice. The shared realtime catalog is then consumed by Solo Songbook and Party Room.

## Bulk import

Use Node.js 20 or later:

```sh
cd scripts
npm install
export SUPABASE_URL="https://grimmzdwfozmqnnehzqt.supabase.co"
export SUPABASE_SERVICE_ROLE_KEY="YOUR_SERVER_ONLY_SERVICE_ROLE_KEY"
node import_indian_songs.js /absolute/path/to/songs-manifest.json --dry-run
node import_indian_songs.js /absolute/path/to/songs-manifest.json
```

Never put the service-role key in Flutter, JavaScript served to browsers, GitHub Pages, or this repository.

The manifest is a JSON array. Each item requires:
- `title`, `artist_name`, `language`, `category`
- `duration_seconds`
- `audio_file` (local MP3/M4A/WAV/AAC/OGG/FLAC path)
- `license_name`, `license_url`, `copyright_notice`

Optional:
- `lyrics_file` or `lyrics_lrc` (timestamped LRC)
- `cover_file` (JPG/PNG/WebP)

The importer validates the manifest, uploads audio/cover assets, inserts catalog metadata, and removes uploaded objects if the database insert fails. Run dry-run first.

## Rights requirement

Do not import a commercial recording, karaoke instrumental, composition, lyric text or cover art unless the uploader has the required rights for distribution, karaoke adaptation, streaming, lyric display and user recordings. A free-to-listen/download link is not sufficient. This repository deliberately does not seed fabricated audio URLs or copyrighted lyrics. The current database has only the two previously approved catalog rows; it does not contain 500 Hindi karaoke tracks yet.

## Current integration boundary

Party Room picker and Solo Songbook both read the same realtime `song_catalog`. Selecting **Sing** in a Party Room creates a queue row with song ID, audio path, artist, language, LRC and a UTC scheduled start time. Each room client uses that queue row to start local instrumental playback and follow LRC timestamps while LiveKit continues to carry microphone voice. This is synchronized by scheduled client playback; it is not a server-side mixed broadcast of the instrumental.
