import 'package:image_picker/image_picker.dart';
import 'video_duration_check_stub.dart'
    if (dart.library.io) 'video_duration_check_io.dart'
    if (dart.library.html) 'video_duration_check_web.dart' as platform;

Future<void> validateDirectMessageVideoDuration(XFile file) =>
    platform.validateDirectMessageVideoDuration(file);
