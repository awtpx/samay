import 'dart:math' as math;

const String fallbackAppVersion = '1.0.15';
const int fallbackBuildCode = 234;

bool isPopupVersionLabel(String? versionLabel) {
  return (versionLabel ?? '').trim().toUpperCase().startsWith('POPUP:');
}

List<int> parseVersionParts(String version) {
  final cleaned = version
      .trim()
      .replaceFirst(RegExp(r'^[vV]+'), '')
      .split('-')
      .first
      .trim();
  if (cleaned.isEmpty) return const [0, 0, 0];

  final segments = cleaned
      .split('.')
      .map((part) => int.tryParse(part.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
      .take(4)
      .toList();
  while (segments.length < 3) {
    segments.add(0);
  }
  return segments;
}

int compareVersions(String versionA, String versionB) {
  final a = parseVersionParts(versionA);
  final b = parseVersionParts(versionB);
  final maxLen = math.max(a.length, b.length);
  for (var i = 0; i < maxLen; i += 1) {
    final pa = i < a.length ? a[i] : 0;
    final pb = i < b.length ? b[i] : 0;
    if (pa > pb) return 1;
    if (pa < pb) return -1;
  }
  return 0;
}

bool isRemoteUpdateNewer(
  String remoteVersionLabel, {
  String installedVersion = fallbackAppVersion,
  int installedBuildCode = fallbackBuildCode,
  int? remoteBuildCode,
}) {
  final trimmed = remoteVersionLabel.trim();
  if (trimmed.isEmpty || isPopupVersionLabel(trimmed)) return false;
  if (!RegExp(r'\d').hasMatch(trimmed)) return false;

  final cmp = compareVersions(trimmed, installedVersion);
  if (cmp > 0) return true;
  if (cmp < 0) return false;
  if (remoteBuildCode != null && remoteBuildCode > installedBuildCode) {
    return true;
  }
  return false;
}
