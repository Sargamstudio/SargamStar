import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

Future<void> validateDirectMessageVideoDuration(XFile file) async {
  final controller = VideoPlayerController.networkUrl(Uri.parse(file.path));
  try {
    await controller.initialize();
    if (controller.value.duration > const Duration(minutes: 1)) {
      throw StateError('Video 1 minute se chhota hona chahiye.');
    }
  } finally {
    await controller.dispose();
  }
}
