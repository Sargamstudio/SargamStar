alter table public.party_room_songs
 add column if not exists singing_mode text not null default 'solo'
 check (singing_mode in ('solo','collab'));
