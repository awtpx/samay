import 'package:flutter/foundation.dart';

class CuePortalController {
  VoidCallback? onReload;
  VoidCallback? onGoBack;
  VoidCallback? onNavigateToAttendance;
  VoidCallback? onScanNow;
  VoidCallback? onInspectDom;

  void reload() => onReload?.call();
  void goBack() => onGoBack?.call();
  void navigateToAttendance() => onNavigateToAttendance?.call();
  void scanNow() => onScanNow?.call();
  void inspectDom() => onInspectDom?.call();
}
