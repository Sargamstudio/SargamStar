drop policy if exists "Direct chat sender deletes own media" on storage.objects;
create policy "Direct chat sender deletes own media" on storage.objects
 for delete to authenticated using (
  bucket_id='direct-message-media'
  and (storage.foldername(name))[1]=(select auth.uid())::text
 );