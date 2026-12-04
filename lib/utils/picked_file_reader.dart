import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

Future<Uint8List?> readPickedPlatformFileBytes(PlatformFile file) async {
  try {
    return await file.readAsBytes();
  } catch (_) {
    return null;
  }
}

/// Safe cross-platform access to `PlatformFile.path` (`file_picker` throws on Web).
String? readPickedPlatformFileUri(PlatformFile file) {
  if (kIsWeb) return null;
  try {
    return file.path;
  } catch (_) {
    return null;
  }
}

int? readPickedPlatformFileSize(PlatformFile file, Uint8List? bytes) {
  try {
    final len = file.lengthSync();
    if (len != null && len > 0) return len;
  } catch (_) {}
  return bytes != null && bytes.isNotEmpty ? bytes.length : null;
}
