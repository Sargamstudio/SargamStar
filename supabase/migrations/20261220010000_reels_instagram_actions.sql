-- Instagram-style Reels interactions. Additive: preserves the existing reels,
-- reel_comments, reels_follows tables and all existing posts.
create table if not exists public.reel_likes (
  reel_id uuid not null references public.reels(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (reel_id, user_id)
);
insert into public.reel_likes(reel_id,user_id)
select r.id, liked_user from public.reels r cross join lateral unnest(r.liked_by) as liked_user
on conflict (reel_id,user_id) do nothing;

create table if not exists public.reel_reposts (
  reel_id uuid not null references public.reels(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (reel_id, user_id)
);
create table if not exists public.saved_reels (
  reel_id uuid not null references public.reels(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (reel_id, user_id)
);
create table if not exists public.hidden_reels (
  reel_id uuid not null references public.reels(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (reel_id, user_id)
);
create table if not exists public.reel_reports (
  id uuid primary key default gen_random_uuid(),
  reel_id uuid not null references public.reels(id) on delete cascade,
  reporter_id uuid not null references auth.users(id) on delete cascade,
  reason text not null check (length(trim(reason)) between 2 and 500),
  created_at timestamptz not null default now(),
  unique (reel_id, reporter_id)
);
create table if not exists public.reel_comment_likes (
  comment_id uuid not null references public.reel_comments(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (comment_id, user_id)
);
alter table public.reels add column if not exists reposts_count integer not null default 0 check (reposts_count >= 0);
alter table public.reels add column if not exists saves_count integer not null default 0 check (saves_count >= 0);
alter table public.reels add column if not exists storage_path text;

alter table public.reel_likes enable row level security;
alter table public.reel_reposts enable row level security;
alter table public.saved_reels enable row level security;
alter table public.hidden_reels enable row level security;
alter table public.reel_reports enable row level security;
alter table public.reel_comment_likes enable row level security;

drop policy if exists "reel likes visible" on public.reel_likes;
create policy "reel likes visible" on public.reel_likes for select to authenticated using (true);
drop policy if exists "users manage own reel likes" on public.reel_likes;
create policy "users manage own reel likes" on public.reel_likes for all to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
drop policy if exists "reposts visible" on public.reel_reposts;
create policy "reposts visible" on public.reel_reposts for select to authenticated using (true);
drop policy if exists "users manage own reposts" on public.reel_reposts;
create policy "users manage own reposts" on public.reel_reposts for all to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
drop policy if exists "users read own saved reels" on public.saved_reels;
create policy "users read own saved reels" on public.saved_reels for select to authenticated using ((select auth.uid()) = user_id);
drop policy if exists "users manage own saved reels" on public.saved_reels;
create policy "users manage own saved reels" on public.saved_reels for all to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
drop policy if exists "users manage own hidden reels" on public.hidden_reels;
create policy "users manage own hidden reels" on public.hidden_reels for all to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
drop policy if exists "users create own reports" on public.reel_reports;
create policy "users create own reports" on public.reel_reports for insert to authenticated with check ((select auth.uid()) = reporter_id);
drop policy if exists "users read own reports" on public.reel_reports;
create policy "users read own reports" on public.reel_reports for select to authenticated using ((select auth.uid()) = reporter_id);
drop policy if exists "comment likes visible" on public.reel_comment_likes;
create policy "comment likes visible" on public.reel_comment_likes for select to authenticated using (true);
drop policy if exists "users manage own comment likes" on public.reel_comment_likes;
create policy "users manage own comment likes" on public.reel_comment_likes for all to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

-- Canonical storage bucket name requested by the app. Keep legacy "reels" bucket
-- available so existing video URLs never break.
insert into storage.buckets(id, name, public, file_size_limit, allowed_mime_types)
values ('reels_videos', 'reels_videos', true, 157286400,
        array['video/mp4','video/quicktime','video/webm'])
on conflict (id) do update set public = true, file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;
drop policy if exists "public reel_videos read" on storage.objects;
create policy "public reel_videos read" on storage.objects for select to anon, authenticated using (bucket_id = 'reels_videos');
drop policy if exists "upload own reel_videos" on storage.objects;
create policy "upload own reel_videos" on storage.objects for insert to authenticated
with check (bucket_id = 'reels_videos' and (storage.foldername(name))[1] = (select auth.uid())::text);
drop policy if exists "delete own reel_videos" on storage.objects;
create policy "delete own reel_videos" on storage.objects for delete to authenticated
using (bucket_id = 'reels_videos' and (storage.foldername(name))[1] = (select auth.uid())::text);

create or replace function public.toggle_reel_like(p_reel_id uuid)
returns integer language plpgsql security definer set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_count integer;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if not exists (select 1 from public.reels where id = p_reel_id) then raise exception 'Reel not found'; end if;
  if exists (select 1 from public.reel_likes where reel_id = p_reel_id and user_id = v_user) then
    delete from public.reel_likes where reel_id = p_reel_id and user_id = v_user;
    update public.reels set likes_count = greatest(0, likes_count - 1),
      liked_by = array_remove(liked_by, v_user) where id = p_reel_id returning likes_count into v_count;
  else
    insert into public.reel_likes(reel_id, user_id) values (p_reel_id, v_user);
    update public.reels set likes_count = likes_count + 1,
      liked_by = case when v_user = any(liked_by) then liked_by else array_append(liked_by, v_user) end
      where id = p_reel_id returning likes_count into v_count;
  end if;
  return v_count;
end;
$$;
revoke all on function public.toggle_reel_like(uuid) from public, anon;
grant execute on function public.toggle_reel_like(uuid) to authenticated;

create or replace function public.toggle_reel_save(p_reel_id uuid)
returns integer language plpgsql security definer set search_path = ''
as $$
declare v_user uuid := auth.uid(); v_count integer;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if exists (select 1 from public.saved_reels where reel_id=p_reel_id and user_id=v_user) then
    delete from public.saved_reels where reel_id=p_reel_id and user_id=v_user;
    update public.reels set saves_count=greatest(0,saves_count-1) where id=p_reel_id returning saves_count into v_count;
  else
    insert into public.saved_reels(reel_id,user_id) values(p_reel_id,v_user);
    update public.reels set saves_count=saves_count+1 where id=p_reel_id returning saves_count into v_count;
  end if;
  if v_count is null then raise exception 'Reel not found'; end if;
  return v_count;
end;
$$;
revoke all on function public.toggle_reel_save(uuid) from public, anon;
grant execute on function public.toggle_reel_save(uuid) to authenticated;

create or replace function public.toggle_reel_repost(p_reel_id uuid)
returns integer language plpgsql security definer set search_path = ''
as $$
declare v_user uuid := auth.uid(); v_count integer;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if exists (select 1 from public.reel_reposts where reel_id=p_reel_id and user_id=v_user) then
    delete from public.reel_reposts where reel_id=p_reel_id and user_id=v_user;
    update public.reels set reposts_count=greatest(0,reposts_count-1) where id=p_reel_id returning reposts_count into v_count;
  else
    insert into public.reel_reposts(reel_id,user_id) values(p_reel_id,v_user);
    update public.reels set reposts_count=reposts_count+1 where id=p_reel_id returning reposts_count into v_count;
  end if;
  if v_count is null then raise exception 'Reel not found'; end if;
  return v_count;
end;
$$;
revoke all on function public.toggle_reel_repost(uuid) from public, anon;
grant execute on function public.toggle_reel_repost(uuid) to authenticated;

do $$
begin
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='reel_likes') then
    alter publication supabase_realtime add table public.reel_likes;
  end if;
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='reel_reposts') then
    alter publication supabase_realtime add table public.reel_reposts;
  end if;
end $$;
