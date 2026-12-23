-- My Level EXP rules, milestone rewards, and gift-spend EXP.
create table if not exists public.singer_level_reward_claims (
 user_id uuid not null references auth.users(id) on delete cascade,
 milestone_level integer not null, reward_key text not null,
 claimed_at timestamptz not null default now(),
 primary key(user_id,milestone_level)
);
create table if not exists public.singer_level_reward_inventory (
 id bigint generated always as identity primary key,
 user_id uuid not null references auth.users(id) on delete cascade,
 milestone_level integer not null, reward_key text not null,
 reward_payload jsonb not null default '{}'::jsonb,
 created_at timestamptz not null default now()
);
alter table public.singer_level_reward_claims enable row level security;
alter table public.singer_level_reward_inventory enable row level security;
drop policy if exists "Users read own level reward claims" on public.singer_level_reward_claims;
create policy "Users read own level reward claims" on public.singer_level_reward_claims for select to authenticated using(user_id=auth.uid());
drop policy if exists "Users read own level reward inventory" on public.singer_level_reward_inventory;
create policy "Users read own level reward inventory" on public.singer_level_reward_inventory for select to authenticated using(user_id=auth.uid());
grant select on public.singer_level_reward_claims,public.singer_level_reward_inventory to authenticated;
grant usage,select on sequence public.singer_level_reward_inventory_id_seq to authenticated;

create or replace function public.award_singer_level_exp(p_amount integer)
returns table(level integer,exp integer,total_exp bigint)
language plpgsql security definer set search_path=''
as $$
declare v_uid uuid:=auth.uid(); v_total bigint; v_level integer; v_exp integer;
begin
 if v_uid is null then raise exception 'Sign in required'; end if;
 if p_amount<=0 or p_amount>10000 then raise exception 'Invalid EXP amount'; end if;
 insert into public.singer_progress(user_id,level,exp,total_exp)
 values(v_uid,1,mod(p_amount,2000),p_amount)
 on conflict(user_id) do update set
 total_exp=public.singer_progress.total_exp+p_amount,
 level=greatest(1,((public.singer_progress.total_exp+p_amount)/2000)::integer+1),
 exp=mod(public.singer_progress.total_exp+p_amount,2000)::integer,
 updated_at=now()
 returning singer_progress.level,singer_progress.exp,singer_progress.total_exp into v_level,v_exp,v_total;
 return query select v_level,v_exp,v_total;
end; $$;

create or replace function public.complete_daily_singer_task(p_task text)
returns table(level integer,exp integer,total_exp bigint,task_key text)
language plpgsql security definer set search_path=''
as $$
declare v_uid uuid:=auth.uid(); v_reward integer; v_key text; v_done integer;
begin
 if v_uid is null then raise exception 'Sign in required'; end if;
 if p_task='checkin' then
  v_key:='checkin'; v_reward:=20;
 elsif p_task='record' then
  select count(*)::integer into v_done from public.daily_task_completions
   where user_id=v_uid and task_day=(now() at time zone 'Asia/Kolkata')::date and task_key like 'song_publish_%';
  if v_done>=3 then raise exception 'Daily song EXP limit reached'; end if;
  if not exists(select 1 from public.recordings r where r.user_id=v_uid
    and r.created_at >= ((now() at time zone 'Asia/Kolkata')::date at time zone 'Asia/Kolkata')
    and r.created_at < (((now() at time zone 'Asia/Kolkata')::date+1) at time zone 'Asia/Kolkata')) then
    raise exception 'Publish a song first';
  end if;
  v_key:='song_publish_'||(v_done+1)::text; v_reward:=50;
 elsif p_task='share' then
  select count(*)::integer into v_done from public.daily_task_completions
   where user_id=v_uid and task_day=(now() at time zone 'Asia/Kolkata')::date and task_key like 'share_%';
  if v_done>=3 then raise exception 'Daily share EXP limit reached'; end if;
  v_key:='share_'||(v_done+1)::text; v_reward:=30;
 else raise exception 'This EXP task is not available through this action';
 end if;
 insert into public.daily_task_completions(user_id,task_key,task_day,reward_exp)
 values(v_uid,v_key,(now() at time zone 'Asia/Kolkata')::date,v_reward);
 return query select a.level,a.exp,a.total_exp,v_key from public.award_singer_level_exp(v_reward) a;
end; $$;

