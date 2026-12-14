import 'package:flutter_test/flutter_test.dart';
import 'package:sargam_star/services/song_catalog_service.dart';

void main() {
  test('SongCatalogItem maps the licensed catalog fields', () {
    final song = SongCatalogItem.fromJson({
      'id': 'song-id',
      'title': 'Licensed track',
      'artist_name': 'Artist',
      'language': 'Hindi',
      'duration_seconds': 215,
      'audio_path': 'licensed/track.mp3',
      'lyrics_lrc': '[00:01.00]First line',
      'cover_path': null,
      'license_name': 'CC BY 4.0',
      'license_url': 'https://creativecommons.org/licenses/by/4.0/',
    });

    expect(song.id, 'song-id');
    expect(song.title, 'Licensed track');
    expect(song.artistName, 'Artist');
    expect(song.durationSeconds, 215);
    expect(song.audioPath, 'licensed/track.mp3');
    expect(song.lyricsLrc, '[00:01.00]First line');
    expect(song.licenseName, 'CC BY 4.0');
    expect(song.licenseUrl, 'https://creativecommons.org/licenses/by/4.0/');
  });

  test('Hindi is prioritized ahead of the other requested languages', () {
    expect(SongCatalogService.languagePriority('Hindi'), 0);
    expect(SongCatalogService.languagePriority('Bhojpuri'), 1);
    expect(SongCatalogService.languagePriority('English'), 2);
    expect(SongCatalogService.languagePriority('Tamil'), 3);
    expect(SongCatalogService.languagePriority('Marathi'), 4);
    expect(SongCatalogService.languagePriority('Bengali'), 5);
    expect(SongCatalogService.languagePriority('Other'), 6);
  });
}
