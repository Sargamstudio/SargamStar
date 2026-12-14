-- Permit one room owner seat plus the eight numbered seats (0-8).
CREATE OR REPLACE FUNCTION public.process_baggage_gift_batch(p_sender uuid, p_room uuid, p_gift_code text, p_quantity integer, p_recipients uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_mode text;v_host uuid;v_recipient uuid;v_cost integer;v_stars integer;v_result jsonb;v_results jsonb:='[]'::jsonb;v_name text;v_receiver text;v_id uuid;v_unique uuid[];
begin
 if auth.uid() is null or auth.uid()<>p_sender then
   if coalesce(auth.jwt()->>'role','')<>'service_role' then raise exception 'Not allowed'; end if;
 end if;
 if p_quantity not in (1,10,66,99,520) then raise exception 'Invalid quantity'; end if;
 v_cost:=case p_gift_code when 'lollipop' then 10 when 'red_rose' then 20 when 'heart_beat' then 50 when 'starlight' then 100 else null end;
 if v_cost is null then raise exception 'Only free silver gifts can be sent from Baggage'; end if;
 select array_agg(distinct x) into v_unique from unnest(p_recipients) x;
 if v_unique is null or cardinality(v_unique)=0 or cardinality(v_unique)>9 then raise exception 'Choose 1 to 9 recipients'; end if;
 select room_mode,host_id into v_mode,v_host from public.party_rooms where id=p_room and status='open' for update;
 if v_host is null then raise exception 'Room is not available'; end if;
 if v_mode='solo' and (cardinality(v_unique)<>1 or v_unique[1]<>v_host) then raise exception 'Solo gifts go only to the Room Owner'; end if;
 if v_mode='multi' and exists(select 1 from unnest(v_unique) u where not exists(select 1 from public.party_room_seats s where s.room_id=p_room and s.user_id=u)) then raise exception 'Recipients must be seated'; end if;
 if not exists(select 1 from public.party_room_members m where m.room_id=p_room and m.user_id=p_sender) and p_sender<>v_host then raise exception 'Sender is not in this room'; end if;
 select coalesce(display_name,'Singer') into v_name from public.profiles where id=p_sender;
 foreach v_recipient in array v_unique loop
   update public.user_gift_baggage set item_count=item_count-p_quantity,updated_at=now()
    where user_id=p_sender and gift_code=p_gift_code and item_count>=p_quantity;
   if not found then raise exception 'Not enough items in Baggage'; end if;
   v_stars:=v_cost*p_quantity;
   insert into public.profiles(id,user_stars) values(v_recipient,v_stars)
    on conflict(id) do update set user_stars=coalesce(public.profiles.user_stars,0)+excluded.user_stars;
   insert into public.singer_progress(user_id,level,exp,total_exp) values(v_recipient,1,greatest(1,v_stars*80/100),greatest(1,v_stars*80/100))
    on conflict(user_id) do update set exp=public.singer_progress.exp+excluded.exp,total_exp=public.singer_progress.total_exp+excluded.total_exp,updated_at=now();
   insert into public.gift_transactions(sender_id,recipient_id,room_id,gift_code,coin_cost,diamonds_earned,gift_star_value,silver_coin_cost,quantity,context_type)
    values(p_sender,v_recipient,p_room,p_gift_code,0,0,v_stars,0,p_quantity,'baggage') returning id into v_id;
   select coalesce(display_name,'Singer') into v_receiver from public.profiles where id=v_recipient;
   insert into public.party_room_messages(room_id,user_id,author_name,body)
    values(p_room,p_sender,'System',coalesce(v_name,'Singer')||' sent Baggage gift ×'||p_quantity||' to '||coalesce(v_receiver,'Singer'));
   insert into public.party_room_events(room_id,user_id,event_type,payload)
    values(p_room,p_sender,'gift',jsonb_build_object('gift_code',p_gift_code,'giftName',p_gift_code,'giftIcon',
      case p_gift_code when 'lollipop' then '🍭' when 'red_rose' then '🌹' when 'heart_beat' then '🎤' else '🦪' end,
      'sender',v_name,'receiver',v_receiver,'quantity',p_quantity,'luxury_animation',false,'baggage',true));
   v_results:=v_results||jsonb_build_array(jsonb_build_object('gift_id',v_id,'remaining_coins',null,'remaining_silver_coins',null,'gift_star_value',v_stars));
 end loop;
 return jsonb_build_object('results',v_results,'recipient_count',cardinality(v_unique),'from_baggage',true);
end $function$
;
CREATE OR REPLACE FUNCTION public.process_virtual_gift_batch(p_sender uuid, p_room uuid, p_gift_code text, p_quantity integer, p_recipients uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_mode text; v_host uuid; v_recipient uuid; v_results jsonb:='[]'::jsonb; v_result jsonb; v_unique uuid[];
begin
 if coalesce(auth.jwt()->>'role','') <> 'service_role' then raise exception 'Not allowed'; end if;
 if p_sender is null or p_room is null or p_recipients is null or cardinality(p_recipients)=0 then raise exception 'Choose at least one recipient'; end if;
 if cardinality(p_recipients)>9 then raise exception 'Maximum 9 recipients'; end if;
 select array_agg(distinct x) into v_unique from unnest(p_recipients) x;
 if cardinality(v_unique) <> cardinality(p_recipients) then raise exception 'Duplicate recipients are not allowed'; end if;
 select room_mode,host_id into v_mode,v_host from public.party_rooms where id=p_room and status='open' for update;
 if v_host is null then raise exception 'Party room is not available'; end if;
 if not exists(select 1 from public.party_room_members m where m.room_id=p_room and m.user_id=p_sender)
    and p_sender<>v_host then raise exception 'Sender is not in this room'; end if;
 if v_mode='solo' then
   if cardinality(v_unique)<>1 or v_unique[1]<>v_host then raise exception 'Solo mode gifts can only be sent to the Room Owner'; end if;
 elsif v_mode='multi' then
   if exists(select 1 from unnest(v_unique) u where not exists(
      select 1 from public.party_room_seats s where s.room_id=p_room and s.user_id=u
   )) then raise exception 'Every recipient must currently occupy a mic seat'; end if;
 else raise exception 'Unsupported room mode'; end if;
 foreach v_recipient in array v_unique loop
   v_result:=public.process_virtual_gift(p_sender,v_recipient,p_room,p_gift_code,p_quantity,null,null);
   v_results:=v_results||jsonb_build_array(v_result);
 end loop;
 return jsonb_build_object('results',v_results,'recipient_count',cardinality(v_unique));
end $function$

;
