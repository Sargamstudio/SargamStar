alter table public.profiles
  add column if not exists equipped_noble_profile_frame text not null default 'none';

alter table public.profiles
  drop constraint if exists profiles_equipped_noble_profile_frame_check;

alter table public.profiles
  add constraint profiles_equipped_noble_profile_frame_check
  check (equipped_noble_profile_frame in (
    'none',
    'noble_frame_gold',
    'noble_frame_red',
    'noble_frame_purple',
    'noble_frame_green',
    'noble_frame_blue',
    'noble_frame_pink',
    'noble_frame_cyan'
  ));
