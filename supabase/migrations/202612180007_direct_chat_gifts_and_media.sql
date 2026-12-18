-- Private one-to-one chat media and gift message support.
alter table public.direct_messages
  add column if not exists message_type text not null default 'text',
  add column if not exists media_path text,
  add column if not exists media_mime_type text,
  add column if not exists gift_data jsonb not null default '{}'::jsonb;
alter table public.direct_messages drop constraint if exists direct_messages_message_type_check;
alter table public.direct_messages add constraint direct_messages_message_type_check
  check (message_type in ('text','image','video','gift'));
create index if not exists direct_messages_conversation_created_idx
  on public.direct_messages(sender_id, recipient_id, created_at);
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('direct-message-media','direct-message-media',false,52428800,
 array['image/jpeg','image/png','image/webp','image/gif','video/mp4','video/quicktime','video/webm'])
on conflict(id) do update set public=false,file_size_limit=52428800,allowed_mime_types=excluded.allowed_mime_types;
drop policy if exists "Direct chat participants upload media" on storage.objects;
create policy "Direct chat participants upload media" on storage.objects
 for insert to authenticated with check (
  bucket_id='direct-message-media'
  and (storage.foldername(name))[1]=(select auth.uid())::text
  and (storage.foldername(name))[2] is not null
 );
drop policy if exists "Direct chat participants read media" on storage.objects;
create policy "Direct chat participants read media" on storage.objects
 for select to authenticated using (
  bucket_id='direct-message-media'
  and ((storage.foldername(name))[1]=(select auth.uid())::text
    or (storage.foldername(name))[2]=(select auth.uid())::text)
 );
create or replace function public.process_direct_message_gift(
 p_sender uuid,p_recipient uuid,p_gift_code text,p_quantity integer default 1
) returns jsonb language plpgsql security definer set search_path='' as $$
declare v_result jsonb; v_sender_name text; v_gift_name text;
begin
 if coalesce(auth.jwt()->>'role','') <> 'service_role' then raise exception 'Not allowed'; end if;
 if p_sender is null or p_recipient is null or p_sender=p_recipient then raise exception 'Invalid chat recipient'; end if;
 if exists(select 1 from public.user_blocks b where
   (b.blocker_id=p_sender and b.blocked_id=p_recipient) or
   (b.blocker_id=p_recipient and b.blocked_id=p_sender)) then
   raise exception 'Messaging is unavailable because one user has blocked the other';
 end if;
 v_result:=public.process_virtual_gift(p_sender,p_recipient,null,p_gift_code,p_quantity,'direct_message',p_recipient);
 select coalesce(display_name,'Singer') into v_sender_name from public.profiles where id=p_sender;
 select name into v_gift_name from public.gifts where gift_code=p_gift_code;
 insert into public.direct_messages(sender_id,recipient_id,body,message_type,gift_data)
 values(p_sender,p_recipient,coalesce(v_sender_name,'Singer')||' sent you '||p_quantity||' × '||coalesce(v_gift_name,p_gift_code),
  'gift',jsonb_build_object('gift_code',p_gift_code,'gift_name',coalesce(v_gift_name,p_gift_code),'quantity',p_quantity,'gift_id',v_result->>'gift_id','gift_star_value',v_result->'gift_star_value'));
 return v_result;
end; $$;
revoke all on function public.process_direct_message_gift(uuid,uuid,text,integer) from public,anon,authenticated;
grant execute on function public.process_direct_message_gift(uuid,uuid,text,integer) to service_role;
