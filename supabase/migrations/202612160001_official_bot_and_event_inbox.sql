-- Additive messaging extension. Existing app tables and services are preserved.
alter table public.official_events add column if not exists banner_url text;
create table if not exists public.official_bot_messages (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references auth.users(id) on delete cascade,
 message_type text not null default 'text' check(message_type in ('welcome','event','text','reply')),
 body text not null, payload jsonb not null default '{}'::jsonb,
 created_at timestamptz not null default now(), read_at timestamptz
);
create index if not exists official_bot_messages_user_created_idx on public.official_bot_messages(user_id,created_at desc);
create table if not exists public.event_banner_dismissals(
 user_id uuid not null references auth.users(id) on delete cascade,
 event_id uuid not null references public.official_events(id) on delete cascade,
 dismissed_at timestamptz not null default now(),primary key(user_id,event_id)
);
alter table public.official_bot_messages enable row level security;
alter table public.event_banner_dismissals enable row level security;
drop policy if exists "Users read own official bot messages" on public.official_bot_messages;
create policy "Users read own official bot messages" on public.official_bot_messages for select to authenticated using((select auth.uid())=user_id);
drop policy if exists "Users mark own official bot messages read" on public.official_bot_messages;
create policy "Users mark own official bot messages read" on public.official_bot_messages for update to authenticated using((select auth.uid())=user_id) with check((select auth.uid())=user_id);
drop policy if exists "Users send messages to official bot" on public.official_bot_messages;
create policy "Users send messages to official bot" on public.official_bot_messages for insert to authenticated with check((select auth.uid())=user_id and message_type='text');
drop policy if exists "Users manage own event banner dismissals" on public.event_banner_dismissals;
create policy "Users manage own event banner dismissals" on public.event_banner_dismissals for all to authenticated using((select auth.uid())=user_id) with check((select auth.uid())=user_id);
create or replace function public.sargam_create_welcome_bot_message() returns trigger language plpgsql security definer set search_path=public as $$
declare v_name text;
begin
 v_name:=coalesce(nullif(new.display_name,''),nullif(new.username,''),'Singer');
 insert into public.official_bot_messages(user_id,message_type,body,payload)
 values(new.id,'welcome','🎵 Welcome to Sargam Star, '||v_name||'! Sing your favorite Hindi & Indian songs, join live Party Rooms, and win daily coins!',jsonb_build_object('button_label','Start Singing / Explore','action','home'));
 return new;
end;$$;
drop trigger if exists profiles_send_sargam_welcome on public.profiles;
create trigger profiles_send_sargam_welcome after insert on public.profiles for each row execute function public.sargam_create_welcome_bot_message();
create or replace function public.sargam_broadcast_official_event() returns trigger language plpgsql security definer set search_path=public as $$
begin
 if new.status='open' and (tg_op='INSERT' or old.status is distinct from new.status) then
  insert into public.official_bot_messages(user_id,message_type,body,payload)
  select u.id,'event','🎉 New Event: '||new.title||' — '||coalesce(new.description,''),jsonb_build_object('event_id',new.id,'title',new.title,'description',new.description,'banner_url',new.banner_url,'starts_at',new.starts_at,'ends_at',new.ends_at,'button_label','Join Now') from auth.users u;
 end if; return new;
end;$$;
drop trigger if exists official_events_notify_all_users on public.official_events;
create trigger official_events_notify_all_users after insert or update of status on public.official_events for each row execute function public.sargam_broadcast_official_event();
grant select,update,insert on public.official_bot_messages to authenticated;
grant select,insert,delete on public.event_banner_dismissals to authenticated;
