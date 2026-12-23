create table if not exists public.party_gift_feed (
  id uuid primary key default gen_random_uuid(),
  room_id uuid not null references public.party_rooms(id) on delete cascade,
  room_code text not null default '',
  room_name text not null default 'Sargam Party',
  room_host_id uuid,
  sender_id uuid not null,
  sender_name text not null default 'Singer',
  sender_avatar_url text,
  recipient_ids uuid[] not null default '{}',
  receiver_names text not null default 'room members',
  gift_code text not null,
  gift_icon text not null default '🎁',
  coin_price integer not null default 0,
  quantity integer not null default 1,
  created_at timestamptz not null default now()
);
create index if not exists party_gift_feed_created_at_idx on public.party_gift_feed(created_at desc);
alter table public.party_gift_feed enable row level security;
drop policy if exists "Authenticated users read recent party gift feed" on public.party_gift_feed;
create policy "Authenticated users read recent party gift feed"
  on public.party_gift_feed for select to authenticated
  using (created_at > now() - interval '30 minutes');
revoke all on public.party_gift_feed from anon, authenticated;
grant select on public.party_gift_feed to authenticated;
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'party_gift_feed'
  ) then
    alter publication supabase_realtime add table public.party_gift_feed;
  end if;
end $$;
grant insert, select on public.party_gift_feed to service_role;
