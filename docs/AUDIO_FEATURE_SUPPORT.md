# SargamStar audio feature support

| Feature | Android | Web |
|---|---|---|
| Microphone recording | Supported | Supported by browser microphone permissions |
| Licensed backing-track playback | Supported through Supabase signed URLs | Supported through Supabase signed URLs |
| Synchronized LRC lyrics | Supported when a catalog row has licensed LRC text | Supported when a catalog row has licensed LRC text |
| Offline vocal effects | Supported by the existing native audio effects engine | Not enabled yet |
| Vocal + instrumental offline mix | Supported by the FFmpeg audio-only native package | Not enabled yet |
| Private cloud recordings/drafts | Supported | Supported while the browser recording is available for upload |
| Device-local drafts | Supported | Browser blob recordings are not persistent across reloads; use cloud drafts |

## Catalog status

The Supabase song_catalog table and private song-catalog Storage bucket are ready. The catalog currently has no active tracks. Add only audio files with a license that explicitly permits the app's karaoke, recording, mixing, and user-generated-content use. See [SONG_CATALOG_SETUP.md](SONG_CATALOG_SETUP.md) for the upload process.

## FFmpeg package

The app uses the LGPL audio-only ffmpeg_kit_flutter_new_audio package rather than the full GPL bundle. It is conditionally imported for native platforms; Web uses an explicit unsupported implementation instead of pretending FFmpeg is available in browsers.
