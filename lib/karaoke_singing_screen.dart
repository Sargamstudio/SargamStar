import 'recording_screen.dart';

/// Public singing-screen name. Existing app routes can migrate to this widget
/// without changing song metadata or the recording flow.
class KaraokeSingingScreen extends KaraokeRecordingScreen {
  const KaraokeSingingScreen({
    super.key,
    super.songTitle,
    super.songName,
    super.artistName,
    super.mode,
    super.isDuet,
    super.musicUrl,
    super.originalAudioUrl,
    super.pitchMap,
    super.lyricsLrc,
    super.freeStyle,
  });
}
