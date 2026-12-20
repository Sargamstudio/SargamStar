create table if not exists public.reels(id uuid primary key default gen_random_uuid(),creator_id uuid not null references auth.users(id) on delete cascade,creator_name text not null default 'Singer',creator_avatar text not null default '',video_url text not null,caption text not null default '',song_name text not null default '',likes_count integer not null default 0 check(likes_count>=0),liked_by uuid[] not null default '{}',comments_count integer not null default 0 check(comments_count>=0),shares_count integer not null default 0 check(shares_count>=0),total_gift_coins bigint not null default 0 check(total_gift_coins>=0),created_at timestamptz not null default now());
create table if not exists public.reel_comments(id uuid primary key default gen_random_uuid(),reel_id uuid not null references public.reels(id) on delete cascade,user_id uuid not null references auth.users(id) on delete cascade,user_name text not null default 'Singer',user_avatar text not null default '',body text not null check(length(trim(body)) between 1 and 1000),created_at timestamptz not null default now());
create table if not exists public.reels_follows(id uuid primary key default gen_random_uuid(),follower_id uuid not null references auth.users(id) on delete cascade,creator_id uuid not null references auth.users(id) on delete cascade,created_at timestamptz not null default now(),unique(follower_id,creator_id),check(follower_id<>creator_id));
alter table public.reels enable row level security;alter table public.reel_comments enable row level security;alter table public.reels_follows enable row level security;
create policy "reels public read" on public.reels for select to anon,authenticated using(true);
create policy "creator inserts own reels" on public.reels for insert to authenticated with check((select auth.uid())=creator_id);
create policy "creator deletes own reels" on public.reels for delete to authenticated using((select auth.uid())=creator_id);
create policy "comments public read" on public.reel_comments for select to anon,authenticated using(true);
create policy "signed in comment" on public.reel_comments for insert to authenticated with check((select auth.uid())=user_id);
create policy "follow own rows" on public.reels_follows for all to authenticated using((select auth.uid())=follower_id) with check((select auth.uid())=follower_id);
create index if not exists reels_created_idx on public.reels(created_at desc);create index if not exists reel_comments_idx on public.reel_comments(reel_id,created_at);
create or replace function public.toggle_reel_like(p_reel_id uuid) returns integer language plpgsql security definer set search_path='' as $$ declare u uuid:=auth.uid();n integer;begin if u is null then raise exception 'Authentication required';end if;update public.reels set liked_by=case when u=any(liked_by) then array_remove(liked_by,u) else array_append(liked_by,u) end,likes_count=greatest(0,likes_count+case when u=any(liked_by) then -1 else 1 end) where id=p_reel_id returning likes_count into n;if n is null then raise exception 'Reel not found';end if;return n;end $$;
create or replace function public.increment_reel_share_count(p_reel_id uuid) returns integer language plpgsql security definer set search_path='' as $ declare n integer;begin if auth.uid() is null then raise exception 'Authentication required';end if;update public.reels set shares_count=shares_count+1 where id=p_reel_id returning shares_count into n;if n is null then raise exception 'Reel not found';end if;return n;end $$;
create or replace function public.sync_reel_comment_count() returns trigger language plpgsql security definer set search_path='' as $$ begin if tg_op='INSERT' then update public.reels set comments_count=comments_count+1 where id=new.reel_id;return new;end if;if tg_op='DELETE' then update public.reels set comments_count=greatest(0,comments_count-1) where id=old.reel_id;return old;end if;return null;end $$;
drop trigger if exists reel_comment_count_trigger on public.reel_comments;create trigger reel_comment_count_trigger after insert or delete on public.reel_comments for each row execute function public.sync_reel_comment_count();
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('reels','reels',true,157286400,array['video/mp4','video/quicktime','video/webm']) on conflict(id) do update set public=true,file_size_limit=157286400,allowed_mime_types=excluded.allowed_mime_types;
create policy "public reel video read" on storage.objects for select to anon,authenticated using(bucket_id='reels');
create policy "upload own reel video" on storage.objects for insert to authenticated with check(bucket_id='reels' and (storage.foldername(name))[1]=(select auth.uid())::text);

