#!/usr/bin/env node
/**
 * Bulk import licensed karaoke assets into Sargam Star's Supabase catalog.
 *
 * Required environment:
 *   SUPABASE_URL=https://<project-ref>.supabase.co
 *   SUPABASE_SERVICE_ROLE_KEY=<server-only service role key>
 *
 * Usage:
 *   node import_indian_songs.js ./songs-manifest.json
 *   node import_indian_songs.js ./songs-manifest.json --dry-run
 *
 * Manifest format: a JSON array. Paths are local filesystem paths relative to
 * the manifest file. This script intentionally contains no copyrighted seed
 * recordings or lyrics; import only assets for which you have distribution,
 * karaoke-adaptation and lyric-display rights.
 */
const fs = require('node:fs/promises');
const path = require('node:path');
const { createClient } = require('@supabase/supabase-js');

const BUCKET = 'song-catalog';
const LANGUAGES = new Set([
  'Hindi', 'Punjabi', 'Bhojpuri', 'Marathi', 'Tamil',
  'Telugu', 'Bengali', 'Other Indian',
]);
const AUDIO_TYPES = new Map([
  ['.mp3', 'audio/mpeg'], ['.m4a', 'audio/mp4'], ['.mp4', 'audio/mp4'],
  ['.wav', 'audio/wav'], ['.aac', 'audio/aac'], ['.ogg', 'audio/ogg'],
  ['.flac', 'audio/flac'],
]);
const IMAGE_TYPES = new Map([
  ['.jpg', 'image/jpeg'], ['.jpeg', 'image/jpeg'],
  ['.png', 'image/png'], ['.webp', 'image/webp'],
]);

function required(value, label) {
  if (typeof value !== 'string' || !value.trim()) {
    throw new Error(label + ' is required.');
  }
  return value.trim();
}
function safeFileName(name) {
  return name.normalize('NFKD').replace(/[^a-zA-Z0-9._-]+/g, '_').slice(0, 100) || 'asset';
}
function assertLrc(text, label) {
  if (!/^\s*\[\d{1,2}:\d{2}(?:[.:]\d{1,3})?\]/m.test(text)) {
    throw new Error(label + ' must contain valid [mm:ss.xx] LRC timestamps.');
  }
}
async function readAsset(manifestDir, fileName, typeMap, label) {
  const fullPath = path.resolve(manifestDir, required(fileName, label));
  const extension = path.extname(fullPath).toLowerCase();
  const contentType = typeMap.get(extension);
  if (!contentType) throw new Error(label + ' has an unsupported file extension: ' + extension);
  const data = await fs.readFile(fullPath);
  if (!data.length) throw new Error(label + ' is empty.');
  return { fullPath, data, contentType, name: path.basename(fullPath) };
}

async function main() {
  const manifestArg = process.argv[2];
  if (!manifestArg) throw new Error('Pass a JSON manifest file path.');
  const dryRun = process.argv.includes('--dry-run');
  const manifestPath = path.resolve(manifestArg);
  const manifestDir = path.dirname(manifestPath);
  const manifest = JSON.parse(await fs.readFile(manifestPath, 'utf8'));
  if (!Array.isArray(manifest) || manifest.length === 0) {
    throw new Error('Manifest must be a non-empty JSON array of song records.');
  }

  const url = required(process.env.SUPABASE_URL, 'SUPABASE_URL');
  const serviceKey = required(process.env.SUPABASE_SERVICE_ROLE_KEY, 'SUPABASE_SERVICE_ROLE_KEY');
  if (!/^https:\/\//.test(url)) throw new Error('SUPABASE_URL must use HTTPS.');
  const supabase = createClient(url, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const seen = new Set();
  let imported = 0;
  for (let index = 0; index < manifest.length; index++) {
    const item = manifest[index];
    const title = required(item.title, 'songs[' + index + '].title');
    const artist = required(item.artist_name, 'songs[' + index + '].artist_name');
    const language = required(item.language, 'songs[' + index + '].language');
    const category = required(item.category, 'songs[' + index + '].category');
    const licenseName = required(item.license_name, 'songs[' + index + '].license_name');
    const licenseUrl = required(item.license_url, 'songs[' + index + '].license_url');
    const copyrightNotice = required(item.copyright_notice, 'songs[' + index + '].copyright_notice');
    if (!LANGUAGES.has(language)) throw new Error('Unsupported language for "' + title + '": ' + language);
    if (!/^https?:\/\//.test(licenseUrl)) throw new Error('license_url must be an HTTP(S) URL for "' + title + '".');
    if (!Number.isInteger(item.duration_seconds) || item.duration_seconds < 1 || item.duration_seconds > 3600) {
      throw new Error('duration_seconds must be an integer from 1 to 3600 for "' + title + '".');
    }
    const normalized = title.toLocaleLowerCase('en-IN') + '|' + artist.toLocaleLowerCase('en-IN');
    if (seen.has(normalized)) throw new Error('Duplicate title/artist in manifest: ' + title);
    seen.add(normalized);

    const audio = await readAsset(manifestDir, item.audio_file, AUDIO_TYPES, title + ' audio_file');
    const cover = item.cover_file
      ? await readAsset(manifestDir, item.cover_file, IMAGE_TYPES, title + ' cover_file')
      : null;
    const lyrics = item.lyrics_file
      ? await fs.readFile(path.resolve(manifestDir, item.lyrics_file), 'utf8')
      : (typeof item.lyrics_lrc === 'string' ? item.lyrics_lrc : '');
    if (lyrics) assertLrc(lyrics, title + ' lyrics');

    const base = 'imports/' + safeFileName(title) + '_' + Date.now() + '_' + index;
    const audioPath = base + path.extname(audio.fullPath).toLowerCase();
    const coverPath = cover ? base + '_cover' + path.extname(cover.fullPath).toLowerCase() : null;

    console.log((dryRun ? '[DRY RUN] ' : '') + 'Validate: ' + title + ' — ' + artist);
    if (dryRun) continue;

    const audioUpload = await supabase.storage.from(BUCKET).upload(audioPath, audio.data, {
      contentType: audio.contentType, upsert: false,
    });
    if (audioUpload.error) throw audioUpload.error;

    try {
      if (cover && coverPath) {
        const coverUpload = await supabase.storage.from(BUCKET).upload(coverPath, cover.data, {
          contentType: cover.contentType, upsert: false,
        });
        if (coverUpload.error) throw coverUpload.error;
      }

      const { error: insertError } = await supabase.from('song_catalog').insert({
        title,
        artist_name: artist,
        language,
        category,
        source: 'catalog',
        duration_seconds: item.duration_seconds,
        audio_path: audioPath,
        lyrics_lrc: lyrics || null,
        cover_path: coverPath,
        license_name: licenseName,
        license_url: licenseUrl,
        copyright_notice: copyrightNotice,
        is_active: true,
      });
      if (insertError) throw insertError;
      imported++;
      console.log('Imported: ' + title);
    } catch (error) {
      const paths = [audioPath, ...(coverPath ? [coverPath] : [])];
      await supabase.storage.from(BUCKET).remove(paths);
      throw error;
    }
  }

  console.log(dryRun
    ? 'Validation complete. No files or database rows were changed.'
    : 'Import complete: ' + imported + ' karaoke tracks published.');
}

main().catch((error) => {
  console.error('Import failed:', error.message || error);
  process.exitCode = 1;
});
