-- Restore missing profile fields used by the Messages UI and expose app-wide online state.
alter table public.profiles
  add column if not exists has_active_avatar_frame boolean not null default false,
  add column if not exists last_seen_at timestamptz;

comment on column public.profiles.has_active_avatar_frame is
  'Whether the user currently has an active avatar frame entitlement.';
comment on column public.profiles.last_seen_at is
  'Last app foreground heartbeat; online when updated within the last 90 seconds.';

create index if not exists profiles_last_seen_at_idx
  on public.profiles (last_seen_at desc);

-- Require the other participant to reply before a user can send again.
create or replace function public.enforce_direct_message_turn_taking()
returns trigger
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_other uuid;
  v_last_sender uuid;
begin
  if auth.uid() is null or new.sender_id <> auth.uid() then
    raise exception 'You can only send messages as yourself';
  end if;
  v_other := new.recipient_id;
  if v_other = new.sender_id then
    raise exception 'You cannot message yourself';
  end if;
  perform pg_advisory_xact_lock(
    hashtextextended(
      least(new.sender_id::text, v_other::text) || ':' ||
      greatest(new.sender_id::text, v_other::text), 0
    )
  );
  if exists (
    select 1 from public.user_blocks b
    where (b.blocker_id = new.sender_id and b.blocked_id = v_other)
       or (b.blocker_id = v_other and b.blocked_id = new.sender_id)
  ) then
    raise exception 'Messaging is unavailable because one user has blocked the other';
  end if;
  select dm.sender_id into v_last_sender
    from public.direct_messages dm
   where (dm.sender_id = new.sender_id and dm.recipient_id = v_other)
      or (dm.sender_id = v_other and dm.recipient_id = new.sender_id)
   order by dm.created_at desc, dm.id desc limit 1;
  if v_last_sender = new.sender_id then
    raise exception 'Please wait for the other user to reply before sending another message';
  end if;
  return new;
end;
$$;

drop trigger if exists direct_messages_turn_taking on public.direct_messages;
create trigger direct_messages_turn_taking
before insert on public.direct_messages
for each row execute function public.enforce_direct_message_turn_taking();

revoke all on function public.enforce_direct_message_turn_taking() from public, anon, authenticated;
