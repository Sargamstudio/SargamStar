alter table public.song_catalog
  add column if not exists lyrics text,
  add column if not exists auto_synced_lrc text;

alter table public.party_room_songs
  add column if not exists lyrics text,
  add column if not exists auto_synced_lrc text;

update public.song_catalog
set lyrics = coalesce(lyrics, lyrics_lrc)
where lyrics is null and lyrics_lrc is not null;

update public.party_room_songs
set lyrics = coalesce(lyrics, lyrics_lrc)
where lyrics is null and lyrics_lrc is not null;
