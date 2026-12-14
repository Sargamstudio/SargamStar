-- Only the trusted Supabase Auth app_metadata claim grants unlimited free gifts.
-- Room ownership and ordinary admin/founder role labels do not grant this bypass.
CREATE OR REPLACE FUNCTION public.process_virtual_gift(p_sender uuid, p_recipient uuid, p_room uuid, p_gift_code text, p_quantity integer DEFAULT 1, p_context_type text DEFAULT NULL::text, p_context_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
 v_price integer; v_silver boolean:=false; v_cost bigint; v_silver_cost bigint:=0;
 v_exp integer; v_stars integer; v_balance bigint; v_silver_balance bigint;
 v_id uuid; v_founder boolean:=false; v_room_points integer; v_room_level integer;
 v_diamonds integer; v_sender_name text; v_recipient_name text; v_room_stars bigint;
begin
 if coalesce(auth.jwt()->>'role','') <> 'service_role' then raise exception 'Not allowed'; end if;
 if p_quantity not in (1,10,66,99,520) then raise exception 'Invalid gift quantity'; end if;
 case p_gift_code
  when 'lollipop' then v_price:=10; v_silver:=true;
  when 'red_rose' then v_price:=20; v_silver:=true;
  when 'starlight' then v_price:=100; v_silver:=true;
  when 'heart_beat' then v_price:=50; v_silver:=true;
  when 'love_letter' then v_price:=5;
  when 'perfume' then v_price:=19;
  when 'golden_mic' then v_price:=1;
  when 'diamond_ring' then v_price:=99;
  when 'teddy_bear' then v_price:=50;
  when 'royal_crown' then v_price:=999;
  when 'love_yacht' then v_price:=999;
  when 'sports_car' then v_price:=999;
  when 'private_jet' then v_price:=2999;
  when 'angel_wings' then v_price:=299;
  when 'royal_castle' then v_price:=2999;
  when 'dragon_throne' then v_price:=4999;
  when 'galaxy_planet' then v_price:=7999;
  when 'sargam_universe' then v_price:=10000;
  else raise exception 'Invalid gift';
 end case;
 v_cost:=case when v_silver then 0 else v_price::bigint*p_quantity end;
 v_silver_cost:=case when v_silver then v_price::bigint*p_quantity else 0 end;
 v_stars:=v_price*p_quantity;
 v_exp:=greatest(1,(v_stars*80)/100);
 if p_sender is null or p_recipient is null then raise exception 'Invalid sender or recipient'; end if;
 if p_room is not null then
   perform 1 from public.party_rooms where id=p_room and status='open' for update;
   if not found then raise exception 'Party room is not available'; end if;
   if not exists(select 1 from public.party_room_members where room_id=p_room and user_id=p_sender)
      and not exists(select 1 from public.party_rooms where id=p_room and host_id=p_sender) then
     raise exception 'Sender is not in this room';
   end if;
   if p_recipient<>(select host_id from public.party_rooms where id=p_room)
      and not exists(select 1 from public.party_room_members where room_id=p_room and user_id=p_recipient) then
     raise exception 'Recipient is not in this room';
   end if;
 end if;
 select coalesce((u.raw_app_meta_data->>'isAppDeveloper')='true',false) into v_founder from auth.users u where u.id=p_sender;
 insert into public.wallets(user_id,coin_balance,silver_coin_balance) values(p_sender,0,0) on conflict(user_id) do nothing;
 select coin_balance,silver_coin_balance into v_balance,v_silver_balance from public.wallets where user_id=p_sender for update;
 if not v_founder then
   if v_silver and v_silver_balance<v_silver_cost then raise exception 'Not enough Silver Coins'; end if;
   if not v_silver and v_balance<v_cost then raise exception 'Not enough Gold Coins'; end if;
   update public.wallets set
     coin_balance=coin_balance-v_cost,
     silver_coin_balance=silver_coin_balance-v_silver_cost,
     updated_at=now() where user_id=p_sender;
 else
   v_cost:=0; v_silver_cost:=0;
 end if;
 v_diamonds:=case when v_founder then 0 else v_exp end;
 if not v_founder then
   insert into public.singer_gift_wallets(user_id,diamond_balance) values(p_recipient,v_diamonds)
   on conflict(user_id) do update set diamond_balance=public.singer_gift_wallets.diamond_balance+excluded.diamond_balance,updated_at=now();
 end if;
 insert into public.gift_transactions(sender_id,recipient_id,room_id,gift_code,coin_cost,diamonds_earned,gift_star_value,silver_coin_cost,quantity,context_type,context_id)
 values(p_sender,p_recipient,p_room,p_gift_code,v_cost,v_diamonds,v_stars,v_silver_cost,p_quantity,p_context_type,p_context_id)
 returning id into v_id;
 insert into public.profiles(id,user_stars) values(p_recipient,v_stars)
 on conflict(id) do update set user_stars=coalesce(public.profiles.user_stars,0)+excluded.user_stars;
 insert into public.singer_progress(user_id,level,exp,total_exp) values(p_recipient,1,v_exp,v_exp)
 on conflict(user_id) do update set exp=public.singer_progress.exp+excluded.exp,total_exp=public.singer_progress.total_exp+excluded.total_exp,updated_at=now();
 if p_room is not null then
   update public.party_rooms set room_points=coalesce(room_points,0)+v_exp,room_total_stars=coalesce(room_total_stars,0)+v_stars
   where id=p_room returning room_points,room_level,room_total_stars into v_room_points,v_room_level,v_room_stars;
   while v_room_points >= (20000+((v_room_level-1)*25000)+((v_room_level-1)*(v_room_level-1)*5000)) loop
     v_room_points:=v_room_points-(20000+((v_room_level-1)*25000)+((v_room_level-1)*(v_room_level-1)*5000));
     v_room_level:=v_room_level+1;
   end loop;
   update public.party_rooms set room_points=v_room_points,room_level=v_room_level where id=p_room;
 end if;
 select coalesce(display_name,'Singer') into v_sender_name from public.profiles where id=p_sender;
 select coalesce(nullif(display_name,''),username,'Singer') into v_recipient_name from public.profiles where id=p_recipient;
 insert into public.notifications(recipient_id,actor_id,actor_name,notification_type,message,entity_id)
 values(p_recipient,p_sender,coalesce(v_sender_name,'Singer'),'gift','sent you '||p_quantity||' × '||p_gift_code||' gift(s).',coalesce(p_room,p_context_id));
 if p_room is not null then
   insert into public.party_room_messages(room_id,user_id,author_name,body)
   values(p_room,p_sender,'System',coalesce(v_sender_name,'Singer')||' sent '||p_quantity||' × '||p_gift_code||' to '||coalesce(v_recipient_name,'Singer')||' · +'||v_stars||' Stars');
   insert into public.party_room_events(room_id,user_id,event_type,payload)
   values(p_room,p_sender,'gift',jsonb_build_object(
    'gift_code',p_gift_code,'recipient_id',p_recipient,'exp',v_exp,'gift_star_value',v_stars,
    'sender',coalesce(v_sender_name,'Singer'),'receiver',coalesce(v_recipient_name,'Singer'),
    'giftName',case p_gift_code when 'lollipop' then 'Lollipop' when 'red_rose' then 'Red Rose'
      when 'heart_beat' then 'Mic / Cheer' when 'starlight' then 'Pearl'
      when 'golden_mic' then 'Heart Balloon' when 'love_letter' then 'Love Letter'
      when 'perfume' then 'Perfume' when 'teddy_bear' then 'Teddy Bear'
      when 'diamond_ring' then 'Diamond Ring' when 'angel_wings' then 'Angel Wings'
      when 'sports_car' then 'Sports Car' when 'royal_castle' then 'Royal Castle' else p_gift_code end,
    'giftIcon',case p_gift_code when 'lollipop' then '🍭' when 'red_rose' then '🌹'
      when 'heart_beat' then '🎤' when 'starlight' then '🦪' when 'golden_mic' then '🎈'
      when 'love_letter' then '💌' when 'perfume' then '🧴' when 'teddy_bear' then '🧸'
      when 'diamond_ring' then '💍' when 'angel_wings' then '👼' when 'sports_car' then '🏎️'
      when 'royal_castle' then '🏰' else '🎁' end,
    'quantity',p_quantity,'luxury_animation',(v_founder or v_stars>=200)));
 end if;
 return jsonb_build_object('gift_id',v_id,'coin_cost',v_cost,'silver_coin_cost',v_silver_cost,
   'diamonds_earned',v_diamonds,'remaining_coins',case when v_founder then v_balance else v_balance-v_cost end,
   'remaining_silver_coins',case when v_founder then v_silver_balance else v_silver_balance-v_silver_cost end,
   'room_exp_added',case when p_room is null then 0 else v_exp end,'gift_star_value',v_stars,
   'room_total_stars',v_room_stars,'recipient_id',p_recipient,'is_official_founder',v_founder,
   'luxury_animation',(v_founder or v_stars>=200));
end $function$

