alter table public.song_catalog
  add column if not exists is_ready boolean not null default true;

update public.song_catalog
set is_ready = (coalesce(sync_status, 'ready') = 'ready')
where is_ready is distinct from (coalesce(sync_status, 'ready') = 'ready');

create index if not exists song_catalog_ready_active_title_idx
  on public.song_catalog (is_ready, is_active, title);
