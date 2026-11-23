import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Round profile picture. Shows the first letter of the name when there's
/// no photo, or when the photo can't be loaded.
class UserAvatar extends StatelessWidget {
  final String name;

  /// A saved photo (`data:image/...`), a web address, or a file on this phone.
  final String? photoUrl;

  final double size;
  final Color background;
  final Color foreground;
  final Color? borderColor;

  const UserAvatar({
    super.key,
    required this.name,
    required this.photoUrl,
    required this.size,
    required this.background,
    required this.foreground,
    this.borderColor,
  });

  // The last photo turned back into a picture, so the same photo is not
  // decoded again on every redraw (that would make it flicker).
  static String? _lastData;
  static MemoryImage? _lastImage;

  /// A saved photo (`data:image/...;base64,...`) is shown from memory.
  /// Network for web addresses (and on web, where picked photos are blob
  /// addresses). A file on the phone otherwise.
  static ImageProvider? imageFor(String? url) {
    if (url == null || url.isEmpty) return null;
    if (url.startsWith('data:image/')) {
      if (url == _lastData) return _lastImage;
      final comma = url.indexOf(',');
      if (comma < 0) return null;
      try {
        _lastImage = MemoryImage(base64Decode(url.substring(comma + 1)));
        _lastData = url;
        return _lastImage;
      } on FormatException {
        return null;
      }
    }
    final isWebAddress =
        url.startsWith('http://') ||
        url.startsWith('https://') ||
        url.startsWith('blob:');
    if (kIsWeb || isWebAddress) return NetworkImage(url);
    return FileImage(File(url));
  }

  @override
  Widget build(BuildContext context) {
    final initial = Text(
      name.isNotEmpty ? name[0].toUpperCase() : '?',
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: size * 0.42,
        fontWeight: FontWeight.w700,
        color: foreground,
      ),
    );
    final image = imageFor(photoUrl);

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: background,
        border: borderColor == null
            ? null
            : Border.all(color: borderColor!, width: 2),
      ),
      child: image == null
          ? initial
          : Image(
              image: image,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => initial,
            ),
    );
  }
}
