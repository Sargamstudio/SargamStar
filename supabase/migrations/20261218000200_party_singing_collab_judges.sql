-- Additive Party Room collab sessions and free audience voting.
create table if not exists public.party_singing_sessions (
 session_id uuid primary key default gen_random_uuid(), room_id text not null,
 mode text not null check(mode in ('solo','collab')),
 primary_singer_id uuid not null, primary_singer_name text not null, primary_singer_avatar text,
 partner_singer_id uuid, partner_singer_name text, partner_singer_avatar text,
 song_title text not null,
 status text not null default 'waiting' check(status in ('waiting','countdown_9s','singing','ended')),
 countdown_start_time timestamptz, singing_started_at timestamptz, ended_at timestamptz,
 duration_seconds int not null default 180 check(duration_seconds between 1 and 3600),
 primary_votes int not null default 0 check(primary_votes>=0),
 partner_votes int not null default 0 check(partner_votes>=0),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 check(mode='collab' or partner_singer_id is null)
);
create index if not exists party_singing_sessions_room_status_idx on public.party_singing_sessions(room_id,status,created_at desc);
create table if not exists public.party_singing_votes(
 session_id uuid not null references public.party_singing_sessions(session_id) on delete cascade,
 user_id uuid not null, singer_id uuid not null, created_at timestamptz not null default now(),
 primary key(session_id,user_id)
);
alter table public.party_singing_sessions enable row level security;
alter table public.party_singing_votes enable row level security;
drop policy if exists "authenticated read singing sessions" on public.party_singing_sessions;
create policy "room members read singing sessions" on public.party_singing_sessions for select to authenticated
 using(exists(select 1 from public.party_room_members m where m.room_id=party_singing_sessions.room_id and m.user_id=auth.uid()::text));
drop policy if exists "authenticated read singing votes" on public.party_singing_votes;
create policy "room members read singing votes" on public.party_singing_votes for select to authenticated
 using(exists(select 1 from public.party_singing_sessions s join public.party_room_members m on m.room_id=s.room_id
 where s.session_id=party_singing_votes.session_id and m.user_id=auth.uid()::text));
revoke insert,update,delete on public.party_singing_sessions from anon,authenticated;
revoke insert,update,delete on public.party_singing_votes from anon,authenticated;

create or replace function public.create_party_singing_session(p_room_id text,p_mode text,p_primary_singer_name text,p_primary_singer_avatar text,p_song_title text,p_duration_seconds int default 180)
returns public.party_singing_sessions language plpgsql security definer set search_path=public as $$
declare v public.party_singing_sessions;
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 if not exists(select 1 from public.party_room_members where room_id=p_room_id and user_id=auth.uid()::text) then raise exception 'Join the room first'; end if;
 if p_mode not in ('solo','collab') then raise exception 'Invalid mode'; end if;
 insert into public.party_singing_sessions(room_id,mode,primary_singer_id,primary_singer_name,primary_singer_avatar,song_title,status,countdown_start_time,duration_seconds)
 values(p_room_id,p_mode,auth.uid(),coalesce(nullif(p_primary_singer_name,''),'Singer'),p_primary_singer_avatar,p_song_title,
 case when p_mode='collab' then 'countdown_9s' else 'singing' end,
 case when p_mode='collab' then now() else null end,greatest(1,least(coalesce(p_duration_seconds,180),3600)))
 returning * into v;
 if p_mode='solo' then update public.party_singing_sessions set singing_started_at=now() where session_id=v.session_id returning * into v; end if;
 return v;
end $$;

create or replace function public.claim_party_collab_partner(p_session_id uuid,p_partner_singer_name text,p_partner_singer_avatar text)
returns boolean language plpgsql security definer set search_path=public as $$
declare v public.party_singing_sessions;
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 select * into v from public.party_singing_sessions where session_id=p_session_id for update;
 if found and not exists(select 1 from public.party_room_members where room_id=v.room_id and user_id=auth.uid()::text) then raise exception 'Room membership required'; end if;
 if not found or v.status<>'countdown_9s' or v.mode<>'collab' or v.partner_singer_id is not null
 or v.primary_singer_id=auth.uid() or now()>v.countdown_start_time+interval '9 seconds' then return false; end if;
 update public.party_singing_sessions set partner_singer_id=auth.uid(),partner_singer_name=coalesce(nullif(p_partner_singer_name,''),'Singer'),
 partner_singer_avatar=p_partner_singer_avatar,updated_at=now() where session_id=p_session_id;
 return true;