create or replace function public.claim_singer_level_reward(p_level integer)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_uid uuid:=auth.uid(); v_progress public.singer_progress%rowtype; v_key text; v_payload jsonb;
begin
 if v_uid is null then raise exception 'Sign in required'; end if;
 select * into v_progress from public.singer_progress where user_id=v_uid for update;
 if not found or coalesce(v_progress.level,1)<p_level then raise exception 'Reach this level before claiming'; end if;
 v_key:=case p_level when 1 then 'level_medal_emerald' when 5 then 'free_star_rose_pack_200_silver'
 when 10 then 'cyan_diamond_duet_priority' when 16 then 'dynamic_frame_pendant_7d'
 when 17 then 'party_room_sparkle_entry' when 20 then 'super_gift_purple_hexagon_500_silver'
 when 30 then 'exp_boost_40_ruby_octagon' when 45 then 'create_party_room_crown_gold'
 when 50 then 'fiery_copper_prismatic_permanent_frame_royal_entry' else null end;
 if v_key is null then raise exception 'Unknown milestone'; end if;
 v_payload:=case p_level when 5 then jsonb_build_object('silver_coins',200,'gift_pack','free_star_rose')
 when 20 then jsonb_build_object('silver_coins',500,'gift_pack','super_gift')
 when 16 then jsonb_build_object('frame_days',7,'pendant',true)
 when 30 then jsonb_build_object('exp_boost_percent',40,'badge','ruby_octagon')
 when 45 then jsonb_build_object('create_party_room',true)
 when 50 then jsonb_build_object('permanent_frame',true,'royal_entry',true)
 else jsonb_build_object('reward',v_key) end;
 insert into public.singer_level_reward_claims(user_id,milestone_level,reward_key) values(v_uid,p_level,v_key);
 insert into public.singer_level_reward_inventory(user_id,milestone_level,reward_key,reward_payload) values(v_uid,p_level,v_key,v_payload);
 if p_level in (5,20) then
  insert into public.wallets(user_id,coin_balance,silver_coin_balance) values(v_uid,0,(v_payload->>'silver_coins')::bigint)
  on conflict(user_id) do update set silver_coin_balance=coalesce(public.wallets.silver_coin_balance,0)+(v_payload->>'silver_coins')::bigint,updated_at=now();
 end if;
 return jsonb_build_object('level',p_level,'reward_key',v_key,'payload',v_payload,'claimed',true);
end; $$;

create or replace function public.award_singer_exp_for_user(p_user uuid,p_amount bigint)
returns void language plpgsql security definer set search_path=''
as $$
begin
 if p_user is null or p_amount<=0 then return; end if;
 insert into public.singer_progress(user_id,level,exp,total_exp)
 values(p_user,1,mod(p_amount,2000)::integer,p_amount)
 on conflict(user_id) do update set total_exp=public.singer_progress.total_exp+p_amount,
 level=greatest(1,((public.singer_progress.total_exp+p_amount)/2000)::integer+1),
 exp=mod(public.singer_progress.total_exp+p_amount,2000)::integer,updated_at=now();
end; $$;
create or replace function public.award_gift_spend_singer_exp()
returns trigger language plpgsql security definer set search_path=''
as $$
begin
 if new.sender_id is not null and coalesce(new.coin_cost,0)>0 then
  perform public.award_singer_exp_for_user(new.sender_id,coalesce(new.coin_cost,0)::bigint*2);
 end if;
 return new;
end; $$;
drop trigger if exists gift_transactions_award_singer_exp on public.gift_transactions;
create trigger gift_transactions_award_singer_exp after insert on public.gift_transactions
for each row execute function public.award_gift_spend_singer_exp();

revoke all on function public.award_singer_level_exp(integer) from public,anon;
revoke all on function public.complete_daily_singer_task(text) from public,anon;
revoke all on function public.claim_singer_level_reward(integer) from public,anon;
revoke all on function public.award_singer_exp_for_user(uuid,bigint) from public,anon,authenticated;
revoke all on function public.award_gift_spend_singer_exp() from public,anon,authenticated;
grant execute on function public.award_singer_level_exp(integer) to authenticated;
grant execute on function public.complete_daily_singer_task(text) to authenticated;
grant execute on function public.claim_singer_level_reward(integer) to authenticated;
-- Realtime profile badge updates.
alter table public.singer_progress enable row level security;
drop policy if exists "Users read own singer progress" on public.singer_progress;
create policy "Users read own singer progress" on public.singer_progress for select to authenticated using(user_id=auth.uid());
do $$ begin
 if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='singer_progress') then
  alter publication supabase_realtime add table public.singer_progress;
 end if;
