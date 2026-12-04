import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/services/apk_updater_service.dart';

Future<bool> exportIcsContent(String fileName, String content) async {
  final apk = ApkUpdaterService();
  if (apk.isSupported) {
    final handled = await apk.shareCalendarIcs(fileName, content);
    if (handled) return true;
  }

  final dir = await getTemporaryDirectory();
  final file = File(p.join(dir.path, fileName));
  await file.writeAsString(content);
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: 'text/calendar')],
      subject: 'Samay Deadlines Calendar',
    ),
  );
  return true;
}
