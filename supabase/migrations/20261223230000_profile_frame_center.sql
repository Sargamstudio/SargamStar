-- Sargam Star numbered profile frame center and secure purchases/equipping.
alter table public.profiles add column if not exists equipped_profile_frame_id text not null default '01';
-- Keep the three previously equipped animated metallic frames selected in the new catalog.
update public.profiles set equipped_profile_frame_id = case equipped_noble_profile_frame
  when 'noble_frame_blue' then '14' when 'noble_frame_pink' then '13'
  when 'noble_frame_turquoise' then '12' else equipped_profile_frame_id end
where equipped_profile_frame_id='01' and equipped_noble_profile_frame in
  ('noble_frame_blue','noble_frame_pink','noble_frame_turquoise');
create table if not exists public.user_profile_frame_inventory (
  user_id uuid not null references auth.users(id) on delete cascade,
  frame_id text not null check (frame_id in ('05','07','08','10','16')),
  purchased_at timestamptz not null default now(),
  expires_at timestamptz,
  primary key (user_id, frame_id, purchased_at)
);
alter table public.user_profile_frame_inventory enable row level security;
drop policy if exists "Users read own profile frame inventory" on public.user_profile_frame_inventory;
create policy "Users read own profile frame inventory" on public.user_profile_frame_inventory for select to authenticated using (user_id = (select auth.uid()));
grant select on public.user_profile_frame_inventory to authenticated;

create or replace function public.purchase_profile_frame(p_frame_id text,p_duration_days integer default null,p_permanent boolean default false)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_uid uuid:=auth.uid(); v_price bigint; v_wallet_column text; v_days integer; v_now timestamptz:=now(); v_balance bigint;
begin
 if v_uid is null then raise exception 'Sign in required'; end if;
 if p_frame_id not in ('05','07','08','10','16') then raise exception 'This frame is not sold in the store'; end if;
 if p_frame_id='05' then
  if p_permanent then v_price:=1000; v_wallet_column:='silver_coin_balance'; v_days:=null;
  else if p_duration_days is distinct from 7 then raise exception 'Choose the 7-day or permanent option'; end if;
   v_price:=300; v_wallet_column:='silver_coin_balance'; v_days:=7; end if;
 elsif p_frame_id='07' then v_price:=150; v_wallet_column:='coin_balance'; v_days:=30;
 elsif p_frame_id='08' then v_price:=300; v_wallet_column:='coin_balance'; v_days:=30;
 elsif p_frame_id='10' then v_price:=600; v_wallet_column:='coin_balance'; v_days:=30;
 else v_price:=1500; v_wallet_column:='coin_balance'; v_days:=null; end if;
 if exists(select 1 from public.user_profile_frame_inventory i where i.user_id=v_uid and i.frame_id=p_frame_id and (i.expires_at is null or i.expires_at>v_now)) then raise exception 'You already own this frame'; end if;
 insert into public.wallets(user_id,coin_balance,silver_coin_balance) values(v_uid,0,0) on conflict(user_id) do nothing;
 if v_wallet_column='silver_coin_balance' then
  update public.wallets set silver_coin_balance=coalesce(silver_coin_balance,0)-v_price,updated_at=v_now where user_id=v_uid and coalesce(silver_coin_balance,0)>=v_price returning silver_coin_balance into v_balance;
 else
  update public.wallets set coin_balance=coalesce(coin_balance,0)-v_price,updated_at=v_now where user_id=v_uid and coalesce(coin_balance,0)>=v_price returning coin_balance into v_balance;
 end if;
 if v_balance is null then raise exception 'Not enough coins'; end if;
 insert into public.user_profile_frame_inventory(user_id,frame_id,expires_at) values(v_uid,p_frame_id,case when v_days is null then null else v_now+make_interval(days=>v_days) end);
 return jsonb_build_object('purchased',true,'frame_id',p_frame_id,'price',v_price,'currency',case when v_wallet_column='silver_coin_balance' then 'silver' else 'gold' end,'expires_at',case when v_days is null then null else v_now+make_interval(days=>v_days) end);
end; $$;

create or replace function public.equip_profile_frame(p_frame_id text)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_uid uuid:=auth.uid(); v_level integer:=1; v_vip integer:=0; v_expiry timestamptz; v_allowed boolean:=false;
begin
 if v_uid is null then raise exception 'Sign in required'; end if;
 if p_frame_id !~ '^(0[1-9]|1[0-6])$' then raise exception 'Unknown profile frame'; end if;
 select coalesce(level,1) into v_level from public.singer_progress where user_id=v_uid;
 select coalesce(vip_level,0),vip_expires_at into v_vip,v_expiry from public.profiles where id=v_uid;
 if p_frame_id in ('01','02') then v_allowed:=true;
 elsif p_frame_id='03' then v_allowed:=v_level>=5;
 elsif p_frame_id='04' then v_allowed:=v_level>=10;
 elsif p_frame_id='06' then v_allowed:=v_level>=16;
 elsif p_frame_id='09' then v_allowed:=v_level>=30;
 elsif p_frame_id='15' then v_allowed:=v_level>=50;
 elsif p_frame_id='11' then v_allowed:=v_vip>=1 and (v_expiry is null or v_expiry>now());
 elsif p_frame_id='12' then v_allowed:=v_vip>=2 and (v_expiry is null or v_expiry>now());
 elsif p_frame_id='13' then v_allowed:=v_vip>=3 and (v_expiry is null or v_expiry>now());
 elsif p_frame_id='14' then v_allowed:=v_vip=4 and (v_expiry is null or v_expiry>now());
 else v_allowed:=exists(select 1 from public.user_profile_frame_inventory i where i.user_id=v_uid and i.frame_id=p_frame_id and (i.expires_at is null or i.expires_at>now())); end if;
 if not v_allowed then raise exception 'This frame is locked or its purchase has expired'; end if;
 update public.profiles set equipped_profile_frame_id=p_frame_id where id=v_uid;
 return jsonb_build_object('equipped',true,'frame_id',p_frame_id);
end; $$;
revoke all on function public.purchase_profile_frame(text,integer,boolean) from public,anon;
revoke all on function public.equip_profile_frame(text) from public,anon;
grant execute on function public.purchase_profile_frame(text,integer,boolean) to authenticated;
grant execute on function public.equip_profile_frame(text) to authenticated;