end $$;

-- One published recording unlocks one 50 EXP claim; max three daily.
create or replace function public.complete_daily_singer_task(p_task text)
returns table(level integer,exp integer,total_exp bigint,task_key text)
language plpgsql security definer set search_path=''
as $$
declare v_uid uuid:=auth.uid(); v_reward integer; v_key text; v_done integer; v_posts integer;
begin
 if v_uid is null then raise exception 'Sign in required'; end if;
 if p_task='checkin' then v_key:='checkin'; v_reward:=20;
 elsif p_task='record' then
  select count(*)::integer into v_done from public.daily_task_completions
   where user_id=v_uid and task_day=(now() at time zone 'Asia/Kolkata')::date and task_key like 'song_publish_%';
  if v_done>=3 then raise exception 'Daily song EXP limit reached'; end if;
  select count(*)::integer into v_posts from public.recordings r where r.user_id=v_uid
   and r.created_at >= ((now() at time zone 'Asia/Kolkata')::date at time zone 'Asia/Kolkata')
   and r.created_at < (((now() at time zone 'Asia/Kolkata')::date+1) at time zone 'Asia/Kolkata');
  if v_posts<=v_done then raise exception 'Publish another song before claiming this EXP'; end if;
  v_key:='song_publish_'||(v_done+1)::text; v_reward:=50;
 elsif p_task='share' then
  select count(*)::integer into v_done from public.daily_task_completions
   where user_id=v_uid and task_day=(now() at time zone 'Asia/Kolkata')::date and task_key like 'share_%';
  if v_done>=3 then raise exception 'Daily share EXP limit reached'; end if;
  v_key:='share_'||(v_done+1)::text; v_reward:=30;
 else raise exception 'This EXP task is not available through this action'; end if;
 if exists(select 1 from public.singer_level_reward_claims where user_id=v_uid and milestone_level=30) then v_reward:=ceil(v_reward*1.4)::integer; end if;
 insert into public.daily_task_completions(user_id,task_key,task_day,reward_exp) values(v_uid,v_key,(now() at time zone 'Asia/Kolkata')::date,v_reward);
 return query select a.level,a.exp,a.total_exp,v_key from public.award_singer_level_exp(v_reward) a;
end; $$;

-- Award +10 singer EXP once per minute while seated and unmuted in a live room.
create table if not exists public.singer_party_minute_exp_awards(
 user_id uuid not null references auth.users(id) on delete cascade,
 minute_bucket timestamptz not null, room_id uuid not null,
 awarded_at timestamptz not null default now(), primary key(user_id,minute_bucket)
);
alter table public.singer_party_minute_exp_awards enable row level security;
drop policy if exists "Users read own party minute EXP awards" on public.singer_party_minute_exp_awards;
create policy "Users read own party minute EXP awards" on public.singer_party_minute_exp_awards for select to authenticated using(user_id=auth.uid());
grant select on public.singer_party_minute_exp_awards to authenticated;
create or replace function public.award_party_room_minute_exp(p_room_id uuid)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_uid uuid:=auth.uid(); v_count integer; v_bucket timestamptz:=date_trunc('minute',now());
begin
 if v_uid is null then raise exception 'Sign in required'; end if;
 if not exists(select 1 from public.party_room_seats s join public.party_room_members m on m.room_id=s.room_id and m.user_id=s.user_id
  where s.room_id=p_room_id and s.user_id=v_uid and coalesce(s.muted,false)=false
   and s.last_seen_at>now()-interval '65 seconds' and m.last_seen_at>now()-interval '65 seconds') then
  raise exception 'Stay seated and unmuted in the Party Room to earn EXP';
 end if;
 select count(*)::integer into v_count from public.singer_party_minute_exp_awards
  where user_id=v_uid and awarded_at >= (now() at time zone 'Asia/Kolkata')::date at time zone 'Asia/Kolkata';
 if v_count>=20 then return jsonb_build_object('awarded',false,'daily_cap',200); end if;
 insert into public.singer_party_minute_exp_awards(user_id,minute_bucket,room_id) values(v_uid,v_bucket,p_room_id) on conflict do nothing;
 if not found then return jsonb_build_object('awarded',false,'duplicate_minute',true); end if;
 insert into public.daily_task_completions(user_id,task_key,task_day,reward_exp)
 values(v_uid,'party_minute_'||(v_count+1)::text,(now() at time zone 'Asia/Kolkata')::date,10)
 on conflict(user_id,task_key,task_day) do nothing;
 perform public.award_singer_exp_for_user(v_uid,10);
 return jsonb_build_object('awarded',true,'exp',10,'daily_total',(v_count+1)*10);
