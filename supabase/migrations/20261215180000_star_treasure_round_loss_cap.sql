-- Cap each round's worst-case payout at the total coins staked in that round.
-- The winning result remains random and independent of bets. This limits round-level
-- coin exposure; it does not guarantee profit across multiple rounds or have real-money
-- value protection unless the coin economy is separately reviewed.

create or replace function public.star_treasure_place_bet(
  p_planet text,
  p_coins bigint,
  p_room_id uuid default null
)
returns table(round_id uuid, round_no bigint, coin_balance bigint, bet_coins bigint)
language plpgsql
security definer
set search_path to ''
as $function$
declare
  r public.star_treasure_rounds%rowtype;
  new_balance bigint;
  round_stakes numeric;
  max_planet_payout numeric;
begin
  if auth.uid() is null then raise exception 'Sign in required'; end if;
  if p_planet not in ('small_blue','small_green','small_orange','small_purple','yellow','light_green','cyan','pink') then
    raise exception 'Invalid planet';
  end if;
  if p_coins not in (1,5,10,50,100) then raise exception 'Invalid coin chip'; end if;

  if p_room_id is not null
    and not exists(select 1 from public.party_room_members m where m.room_id=p_room_id and m.user_id=auth.uid())
    and not exists(select 1 from public.party_rooms pr where pr.id=p_room_id and pr.host_id=auth.uid()) then
    raise exception 'You are not a member of this party room';
  end if;

  perform pg_advisory_xact_lock(hashtext('star_treasure_round_lock'));
  select * into r
    from public.star_treasure_rounds
   where status='betting' and closes_at>now()
   order by opened_at desc
   limit 1
   for update;

  if not found then
    insert into public.star_treasure_rounds(status,opened_at,closes_at)
    values('betting',now(),now()+interval '15 seconds')
    returning * into r;
  end if;

  update public.wallets
     set coin_balance=coin_balance-p_coins,updated_at=now()
   where user_id=auth.uid() and coin_balance>=p_coins
   returning coin_balance into new_balance;
  if not found then raise exception 'Insufficient Gold Coins'; end if;

  insert into public.star_treasure_bets(round_id,user_id,planet,coins,room_id)
  values(r.id,auth.uid(),p_planet,p_coins,p_room_id);

  select coalesce(sum(coins),0)::numeric
    into round_stakes
    from public.star_treasure_bets
   where round_id=r.id;

  select coalesce(max(planet_stake * multiplier),0)
    into max_planet_payout
    from (
      select planet, sum(coins)::numeric as planet_stake,
        case planet
          when 'small_blue' then 5
          when 'small_green' then 5
          when 'small_orange' then 5
          when 'small_purple' then 5
          when 'yellow' then 10
          when 'light_green' then 15
          when 'cyan' then 25
          when 'pink' then 50
        end::numeric as multiplier
      from public.star_treasure_bets
      where round_id=r.id
      group by planet
    ) exposure;

  if max_planet_payout > round_stakes then
    raise exception 'Round risk limit reached. Please choose another planet or a smaller bet.';
  end if;

  return query select r.id,r.round_no,new_balance,p_coins;
end;
$function$;
