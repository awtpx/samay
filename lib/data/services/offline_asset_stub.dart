Future<bool> localFileExistsWithSize(String path) async => false;

Future<({String localPath, int sizeBytes})?> downloadAssetToOfflineDir({
  required String url,
  required String fileName,
}) async => null;

Future<void> deleteLocalFile(String path) async {}

Future<String?> copyFileToPersistentDir({
  required String sourcePath,
  required String folderName,
  required String targetFileName,
}) async => null;
