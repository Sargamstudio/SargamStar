alter table public.moment_posts
  add column if not exists recording_id uuid references public.recordings(id) on delete set null,
  add column if not exists audio_path text,
  add column if not exists mime_type text,
  add column if not exists duration_seconds integer,
  add column if not exists song_title text,
  add column if not exists score integer,
  add column if not exists video_path text;

create unique index if not exists moment_posts_recording_id_uidx
  on public.moment_posts(recording_id) where recording_id is not null;

create table if not exists public.recording_exp_rewards (
  recording_id uuid primary key references public.recordings(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  exp_awarded integer not null default 150 check (exp_awarded = 150),
  created_at timestamptz not null default now()
);
alter table public.recording_exp_rewards enable row level security;
drop policy if exists "Users read own recording rewards" on public.recording_exp_rewards;
create policy "Users read own recording rewards" on public.recording_exp_rewards
  for select to authenticated using (user_id = (select auth.uid()));

update storage.buckets
set file_size_limit=104857600,
    allowed_mime_types=array['audio/webm','audio/ogg','audio/mp4','audio/mpeg','audio/wav','video/mp4','video/quicktime']
where id='recordings';

drop function if exists public.publish_recording_as_moment(uuid,text,text,integer);
drop function if exists public.publish_recording_as_moment(uuid,text,text,integer,text);
create function public.publish_recording_as_moment(
  p_recording_id uuid,
  p_caption text,
  p_author_name text default 'Singer',
  p_score integer default null,
  p_video_path text default null
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
  v_recording public.recordings%rowtype;
  v_post_id uuid;
  v_rewarded boolean := false;
  v_rows integer;
begin
  if v_user_id is null then raise exception 'Please sign in before publishing.'; end if;
  if length(trim(coalesce(p_caption,''))) < 1 or length(trim(p_caption)) > 500 then
    raise exception 'Caption must be 1 to 500 characters.';
  end if;
  select * into v_recording from public.recordings
   where id = p_recording_id and user_id = v_user_id for update;
  if not found then raise exception 'Recording not found or not owned by you.'; end if;
  if v_recording.visibility = 'public' then
    select id into v_post_id from public.moment_posts where recording_id = p_recording_id;
    if v_post_id is not null then
      return jsonb_build_object('post_id',v_post_id,'exp_awarded',0,'already_published',true);
    end if;
  end if;
  if p_video_path is not null and (
    p_video_path not like v_user_id::text || '/%' or
    not exists(select 1 from storage.objects where bucket_id='recordings' and name=p_video_path)
  ) then
    raise exception 'The attached video is invalid or not owned by this account.';
  end if;

  insert into public.moment_posts
    (user_id,author_name,caption,recording_id,audio_path,mime_type,duration_seconds,song_title,score,video_path)
  values
    (v_user_id,left(coalesce(nullif(trim(p_author_name),''),'Singer'),60),trim(p_caption),
     v_recording.id,v_recording.audio_path,v_recording.mime_type,v_recording.duration_seconds,
     v_recording.title,greatest(0,least(coalesce(p_score,0),100)),p_video_path)
  returning id into v_post_id;

  update public.recordings set visibility='public' where id=p_recording_id;
  insert into public.recording_exp_rewards(recording_id,user_id)
  values(p_recording_id,v_user_id) on conflict(recording_id) do nothing;
  get diagnostics v_rows = row_count;
  if v_rows = 1 then
    v_rewarded := true;
    insert into public.singer_progress(user_id,level,exp,total_exp)
    values(v_user_id,1,150,150)
    on conflict(user_id) do update set
      total_exp=public.singer_progress.total_exp+150,
      exp=mod(public.singer_progress.total_exp+150,2000)::integer,
      level=((public.singer_progress.total_exp+150)/2000)::integer+1,
      updated_at=now();
  end if;
  return jsonb_build_object('post_id',v_post_id,'exp_awarded',case when v_rewarded then 150 else 0 end,'already_published',false);
end;
$$;
revoke all on function public.publish_recording_as_moment(uuid,text,text,integer,text) from public;
grant execute on function public.publish_recording_as_moment(uuid,text,text,integer,text) to authenticated;

drop policy if exists "Signed-in users can read published recording audio" on storage.objects;
create policy "Signed-in users can read published recording audio" on storage.objects
  for select to authenticated using (
    bucket_id='recordings' and exists (
      select 1 from public.recordings r
      where r.audio_path = storage.objects.name and r.visibility='public'
    )
  );

drop policy if exists "Signed-in users can read published Moment videos" on storage.objects;
create policy "Signed-in users can read published Moment videos" on storage.objects
for select to authenticated using (
  bucket_id='recordings' and exists (
    select 1 from public.moment_posts p where p.video_path=storage.objects.name
  )
);
