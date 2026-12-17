alter table public.noble_entry_effects add column if not exists expires_at timestamptz;
update public.noble_entry_effects set expires_at = purchased_at + interval '30 days' where expires_at is null;
alter table public.noble_entry_effects alter column expires_at set default (now() + interval '30 days');
create or replace function public.purchase_or_equip_noble_entry_effect(p_effect_code text)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare v_user uuid:=auth.uid(); v_balance bigint; v_active boolean; v_now timestamptz:=now();
begin
 if v_user is null then raise exception 'Sign in required'; end if;
 if p_effect_code not in ('celestial_dragon','cosmic_rocket','cyber_mecha','cyber_phoenix') then raise exception 'Invalid Noble effect'; end if;
 select exists(select 1 from public.noble_entry_effects where user_id=v_user and effect_code=p_effect_code and expires_at>v_now) into v_active;
 if not v_active then
   select coin_balance into v_balance from public.wallets where user_id=v_user for update;
   if not found then raise exception 'Wallet not found'; end if;
   if v_balance<4000 then raise exception 'Not enough Gold Coins. Need 4,000.'; end if;
   update public.wallets set coin_balance=coin_balance-4000,updated_at=v_now where user_id=v_user;
   insert into public.noble_entry_effects(user_id,effect_code,purchased_at,expires_at,is_equipped)
   values(v_user,p_effect_code,v_now,v_now+interval '30 days',true)
   on conflict(user_id,effect_code) do update set purchased_at=excluded.purchased_at,expires_at=excluded.expires_at,is_equipped=true;
 else
   update public.noble_entry_effects set is_equipped=false where user_id=v_user;
   update public.noble_entry_effects set is_equipped=true where user_id=v_user and effect_code=p_effect_code and expires_at>v_now;
 end if;
 update public.noble_entry_effects set is_equipped=false where user_id=v_user and effect_code<>p_effect_code;
 update public.profiles set active_entry_effect=p_effect_code where id=v_user;
 return jsonb_build_object('success',true,'effect_code',p_effect_code,'purchased_now',not v_active,'expires_at',(select expires_at from public.noble_entry_effects where user_id=v_user and effect_code=p_effect_code));
end $$;
drop policy if exists "Room members publish own noble entry" on public.noble_entry_events;
create policy "Room members publish own noble entry" on public.noble_entry_events for insert to authenticated with check(
 user_id=(select auth.uid())
 and exists(select 1 from public.party_room_members m where m.room_id=noble_entry_events.room_id and m.user_id=(select auth.uid()))
 and exists(select 1 from public.noble_entry_effects e where e.user_id=(select auth.uid()) and e.effect_code=noble_entry_events.effect_code and e.expires_at>now())
 and exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.active_entry_effect=noble_entry_events.effect_code)
);
