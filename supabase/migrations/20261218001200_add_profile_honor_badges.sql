alter table public.profiles
  add column if not exists profile_honor_badges jsonb not null
  default '[null,null,null,null]'::jsonb;
alter table public.profiles
  drop constraint if exists profiles_profile_honor_badges_array_check;
alter table public.profiles
  add constraint profiles_profile_honor_badges_array_check
  check (jsonb_typeof(profile_honor_badges) = 'array'
    and jsonb_array_length(profile_honor_badges) = 4);
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname='supabase_realtime' and schemaname='public' and tablename='profiles'
  ) then
    alter publication supabase_realtime add table public.profiles;
  end if;
end $$;