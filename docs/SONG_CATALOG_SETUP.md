# SargamStar licensed song catalog

The app reads active songs from `public.song_catalog`. There are intentionally no seeded commercial songs: a track must have an audio file and documented usage rights before it is made visible.

## Add a licensed song

1. In Supabase Storage, open the private `song-catalog` bucket.
2. Upload the instrumental/backing track. Keep the object path, for example `licensed/example-song.mp3`.
3. In the Supabase SQL editor, insert a catalog row with the exact object path and the license details:

```sql
insert into public.song_catalog (
  title,
  artist_name,
  language,
  duration_seconds,
  audio_path,
  lyrics_lrc,
  license_name,
  license_url,
  is_active
) values (
  'Track title',
  'Artist name',
  'Hindi',
  210,
  'licensed/example-song.mp3',
  null,
  'License name',
  'https://license-provider.example/terms',
  true
);
```

Replace every example value with the real metadata and license URL. Only set `is_active = true` after confirming that the license permits the intended karaoke, recording, mixing, and user-generated-content use.

## Lyrics

- Store synchronized lyrics as standard `.lrc` text in `lyrics_lrc`.
- Leave it `NULL` if the lyrics are not licensed or not available. The karaoke screen then displays its honest unavailable state.
- Do not copy commercial song lyrics into the catalog without permission.

## Security

- The catalog table has Row Level Security enabled. Anonymous and signed-in users can read active rows only.
- The Storage bucket is private. Audio is delivered through short-lived signed URLs, and the Storage read policy checks that the matching catalog row is active.
- Public clients cannot insert, update, or delete catalog rows. Manage catalog metadata from the Supabase dashboard/SQL editor; never put a service-role key in the Flutter app.
