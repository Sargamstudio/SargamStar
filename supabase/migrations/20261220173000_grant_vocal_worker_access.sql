-- The scheduled CPU worker uses the server-only service_role key.
-- Grant only the table operations required to claim and complete song analysis.
grant select, update on table public.song_catalog to service_role;