end $$;

create or replace function public.advance_party_singing_session(p_session_id uuid)
returns text language plpgsql security definer set search_path=public as $$
declare v public.party_singing_sessions;
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 select * into v from public.party_singing_sessions where session_id=p_session_id for update;
 if not found then return 'missing'; end if;
 if not exists(select 1 from public.party_room_members where room_id=v.room_id and user_id=auth.uid()::text) then raise exception 'Room membership required'; end if;
 if v.status='countdown_9s' and now()>=v.countdown_start_time+interval '9 seconds' then
 update public.party_singing_sessions set status='singing',singing_started_at=now(),updated_at=now() where session_id=p_session_id; return 'singing'; end if;
 if v.status='singing' and v.singing_started_at is not null and now()>=v.singing_started_at+make_interval(secs=>v.duration_seconds) then
 update public.party_singing_sessions set status='ended',ended_at=now(),updated_at=now() where session_id=p_session_id; return 'ended'; end if;
 return v.status;
end $$;

create or replace function public.cast_party_singing_vote(p_session_id uuid,p_singer text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare v public.party_singing_sessions; target uuid;
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 select * into v from public.party_singing_sessions where session_id=p_session_id for update;
 if not found or v.status<>'singing' then raise exception 'Voting is closed'; end if;
 if not exists(select 1 from public.party_room_members where room_id=v.room_id and user_id=auth.uid()::text) then raise exception 'Room membership required'; end if;
 if v.singing_started_at is not null and now()>=v.singing_started_at+make_interval(secs=>v.duration_seconds) then
 update public.party_singing_sessions set status='ended',ended_at=now(),updated_at=now() where session_id=p_session_id; raise exception 'Performance ended'; end if;
 if auth.uid()=v.primary_singer_id or auth.uid()=v.partner_singer_id then raise exception 'Singers cannot vote'; end if;
 if p_singer='primary' then target:=v.primary_singer_id;
 elsif p_singer='partner' and v.mode='collab' and v.partner_singer_id is not null then target:=v.partner_singer_id;
 else raise exception 'Invalid singer'; end if;
 insert into public.party_singing_votes(session_id,user_id,singer_id) values(p_session_id,auth.uid(),target) on conflict(session_id,user_id) do nothing;
 if not found then raise exception 'Already voted for this performance'; end if;
 if target=v.primary_singer_id then update public.party_singing_sessions set primary_votes=primary_votes+1,updated_at=now() where session_id=p_session_id returning * into v;
 else update public.party_singing_sessions set partner_votes=partner_votes+1,updated_at=now() where session_id=p_session_id returning * into v; end if;
 return jsonb_build_object('primary_votes',v.primary_votes,'partner_votes',v.partner_votes,'voted_singer_id',target);
end $$;

create or replace function public.end_party_singing_session(p_session_id uuid)
returns boolean language plpgsql security definer set search_path=public as $$
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 update public.party_singing_sessions set status='ended',ended_at=coalesce(ended_at,now()),updated_at=now()
 where session_id=p_session_id and status<>'ended' and (primary_singer_id=auth.uid() or partner_singer_id=auth.uid());
 return found;
end $$;
grant execute on function public.create_party_singing_session(text,text,text,text,text,int) to authenticated;
grant execute on function public.claim_party_collab_partner(uuid,text,text) to authenticated;
grant execute on function public.advance_party_singing_session(uuid) to authenticated;
grant execute on function public.cast_party_singing_vote(uuid,text) to authenticated;
grant execute on function public.end_party_singing_session(uuid) to authenticated;

-- SECURITY DEFINER RPCs are authenticated-only, never callable by PUBLIC/anon.
revoke all on function public.create_party_singing_session(text,text,text,text,text,int) from public, anon;
revoke all on function public.claim_party_collab_partner(uuid,text,text) from public, anon;
revoke all on function public.advance_party_singing_session(uuid) from public, anon;
revoke all on function public.cast_party_singing_vote(uuid,text) from public, anon;
revoke all on function public.end_party_singing_session(uuid) from public, anon;

grant select on public.party_singing_sessions, public.party_singing_votes to authenticated;
do $$
begin
 if exists(select 1 from pg_publication where pubname='supabase_realtime')
 and not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='party_singing_sessions') then
  alter publication supabase_realtime add table public.party_singing_sessions;
 end if;
end $$;