create table if not exists public.reel_gift_events(
 id uuid primary key default gen_random_uuid(), reel_id uuid not null references public.reels(id) on delete cascade,
 sender_name text not null default 'Singer',sender_avatar text,receiver_name text not null default 'Singer',receiver_avatar text,
 gift_name text not null default 'Gift',gift_icon text not null default '🎁',gift_code text not null,
 quantity integer not null default 1,coin_price integer not null default 0,animation_video_url text,created_at timestamptz not null default now());
alter table public.reel_gift_events enable row level security;
create policy "reel gift effects public read" on public.reel_gift_events for select to anon,authenticated using(true);
create index if not exists reel_gift_events_reel_created_idx on public.reel_gift_events(reel_id,created_at desc);
create or replace function public.add_reel_gift_counter() returns trigger language plpgsql security definer set search_path='' as $reel_gift$
declare g record; sender record; receiver record;
begin
 if new.context_type='reel' and new.context_id is not null then
  update public.reels set total_gift_coins=total_gift_coins+greatest(0,new.gift_star_value) where id=new.context_id and creator_id=new.recipient_id;
  select name,icon,coin_price,animation_video_url into g from public.gifts where gift_code=new.gift_code;
  select display_name,avatar_url into sender from public.profiles where id=new.sender_id;
  select display_name,avatar_url into receiver from public.profiles where id=new.recipient_id;
  insert into public.reel_gift_events(reel_id,sender_name,sender_avatar,receiver_name,receiver_avatar,gift_name,gift_icon,gift_code,quantity,coin_price,animation_video_url)
  values(new.context_id,coalesce(sender.display_name,'Singer'),sender.avatar_url,coalesce(receiver.display_name,'Singer'),receiver.avatar_url,coalesce(g.name,'Gift'),coalesce(g.icon,'🎁'),new.gift_code,new.quantity,coalesce(g.coin_price,0),g.animation_video_url);
 end if;
 return new;
end $reel_gift$;
drop trigger if exists reel_gift_counter_trigger on public.gift_transactions;
create trigger reel_gift_counter_trigger after insert on public.gift_transactions for each row execute function public.add_reel_gift_counter();

revoke all on function public.toggle_reel_like(uuid) from public, anon;
grant execute on function public.toggle_reel_like(uuid) to authenticated;
revoke all on function public.increment_reel_share_count(uuid) from public, anon;
grant execute on function public.increment_reel_share_count(uuid) to authenticated;
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND schemaname='public' AND tablename='reels') THEN ALTER PUBLICATION supabase_realtime ADD TABLE public.reels; END IF; IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND schemaname='public' AND tablename='reel_comments') THEN ALTER PUBLICATION supabase_realtime ADD TABLE public.reel_comments; END IF; END $$;

revoke all on function public.add_reel_gift_counter() from public, anon, authenticated;
revoke all on function public.sync_reel_comment_count() from public, anon, authenticated;

DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND schemaname='public' AND tablename='reel_gift_events') THEN ALTER PUBLICATION supabase_realtime ADD TABLE public.reel_gift_events; END IF; END $$;

-- Explicit Data API privileges (Supabase no longer auto-exposes newly created public tables).
-- RLS policies above remain the row-level security boundary.
grant select on table public.reels, public.reel_comments, public.reel_gift_events to anon, authenticated;
grant insert, delete on table public.reels to authenticated;
grant insert on table public.reel_comments to authenticated;
grant select, insert, update, delete on table public.reel_likes, public.reel_comment_likes, public.reel_reposts, public.reels_follows, public.saved_reels, public.hidden_reels to authenticated;
grant select, insert on table public.reel_reports to authenticated;
