alter table public.reels add column if not exists audio_url text;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('reel-audio','reel-audio',true,104857600,array['audio/mpeg','audio/mp4','audio/aac','audio/wav','audio/ogg','audio/flac'])
on conflict(id) do update set public=true,file_size_limit=104857600,allowed_mime_types=excluded.allowed_mime_types;
drop policy if exists "public reel audio read" on storage.objects;
create policy "public reel audio read" on storage.objects for select to anon,authenticated using(bucket_id='reel-audio');
drop policy if exists "upload own reel audio" on storage.objects;
create policy "upload own reel audio" on storage.objects for insert to authenticated with check(bucket_id='reel-audio' and (storage.foldername(name))[1]=(select auth.uid())::text);
