-- Keep the live Supabase song-upload schema reproducible for new environments.
alter table public.song_catalog
  add column if not exists category text not null default 'Hindi',
  add column if not exists source text not null default 'catalog',
  add column if not exists uploaded_by uuid references auth.users(id) on delete set null,
  add column if not exists copyright_notice text not null default '';

grant insert on public.song_catalog to authenticated;

do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'song_catalog'
      and policyname = 'Users submit licensed songbook tracks'
  ) then
    create policy "Users submit licensed songbook tracks"
      on public.song_catalog
      for insert
      to authenticated
      with check (
        uploaded_by = (select auth.uid())
        and is_active = true
        and char_length(btrim(title)) between 1 and 120
        and char_length(btrim(artist_name)) between 1 and 120
        and char_length(btrim(license_name)) between 1 and 120
        and license_url ~ '^https?://'
      );
  end if;
end
$$;

update storage.buckets
set allowed_mime_types = array[
  'audio/mpeg', 'audio/mp4', 'audio/wav', 'audio/aac', 'audio/ogg',
  'audio/flac', 'image/jpeg', 'image/png', 'image/webp'
]
where id = 'song-catalog';

do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'storage'
      and tablename = 'objects'
      and policyname = 'Authenticated users upload own songbook files'
  ) then
    create policy "Authenticated users upload own songbook files"
      on storage.objects
      for insert
      to authenticated
      with check (
        bucket_id = 'song-catalog'
        and (storage.foldername(name))[1] = (select auth.uid())::text
      );
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'storage'
      and tablename = 'objects'
      and policyname = 'Users delete own unreferenced songbook files'
  ) then
    create policy "Users delete own unreferenced songbook files"
      on storage.objects
      for delete
      to authenticated
      using (
        bucket_id = 'song-catalog'
        and (storage.foldername(name))[1] = (select auth.uid())::text
      );
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'storage'
      and tablename = 'objects'
      and policyname = 'Active song covers are readable'
  ) then
    create policy "Active song covers are readable"
      on storage.objects
      for select
      to anon, authenticated
      using (
        bucket_id = 'song-catalog'
        and exists (
          select 1 from public.song_catalog as song
          where song.cover_path = storage.objects.name
            and song.is_active = true
        )
      );
  end if;
end
$$;
