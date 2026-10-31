import 'package:image_picker/image_picker.dart';

/// Picks a profile photo from the camera or the photo library.
/// A class so tests can swap in a fake.
class PhotoPicker {
  const PhotoPicker();

  static final _picker = ImagePicker();

  /// False on Windows, macOS, Linux and web, which have no camera picker.
  bool get canTakePhoto => _picker.supportsImageSource(ImageSource.camera);

  /// The picked photo's path, or null if the user backed out.
  /// Throws a PlatformException if access is blocked.
  Future<String?> pick({required bool camera}) async {
    final file = await _picker.pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      preferredCameraDevice: CameraDevice.front,
      // A profile photo only shows small. This keeps the file light for
      // when it gets uploaded to the server.
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
    );
    return file?.path;
  }
}
