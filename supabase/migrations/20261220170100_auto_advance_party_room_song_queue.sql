-- Automatically schedule the next queued singer after an authorized finish.
-- The trigger runs only after a requester or room host completes their own row.
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create or replace function private.advance_party_room_song_queue()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  next_song_id uuid;
begin
  if old.status is not distinct from new.status or new.status <> 'completed' then
    return new;
  end if;

  if auth.uid() is null
     or not (
       new.requested_by = (select auth.uid())
       or exists (
         select 1
         from public.party_rooms r
         where r.id = new.room_id
           and r.host_id = (select auth.uid())
       )
     ) then
    return new;
  end if;

  perform pg_advisory_xact_lock(hashtext(new.room_id::text));

  select q.id
    into next_song_id
  from public.party_room_songs q
  where q.room_id = new.room_id
    and q.status = 'queued'
    and q.playback_started_at is null
  order by q.created_at asc, q.id asc
  limit 1
  for update;

  if next_song_id is not null then
    update public.party_room_songs
       set playback_started_at = clock_timestamp() + interval '5 seconds'
     where id = next_song_id
       and room_id = new.room_id
       and status = 'queued'
       and playback_started_at is null;
  end if;

  return new;
end;
$function$;

revoke all on function private.advance_party_room_song_queue() from public, anon, authenticated;

drop trigger if exists advance_party_room_song_queue_after_finish
  on public.party_room_songs;

create trigger advance_party_room_song_queue_after_finish
after update of status on public.party_room_songs
for each row
when (old.status is distinct from new.status and new.status = 'completed')
execute function private.advance_party_room_song_queue();
