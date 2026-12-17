import 'dart:async';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Plays a transparent-looking full-screen entry VFX video.
/// The source MP4s use a black background; the color matrix converts
/// black pixels to transparent while preserving the bright VFX.
class NobleEntryVideoPlayer extends StatefulWidget {
  const NobleEntryVideoPlayer({super.key, required this.effectCode});
  final String effectCode;

  @override
  State<NobleEntryVideoPlayer> createState() => _NobleEntryVideoPlayerState();
}

class _NobleEntryVideoPlayerState extends State<NobleEntryVideoPlayer> {
  VideoPlayerController? _controller;
  bool _failed = false;
  bool _completed = false;

  String get _assetPath {
    switch (widget.effectCode) {
      case 'cyber_mecha':
        return 'assets/entry_effects/cyber_mecha.mp4';
      case 'celestial_dragon':
      case 'fire_dragon':
      default:
        return 'assets/entry_effects/fire_dragon.mp4';
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final controller = VideoPlayerController.asset(_assetPath);
    _controller = controller;
    try {
      await controller.initialize();
      controller.addListener(_handlePlaybackState);
      await controller.setLooping(false);
      await controller.setVolume(0);
      if (!mounted) return;
      setState(() {});
      await controller.play();
    } catch (_) {
      controller.removeListener(_handlePlaybackState);
      await controller.dispose();
      if (identical(_controller, controller)) _controller = null;
      if (mounted) setState(() => _failed = true);
    }
  }

  void _handlePlaybackState() {
    final controller = _controller;
    if (controller == null || _completed || !controller.value.isInitialized || !controller.value.isCompleted) return;
    _completed = true;
    controller.removeListener(_handlePlaybackState);
    _controller = null;
    unawaited(controller.dispose());
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      controller.removeListener(_handlePlaybackState);
      unawaited(controller.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_failed || controller == null || !controller.value.isInitialized) {
      return const SizedBox.expand();
    }

    return SizedBox.expand(
      child: ClipRect(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: controller.value.size.width,
            height: controller.value.size.height,
            child: ColorFiltered(
              colorFilter: const ColorFilter.matrix(<double>[
                1, 0, 0, 0, 0,
                0, 1, 0, 0, 0,
                0, 0, 1, 0, 0,
                0.2126, 0.7152, 0.0722, 0, 0,
              ]),
              child: VideoPlayer(controller),
            ),
          ),
        ),
      ),
    );
  }
}