end; $$;
revoke all on function public.award_party_room_minute_exp(uuid) from public,anon;
grant execute on function public.award_party_room_minute_exp(uuid) to authenticated;

-- Correct first-time progress rows for high-value gift EXP.
create or replace function public.award_singer_exp_for_user(p_user uuid,p_amount bigint)
returns void language plpgsql security definer set search_path=''
as $$
begin
 if p_user is null or p_amount<=0 then return; end if;
 insert into public.singer_progress(user_id,level,exp,total_exp)
 values(p_user,greatest(1,(p_amount/2000)::integer+1),mod(p_amount,2000)::integer,p_amount)
 on conflict(user_id) do update set total_exp=public.singer_progress.total_exp+p_amount,
 level=greatest(1,((public.singer_progress.total_exp+p_amount)/2000)::integer+1),
 exp=mod(public.singer_progress.total_exp+p_amount,2000)::integer,updated_at=now();
end; $$;
revoke all on function public.award_singer_exp_for_user(uuid,bigint) from public,anon,authenticated;

-- Materialize milestone gift packs in the existing user gift baggage.
create or replace function public.claim_singer_level_reward(p_level integer)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_uid uuid:=auth.uid(); v_progress public.singer_progress%rowtype; v_key text; v_payload jsonb;
begin
 if v_uid is null then raise exception 'Sign in required'; end if;
 select * into v_progress from public.singer_progress where user_id=v_uid for update;
 if not found or coalesce(v_progress.level,1)<p_level then raise exception 'Reach this level before claiming'; end if;
 v_key:=case p_level when 1 then 'level_medal_emerald' when 5 then 'free_star_rose_pack_200_silver'
 when 10 then 'cyan_diamond_duet_priority' when 16 then 'dynamic_frame_pendant_7d'
 when 17 then 'party_room_sparkle_entry' when 20 then 'super_gift_purple_hexagon_500_silver'
 when 30 then 'exp_boost_40_ruby_octagon' when 45 then 'create_party_room_crown_gold'
 when 50 then 'fiery_copper_prismatic_permanent_frame_royal_entry' else null end;
 if v_key is null then raise exception 'Unknown milestone'; end if;
 v_payload:=case p_level when 5 then jsonb_build_object('silver_coins',200,'gift_pack','free_star_rose')
 when 20 then jsonb_build_object('silver_coins',500,'gift_pack','super_gift')
 when 16 then jsonb_build_object('frame_days',7,'pendant',true)
 when 30 then jsonb_build_object('exp_boost_percent',40,'badge','ruby_octagon')
 when 45 then jsonb_build_object('create_party_room',true)
 when 50 then jsonb_build_object('permanent_frame',true,'royal_entry',true)
 else jsonb_build_object('reward',v_key) end;
 insert into public.singer_level_reward_claims(user_id,milestone_level,reward_key) values(v_uid,p_level,v_key);
 insert into public.singer_level_reward_inventory(user_id,milestone_level,reward_key,reward_payload) values(v_uid,p_level,v_key,v_payload);
 if p_level=5 then
  insert into public.user_gift_baggage(user_id,gift_code,item_count) values(v_uid,'red_rose',10)
  on conflict(user_id,gift_code) do update set item_count=public.user_gift_baggage.item_count+10,updated_at=now();
 elsif p_level=20 then
  insert into public.user_gift_baggage(user_id,gift_code,item_count) values(v_uid,'rose_bouquet',1)
  on conflict(user_id,gift_code) do update set item_count=public.user_gift_baggage.item_count+1,updated_at=now();
 end if;
 if p_level in (5,20) then
  insert into public.wallets(user_id,coin_balance,silver_coin_balance) values(v_uid,0,(v_payload->>'silver_coins')::bigint)
  on conflict(user_id) do update set silver_coin_balance=coalesce(public.wallets.silver_coin_balance,0)+(v_payload->>'silver_coins')::bigint,updated_at=now();
 end if;
 return jsonb_build_object('level',p_level,'reward_key',v_key,'payload',v_payload,'claimed',true);
end; $$;
