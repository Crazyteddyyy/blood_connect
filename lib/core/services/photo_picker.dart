import 'dart:convert';

import 'package:image_picker/image_picker.dart';

/// The photo is too big to save, even after shrinking.
class PhotoTooBigException implements Exception {
  const PhotoTooBigException();
}

/// Picks a profile photo from the camera or the photo library.
/// A class so tests can swap in a fake.
class PhotoPicker {
  const PhotoPicker();

  static final _picker = ImagePicker();

  /// The biggest photo we save, as text. The free Firebase plan has no file
  /// storage, so the photo is kept inside the donor's profile (1 MB max per
  /// profile in Firestore). A shrunk profile photo is far below this.
  static const maxLength = 350000;

  /// False on Windows, macOS, Linux and web, which have no camera picker.
  bool get canTakePhoto => _picker.supportsImageSource(ImageSource.camera);

  /// The picked photo, ready to save and show on any device, or null if the
  /// user backed out. It is a `data:image/jpeg;base64,...` text.
  /// Throws a PlatformException if access is blocked, and
  /// [PhotoTooBigException] if it is too big to save.
  Future<String?> pick({required bool camera}) async {
    final file = await _picker.pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      preferredCameraDevice: CameraDevice.front,
      // A profile photo only shows small, so keep it light.
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 75,
    );
    if (file == null) return null;
    final text =
        'data:image/jpeg;base64,${base64Encode(await file.readAsBytes())}';
    if (text.length > maxLength) throw const PhotoTooBigException();
    return text;
  }
}
