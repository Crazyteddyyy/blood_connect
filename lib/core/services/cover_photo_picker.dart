import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

/// Picks a campaign cover photo from the computer or phone. A class so tests
/// can swap in a fake.
///
/// The photo is saved inside the campaign itself (Firestore, free plan, no
/// file storage), so it is shrunk first. Firestore allows 1 MB per document.
class CoverPhotoPicker {
  const CoverPhotoPicker();

  static final _picker = ImagePicker();

  /// The biggest photo we keep, in bytes after shrinking.
  static const maxBytes = 400 * 1024;

  /// The photo as picture bytes, or null if the admin backed out.
  Future<Uint8List?> pick() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      maxHeight: 800,
      imageQuality: 70,
    );
    return file?.readAsBytes();
  }
}
