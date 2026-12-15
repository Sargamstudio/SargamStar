-- Allow signed-in users to publish simple in-app karaoke uploads.
-- No license fields are collected in the upload UI; legacy catalog metadata remains optional.
alter table public.song_catalog
  alter column license_name drop not null,
  alter column license_url drop not null,
  add column if not exists uploaded_by_name text,
  add column if not exists artist_lowercase text generated always as (lower(btrim(artist_name))) stored;

drop policy if exists "Users submit licensed songbook tracks" on public.song_catalog;

create policy "Signed-in users publish their own karaoke uploads"
  on public.song_catalog
  for insert
  to authenticated
  with check (
    uploaded_by = (select auth.uid())
    and is_active = true
    and source = 'user_upload'
    and char_length(btrim(title)) between 1 and 120
    and char_length(btrim(artist_name)) between 1 and 120
  );

create index if not exists song_catalog_uploaded_title_idx
  on public.song_catalog (title_lowercase)
  where is_active = true;

create index if not exists song_catalog_uploaded_artist_idx
  on public.song_catalog (artist_lowercase)
  where is_active = true;
