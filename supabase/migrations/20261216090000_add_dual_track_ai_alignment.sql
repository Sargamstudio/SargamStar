-- Dual-track uploads and AI forced alignment metadata.
alter table public.song_catalog
  add column if not exists original_audio_path text,
  add column if not exists plain_lyrics text,
  add column if not exists sync_status text not null default 'pending'
    check (sync_status in ('pending','processing','ready','failed')),
  add column if not exists pitch_map jsonb not null default '[]'::jsonb,
  add column if not exists aligned_lyrics jsonb not null default '[]'::jsonb,
  add column if not exists alignment_error text,
  add column if not exists alignment_started_at timestamptz,
  add column if not exists alignment_updated_at timestamptz;

create index if not exists song_catalog_sync_queue_idx
  on public.song_catalog (created_at)
  where sync_status = 'processing' and alignment_started_at is null;

-- Existing public song rows remain readable under their existing RLS policies.
-- Worker uses a server-only service key; never expose it in Flutter or web JS.
