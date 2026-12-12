create table if not exists public.friend_requests (
  id uuid primary key default gen_random_uuid(),
  sender_id uuid not null references auth.users(id) on delete cascade,
  recipient_id uuid not null references auth.users(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending','accepted','declined','cancelled')),
  created_at timestamptz not null default now(),
  responded_at timestamptz,
  constraint friend_requests_distinct_users check (sender_id <> recipient_id),
  constraint friend_requests_unique_pair unique (sender_id, recipient_id)
);
create index if not exists friend_requests_recipient_status_idx on public.friend_requests(recipient_id,status,created_at desc);
alter table public.friend_requests enable row level security;
drop policy if exists "Participants read friend requests" on public.friend_requests;
create policy "Participants read friend requests" on public.friend_requests for select to authenticated
using ((select auth.uid()) = sender_id or (select auth.uid()) = recipient_id);
drop policy if exists "Users send own friend requests" on public.friend_requests;
create policy "Users send own friend requests" on public.friend_requests for insert to authenticated
with check ((select auth.uid()) = sender_id and status = 'pending' and sender_id <> recipient_id);
drop policy if exists "Recipients respond to friend requests" on public.friend_requests;
create policy "Recipients respond to friend requests" on public.friend_requests for update to authenticated
using ((select auth.uid()) = recipient_id and status = 'pending')
with check ((select auth.uid()) = recipient_id and status in ('accepted','declined'));

create table if not exists public.diamond_exchange_transactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  diamonds_spent integer not null check (diamonds_spent = 100),
  coins_received integer not null check (coins_received = 50),
  created_at timestamptz not null default now()
);
alter table public.diamond_exchange_transactions enable row level security;
drop policy if exists "Users read own diamond exchanges" on public.diamond_exchange_transactions;
create policy "Users read own diamond exchanges" on public.diamond_exchange_transactions for select to authenticated
using ((select auth.uid()) = user_id);

create or replace function public.exchange_diamonds_for_coins()
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare v_user uuid := auth.uid(); v_balance bigint; v_coins bigint;
begin
  if v_user is null then raise exception 'Please sign in.'; end if;
  select diamond_balance into v_balance from public.singer_gift_wallets where user_id = v_user for update;
  if not found or v_balance < 100 then raise exception 'You need at least 100 Diamonds.'; end if;
  update public.singer_gift_wallets set diamond_balance = diamond_balance - 100, updated_at = now()
    where user_id = v_user returning diamond_balance into v_balance;
  insert into public.wallets(user_id, coin_balance, updated_at) values (v_user, 50, now())
    on conflict (user_id) do update set coin_balance = public.wallets.coin_balance + 50, updated_at = now()
    returning coin_balance into v_coins;
  insert into public.diamond_exchange_transactions(user_id, diamonds_spent, coins_received) values (v_user, 100, 50);
  return jsonb_build_object('diamonds', v_balance, 'coins', v_coins);
end;
$$;
revoke all on function public.exchange_diamonds_for_coins() from public, anon;
grant execute on function public.exchange_diamonds_for_coins() to authenticated;
