-- Royal Noble four-tier prices. Keeps existing effect codes, ownership rows and wallet ledger semantics.
create or replace function public.purchase_or_equip_noble_entry_effect(p_effect_code text)
returns jsonb
language plpgsql
security definer
set search_path=public,pg_temp
as $$
declare
  v_user uuid := auth.uid();
  v_balance bigint;
  v_active boolean;
  v_price bigint;
  v_now timestamptz := now();
  v_expires timestamptz;
begin
  if v_user is null then raise exception 'Sign in required'; end if;
  v_price := case p_effect_code
    when 'celestial_dragon' then 3000
    when 'cyber_phoenix' then 3800
    when 'cyber_mecha' then 4500
    when 'cosmic_rocket' then 5000
    else null end;
  if v_price is null then raise exception 'Invalid Noble tier'; end if;

  select exists(
    select 1 from public.noble_entry_effects
    where user_id=v_user and effect_code=p_effect_code and expires_at>v_now
  ) into v_active;

  if not v_active then
    select coin_balance into v_balance from public.wallets
    where user_id=v_user for update;
    if not found then raise exception 'Wallet not found'; end if;
    if v_balance < v_price then
      raise exception 'Not enough Gold Coins. Need %.', v_price;
    end if;
    update public.wallets set coin_balance=coin_balance-v_price,updated_at=v_now
      where user_id=v_user;
    insert into public.noble_entry_effects(user_id,effect_code,purchased_at,expires_at,is_equipped)
      values(v_user,p_effect_code,v_now,v_now+interval '30 days',true)
    on conflict(user_id,effect_code) do update
      set purchased_at=excluded.purchased_at,expires_at=excluded.expires_at,is_equipped=true;
  else
    update public.noble_entry_effects set is_equipped=false where user_id=v_user;
    update public.noble_entry_effects set is_equipped=true
      where user_id=v_user and effect_code=p_effect_code and expires_at>v_now;
  end if;

  update public.noble_entry_effects set is_equipped=false
    where user_id=v_user and effect_code<>p_effect_code;
  update public.profiles set active_entry_effect=p_effect_code,equipped_noble_tier=
    case p_effect_code
      when 'celestial_dragon' then 'noble_1'
      when 'cyber_phoenix' then 'noble_2'
      when 'cyber_mecha' then 'noble_3'
      when 'cosmic_rocket' then 'noble_4'
    end
    where id=v_user;
  select expires_at into v_expires from public.noble_entry_effects
    where user_id=v_user and effect_code=p_effect_code;
  return jsonb_build_object(
    'success',true,'effect_code',p_effect_code,
    'purchased_now',not v_active,'price',case when v_active then 0 else v_price end,
    'expires_at',v_expires
  );
end $$;
revoke all on function public.purchase_or_equip_noble_entry_effect(text) from public,anon;
grant execute on function public.purchase_or_equip_noble_entry_effect(text) to authenticated;
