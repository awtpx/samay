import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

Future<bool> localFileExistsWithSize(String path) async {
  try {
    final file = File(path);
    if (!await file.exists()) return false;
    return (await file.length()) > 0;
  } catch (_) {
    return false;
  }
}

Future<({String localPath, int sizeBytes})?> downloadAssetToOfflineDir({
  required String url,
  required String fileName,
}) async {
  try {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'samay-assets'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final destPath = p.join(dir.path, fileName);
    final tmpPath = '$destPath.tmp';
    final res = await http
        .get(Uri.parse(url))
        .timeout(const Duration(seconds: 60));
    if (res.statusCode < 200 || res.statusCode >= 300 || res.bodyBytes.isEmpty) {
      return null;
    }
    final tmpFile = File(tmpPath);
    await tmpFile.writeAsBytes(res.bodyBytes, flush: true);
    final finalFile = await tmpFile.rename(destPath);
    return (localPath: finalFile.path, sizeBytes: res.bodyBytes.length);
  } catch (_) {
    return null;
  }
}

Future<void> deleteLocalFile(String path) async {
  try {
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  } catch (_) {}
}

Future<String?> copyFileToPersistentDir({
  required String sourcePath,
  required String folderName,
  required String targetFileName,
}) async {
  try {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, folderName));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final src = File(sourcePath);
    if (!await src.exists()) return null;
    final dest = File(p.join(dir.path, targetFileName));
    await src.copy(dest.path);
    return dest.path;
  } catch (_) {
    return null;
  }
}
