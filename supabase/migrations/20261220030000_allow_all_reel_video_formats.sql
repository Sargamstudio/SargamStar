-- Accept original uploaded video formats without transcoding.
-- Supabase Storage enforces the 150 MiB size limit; MIME is unrestricted.
update storage.buckets
set allowed_mime_types = null,
    file_size_limit = 157286400,
    public = true
where id = 'reels';
