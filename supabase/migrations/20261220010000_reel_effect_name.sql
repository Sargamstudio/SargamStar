alter table public.reels add column if not exists effect_name text not null default 'Original' check (effect_name in ('Original','Warm','Cool','Mono','Dream','Vintage'));
