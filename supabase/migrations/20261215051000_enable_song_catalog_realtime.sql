-- Ensure newly uploaded songs reach every connected Flutter/web client instantly.
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (
       select 1
       from pg_publication_tables
       where pubname = 'supabase_realtime'
         and schemaname = 'public'
         and tablename = 'song_catalog'
     ) then
    alter publication supabase_realtime add table public.song_catalog;
  end if;
end
$$;
