create or replace function public.advance_party_singing_session(p_session_id uuid)
returns text language plpgsql security definer set search_path=public as $$
declare v public.party_singing_sessions;
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 select * into v from public.party_singing_sessions where session_id=p_session_id for update;
 if not found then return 'missing'; end if;
 if not exists(select 1 from public.party_room_members where room_id=v.room_id and user_id=auth.uid()) then raise exception 'Room membership required'; end if;
 if v.status='countdown_9s' and now()>=v.countdown_start_time+interval '9 seconds' then
  update public.party_singing_sessions set status='singing',
   mode=case when partner_singer_id is null then 'solo' else 'collab' end,
   singing_started_at=now(),updated_at=now()
  where session_id=p_session_id returning * into v;
  return v.status;
 end if;
 if v.status='singing' and v.singing_started_at is not null and now()>=v.singing_started_at+make_interval(secs=>v.duration_seconds) then
  update public.party_singing_sessions set status='ended',ended_at=now(),updated_at=now() where session_id=p_session_id;
  return 'ended';
 end if;
 return v.status;
end $$;
revoke all on function public.advance_party_singing_session(uuid) from public,anon;
grant execute on function public.advance_party_singing_session(uuid) to authenticated;
