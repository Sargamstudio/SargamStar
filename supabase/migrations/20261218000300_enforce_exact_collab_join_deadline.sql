create or replace function public.claim_party_collab_partner(p_session_id uuid,p_partner_singer_name text,p_partner_singer_avatar text)
returns boolean language plpgsql security definer set search_path=public as $$
declare v public.party_singing_sessions;
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 select * into v from public.party_singing_sessions where session_id=p_session_id for update;
 if found and not exists(select 1 from public.party_room_members where room_id=v.room_id and user_id=auth.uid()) then raise exception 'Room membership required'; end if;
 if not found or v.status<>'countdown_9s' or v.mode<>'collab' or v.partner_singer_id is not null
 or v.primary_singer_id=auth.uid() or now()>=v.countdown_start_time+interval '9 seconds' then return false; end if;
 update public.party_singing_sessions set partner_singer_id=auth.uid(),partner_singer_name=coalesce(nullif(p_partner_singer_name,''),'Singer'),
 partner_singer_avatar=p_partner_singer_avatar,updated_at=now() where session_id=p_session_id;
 return true;
end $$;
