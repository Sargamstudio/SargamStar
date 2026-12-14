create table public.song_catalog (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(btrim(title)) between 1 and 120),
  artist_name text not null check (char_length(btrim(artist_name)) between 1 and 120),
  language text not null default 'Hindi',
  duration_seconds integer not null check (duration_seconds > 0 and duration_seconds <= 3600),
  audio_path text not null unique,
  lyrics_lrc text,
  cover_path text,
  license_name text not null check (char_length(btrim(license_name)) between 1 and 120),
  license_url text not null check (license_url ~ '^https?://'),
  is_active boolean not null default false,
  created_at timestamptz not null default now()
);

create index song_catalog_active_title_idx
  on public.song_catalog (title)
  where is_active = true;

create index song_catalog_active_artist_idx
  on public.song_catalog (artist_name)
  where is_active = true;

alter table public.song_catalog enable row level security;

grant select on public.song_catalog to anon, authenticated;
revoke insert, update, delete on public.song_catalog from anon, authenticated;

create policy "Active licensed songs are readable"
  on public.song_catalog
  for select
  to anon, authenticated
  using (is_active = true);

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'song-catalog',
  'song-catalog',
  false,
  104857600,
  array['audio/mpeg', 'audio/mp4', 'audio/wav', 'audio/aac', 'audio/ogg', 'audio/flac']
)
on conflict (id) do update
set public = false,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

create policy "Active licensed song audio is readable"
  on storage.objects
  for select
  to anon, authenticated
  using (
    bucket_id = 'song-catalog'
    and exists (
      select 1
      from public.song_catalog as song
      where song.audio_path = storage.objects.name
        and song.is_active = true
    )
  );
