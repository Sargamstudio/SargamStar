# Sargam Star vocal pitch + lyrics sync integration

These are additive modules. Existing screens, routes, recording code and audio players are not replaced.

## 1. Apply the Supabase migration

Apply `supabase/migrations/20261218000100_add_vocal_sync_lines.sql` to the existing Supabase project before calling `VocalSyncRepository`. This adds only one JSONB column to `song_catalog`; it does not rewrite existing rows.

## 2. Add the Pitch Line control at the top of the singing area

Import:

```dart
import 'widgets/sargam_pitch_line_control.dart';
import 'models/vocal_sync_line.dart';
```

Place it near the top of the existing singing `Column`, before the lyrics panel:

```dart
SargamPitchLineControl(
  player: _musicPlayer,
  pitchMap: widget.pitchMap,
  vocalLines: vocalSyncLines, // loaded from VocalSyncRepository
  liveMidiPitch: liveMidiPitch, // ValueNotifier<double?> from the existing mic PCM pipeline
),
```

The widget includes the graphic-equalizer toggle, AnimatedSize/AnimatedOpacity, scrolling blue pitch blocks, center playhead, live cursor, hit glow and compact grade badge. It accepts existing `pitchMap` points shaped like `{'t': milliseconds, 'm': midi, 'c': confidence}`, or the new line-based timing model.

## 3. Use the exact lyrics sweep

In the lyrics area, use:

```dart
SyncedLyricsSweep(
  player: _musicPlayer,
  lines: vocalSyncLines,
  initialOffset: _lyricsOffset,
  onOffsetChanged: (value) => _lyricsOffset = value,
)
```

This uses the just_audio clock, explicit vocal start/end milliseconds, a 0–1 sweep fill, center scrolling, instrumental countdown and ±0.1 second sync adjustment. Keep the old LRC renderer as a fallback for songs that do not yet have `vocal_sync_lines`.

## 4. Add the sync marker to the song upload flow

After the uploaded/selected audio is loaded into the existing `AudioPlayer`, open the generator in a bottom sheet or dedicated route:

```dart
LineByLineSyncGenerator(
  player: _player,
  lyrics: _lyrics.text, // original pasted text; do not normalize or rewrite it
  onSave: (lines) async {
    await VocalSyncRepository().save(songId: songId, lines: lines);
  },
)
```

Mark Start when each vocal line enters and End when it finishes. Preview seeks to one second before the marked start. Fine Tune shifts both boundaries by 50 ms. The Save action is enabled only when every non-blank line has a valid interval.

## 5. Live microphone pitch feed

`LivePitchDetector` is a pure PCM helper:

```dart
final detector = const LivePitchDetector();
final liveMidiPitch = ValueNotifier<double?>(null);

// In the existing recorder's PCM callback (mono signed 16-bit little-endian):
liveMidiPitch.value = detector.detectMidi(pcmFrame, sampleRate: 48000);
```

Do not start a second recorder beside the existing recording session: Android may reject simultaneous microphone capture or route audio unexpectedly. The current app's file-recording service does not expose PCM frames yet, so the live detector is deliberately an integration hook rather than silently opening another mic. Until a PCM callback is wired, the pitch widget shows its smooth fallback cursor. Dispose the notifier with the owner.

## Timing and accuracy notes

- Timestamps are exact to the audio player's millisecond position at the instant the user marks them; the accuracy of the vocal boundary still depends on the user marking the true voice onset/offset.
- No duration-based estimate is labelled exact. Automatic forced alignment would require a separate speech/audio alignment model.
- The app uses Supabase, not Firestore. `VocalSyncRepository` writes to Supabase `song_catalog.vocal_sync_lines`.
- The widgets use the player's position stream (16–50 ms sampling) and CustomPainter. Flutter does not guarantee hard real-time 60 fps on every device; this is frame-efficient UI rendering, not a real-time audio DSP guarantee.
