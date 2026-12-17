create or replace function public.star_treasure_round_high_bettors(p_round_id uuid)
returns table(user_id uuid, display_name text, avatar_url text, bet_coins bigint, rank_no integer)
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if auth.uid() is null then raise exception 'Sign in required'; end if;
  return query
  select ranked.user_id,
         coalesce(nullif(p.display_name, ''), 'Singer') as display_name,
         p.avatar_url,
         ranked.bet_coins,
         ranked.rank_no
  from (
    select b.user_id, sum(b.coins)::bigint as bet_coins,
           row_number() over(order by sum(b.coins) desc, min(b.created_at) asc)::integer as rank_no
    from public.star_treasure_bets b
    where b.round_id = p_round_id
    group by b.user_id
    order by sum(b.coins) desc, min(b.created_at) asc
    limit 3
  ) ranked
  join public.profiles p on p.id = ranked.user_id
  order by ranked.rank_no;
end;
$function$;

create or replace function public.star_treasure_recent_results()
returns table(round_no bigint, winning_planet text, settled_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if auth.uid() is null then raise exception 'Sign in required'; end if;
  return query
  select r.round_no, r.winning_planet, r.settled_at
  from public.star_treasure_rounds r
  where r.status = 'settled' and r.winning_planet is not null
  order by r.settled_at desc
  limit 8;
end;
$function$;

revoke execute on function public.star_treasure_round_high_bettors(uuid) from public, anon;
revoke execute on function public.star_treasure_recent_results() from public, anon;
grant execute on function public.star_treasure_round_high_bettors(uuid) to authenticated;
grant execute on function public.star_treasure_recent_results() to authenticated;
