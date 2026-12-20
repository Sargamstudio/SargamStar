-- Additive Reels editor schema. Existing Sargam Star tables and wallet data are preserved.
begin;

alter table public.reels
  add column if not exists cover_url text,
  add column if not exists cover_path text,
  add column if not exists duration_seconds integer,
  add column if not exists tagged_people uuid[] not null default '{}',
  add column if not exists location_name text,
  add column if not exists external_link text,
  add column if not exists poll_data jsonb,
  add column if not exists prompt_text text,
  add column if not exists audio_url text,
  add column if not exists storage_path text,
  add column if not exists editor_data jsonb not null default '{}'::jsonb,
  add column if not exists product_data jsonb,
  add column if not exists gift_goal jsonb;

create table if not exists public.follows (
  follower_id uuid not null references auth.users(id) on delete cascade,
  following_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (follower_id, following_id),
  constraint follows_no_self check (follower_id <> following_id)
);
create index if not exists follows_following_idx
  on public.follows(following_id, created_at desc);

insert into public.follows(follower_id, following_id)
select follower_id, creator_id
from public.reels_follows
where follower_id <> creator_id
on conflict do nothing;

create table if not exists public.reel_drafts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  video_path text,
  cover_path text,
  caption text not null default '',
  song_name text not null default '',
  audio_path text,
  editor_data jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists reel_drafts_user_updated_idx
  on public.reel_drafts(user_id, updated_at desc);

alter table public.follows enable row level security;
alter table public.reel_drafts enable row level security;

drop policy if exists follows_read_all on public.follows;
create policy follows_read_all on public.follows
  for select to authenticated using (true);
drop policy if exists follows_insert_self on public.follows;
create policy follows_insert_self on public.follows
  for insert to authenticated with check (
    follower_id = (select auth.uid()) and follower_id <> following_id
  );
drop policy if exists follows_delete_self on public.follows;
create policy follows_delete_self on public.follows
  for delete to authenticated using (follower_id = (select auth.uid()));

drop policy if exists reel_drafts_owner_all on public.reel_drafts;
create policy reel_drafts_owner_all on public.reel_drafts
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

grant select, insert, delete on public.follows to authenticated;
grant select, insert, update, delete on public.reel_drafts to authenticated;

insert into storage.buckets(id, name, public, file_size_limit, allowed_mime_types)
values
  ('reels_videos', 'reels_videos', true, null, null),
  ('reel_covers', 'reel_covers', true, null, null)
on conflict (id) do update
set public = true, file_size_limit = null, allowed_mime_types = null;

drop policy if exists reels_videos_public_read on storage.objects;
create policy reels_videos_public_read on storage.objects
  for select to anon, authenticated using (bucket_id = 'reels_videos');
drop policy if exists reel_covers_public_read on storage.objects;
create policy reel_covers_public_read on storage.objects
  for select to anon, authenticated using (bucket_id = 'reel_covers');

drop policy if exists reels_videos_owner_insert on storage.objects;
create policy reels_videos_owner_insert on storage.objects
  for insert to authenticated with check (
    bucket_id = 'reels_videos'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );
