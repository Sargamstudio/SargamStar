-- Additive only: preserve all existing song, lyric, pitch-map and recording data.
alter table public.song_catalog
  add column if not exists vocal_sync_lines jsonb not null default '[]'::jsonb;

comment on column public.song_catalog.vocal_sync_lines is
  'Exact per-line vocal timing in milliseconds; each item stores lineIndex, text, vocalStartMs, vocalEndMs and targetPitchLevel.';
