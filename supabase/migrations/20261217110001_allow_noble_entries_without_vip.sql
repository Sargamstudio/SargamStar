alter table public.noble_entry_events drop constraint if exists noble_entry_events_vip_level_check;
alter table public.noble_entry_events add constraint noble_entry_events_vip_level_check check(vip_level between 0 and 4);
drop policy if exists "Room members publish own noble entry" on public.noble_entry_events;
create policy "Room members publish own noble entry" on public.noble_entry_events for insert to authenticated
with check(user_id=(select auth.uid())
and exists(select 1 from public.party_room_members m where m.room_id=noble_entry_events.room_id and m.user_id=(select auth.uid()))
and exists(select 1 from public.noble_entry_effects e where e.user_id=(select auth.uid()) and e.effect_code=noble_entry_events.effect_code)
and exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.active_entry_effect=noble_entry_events.effect_code));