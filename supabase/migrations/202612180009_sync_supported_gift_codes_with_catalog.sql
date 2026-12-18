alter table public.gift_transactions
 drop constraint if exists gift_transactions_supported_gift_code_check;
alter table public.gift_transactions
 add constraint gift_transactions_supported_gift_code_check
 check (gift_code = any (array[
  'lollipop','red_rose','starlight','heart_beat','love_letter','perfume',
  'teddy_bear','golden_mic','diamond_ring','fireworks','royal_crown',
  'love_yacht','sports_car','private_jet','angel_wings','royal_castle',
  'dragon_throne','galaxy_planet','sargam_universe',
  'heart','rose_bouquet','love_perfume','love_ferris_wheel',
  'golden_dragon','galaxy_phoenix'
 ]::text[]));