alter table public.profiles
  add column if not exists equipped_noble_tier text not null default 'none';
alter table public.profiles
  drop constraint if exists profiles_equipped_noble_tier_check;
alter table public.profiles
  add constraint profiles_equipped_noble_tier_check
  check (equipped_noble_tier in ('none','noble_1','noble_2','noble_3','noble_4'));
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname='supabase_realtime' and schemaname='public' and tablename='profiles'
  ) then
    alter publication supabase_realtime add table public.profiles;
  end if;
end $$;