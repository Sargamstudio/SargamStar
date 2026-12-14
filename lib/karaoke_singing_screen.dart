import 'package:flutter/widgets.dart';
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
    super.lyricsLrc,
    super.freeStyle,
  });
}