drop policy if exists reel_covers_owner_insert on storage.objects;
create policy reel_covers_owner_insert on storage.objects
  for insert to authenticated with check (
    bucket_id = 'reel_covers'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists reels_videos_owner_update on storage.objects;
create policy reels_videos_owner_update on storage.objects
  for update to authenticated
  using (bucket_id = 'reels_videos' and (storage.foldername(name))[1] = (select auth.uid())::text)
  with check (bucket_id = 'reels_videos' and (storage.foldername(name))[1] = (select auth.uid())::text);
drop policy if exists reel_covers_owner_update on storage.objects;
create policy reel_covers_owner_update on storage.objects
  for update to authenticated
  using (bucket_id = 'reel_covers' and (storage.foldername(name))[1] = (select auth.uid())::text)
  with check (bucket_id = 'reel_covers' and (storage.foldername(name))[1] = (select auth.uid())::text);

drop policy if exists reels_videos_owner_delete on storage.objects;
create policy reels_videos_owner_delete on storage.objects
  for delete to authenticated using (
    bucket_id = 'reels_videos'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );
drop policy if exists reel_covers_owner_delete on storage.objects;
create policy reel_covers_owner_delete on storage.objects
  for delete to authenticated using (
    bucket_id = 'reel_covers'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

create or replace function public.toggle_reel_like(p_reel_id uuid, p_user_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_count integer;
begin
  if v_user is null or v_user <> p_user_id then
    raise exception 'Authentication required or invalid user';
  end if;
  perform 1 from public.reels where id = p_reel_id for update;
  if not found then raise exception 'Reel not found'; end if;
  if exists (
    select 1 from public.reel_likes
    where reel_id = p_reel_id and user_id = v_user
  ) then
    delete from public.reel_likes
    where reel_id = p_reel_id and user_id = v_user;
  else
    insert into public.reel_likes(reel_id, user_id)
    values (p_reel_id, v_user)
    on conflict (reel_id, user_id) do nothing;
  end if;
  update public.reels
  set likes_count = (
        select count(*)::integer from public.reel_likes
        where reel_id = p_reel_id
      ),
      liked_by = coalesce((
        select array_agg(user_id) from public.reel_likes
        where reel_id = p_reel_id
      ), '{}'::uuid[])
  where id = p_reel_id
  returning likes_count into v_count;
  return v_count;
end;
$$;

create or replace function public.send_reel_gift(
  p_reel_id uuid,
  p_sender_id uuid,
  p_receiver_id uuid,
  p_coin_amount integer
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_creator uuid;
  v_sender_balance bigint;
  v_receiver_balance bigint;
  v_sender_name text;
  v_sender_avatar text;
  v_receiver_name text;
  v_receiver_avatar text;
begin
  if v_user is null or v_user <> p_sender_id then
    raise exception 'Authentication required or invalid sender';
  end if;
  if p_coin_amount is null or p_coin_amount <= 0 then
    raise exception 'Gift coin amount must be positive';
  end if;
  select creator_id into v_creator
  from public.reels where id = p_reel_id for update;
  if not found then raise exception 'Reel not found'; end if;
  if v_creator <> p_receiver_id then
    raise exception 'Receiver must be the reel creator';
  end if;
  if p_sender_id = p_receiver_id then
    raise exception 'You cannot gift your own reel';
  end if;
  update public.wallets
  set coin_balance = coin_balance - p_coin_amount, updated_at = now()
  where user_id = p_sender_id and coin_balance >= p_coin_amount
  returning coin_balance into v_sender_balance;
  if not found then raise exception 'Insufficient coins or sender wallet missing'; end if;
  update public.wallets
  set coin_balance = coin_balance + p_coin_amount, updated_at = now()
  where user_id = p_receiver_id
  returning coin_balance into v_receiver_balance;
  if not found then raise exception 'Receiver wallet missing'; end if;
  update public.reels
  set total_gift_coins = total_gift_coins + p_coin_amount
  where id = p_reel_id;
  select coalesce(display_name, username, 'Singer'), avatar_url
  into v_sender_name, v_sender_avatar
  from public.profiles where id = p_sender_id;
  select coalesce(display_name, username, 'Singer'), avatar_url
  into v_receiver_name, v_receiver_avatar
  from public.profiles where id = p_receiver_id;
  insert into public.reel_gift_events (
    reel_id, sender_name, sender_avatar, receiver_name, receiver_avatar,
    gift_name, gift_icon, gift_code, quantity, coin_price
  ) values (
    p_reel_id, coalesce(v_sender_name, 'Singer'), v_sender_avatar,
    coalesce(v_receiver_name, 'Singer'), v_receiver_avatar,
    'Reel Gift', '🎁', 'reel_gift', 1, p_coin_amount
  );
  return jsonb_build_object(
    'success', true, 'reel_id', p_reel_id,
    'sender_id', p_sender_id, 'receiver_id', p_receiver_id,
    'coin_amount', p_coin_amount,
    'sender_balance', v_sender_balance,
    'receiver_balance', v_receiver_balance
  );
end;
$$;

revoke all on function public.toggle_reel_like(uuid, uuid) from public, anon;
grant execute on function public.toggle_reel_like(uuid, uuid) to authenticated;
revoke all on function public.send_reel_gift(uuid, uuid, uuid, integer) from public, anon;
grant execute on function public.send_reel_gift(uuid, uuid, uuid, integer) to authenticated;

commit;
