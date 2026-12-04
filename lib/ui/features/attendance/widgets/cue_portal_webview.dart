import '../../../../domain/models/attendance_models.dart';
import 'cue_portal_webview_web.dart'
    if (dart.library.io) 'cue_portal_webview_mobile.dart'
    as impl;

export 'cue_portal_webview_types.dart';

import 'package:flutter/widgets.dart';

class CuePortalWebView extends StatelessWidget {
  const CuePortalWebView({
    super.key,
    required this.userId,
    required this.initialUrl,
    this.savedCredentials,
    this.silent = false,
    this.controllerRef,
    this.onStatusChange,
    this.onUrlChange,
    this.onCredentialsCaptured,
    this.onAutoLoginFailed,
    this.onAttendanceExtracted,
    this.onLoadError,
    this.onDomInspect,
  });

  final String userId;
  final String initialUrl;
  final CueCredentials? savedCredentials;
  final bool silent;
  final impl.CuePortalController? controllerRef;
  final ValueChanged<String>? onStatusChange;
  final ValueChanged<String>? onUrlChange;
  final void Function(String username, String password)? onCredentialsCaptured;
  final ValueChanged<String>? onAutoLoginFailed;
  final ValueChanged<AttendanceSnapshot>? onAttendanceExtracted;
  final ValueChanged<String>? onLoadError;
  final ValueChanged<String>? onDomInspect;

  @override
  Widget build(BuildContext context) {
    return impl.PlatformCuePortalWebView(
      userId: userId,
      initialUrl: initialUrl,
      savedCredentials: savedCredentials,
      silent: silent,
      controllerRef: controllerRef,
      onStatusChange: onStatusChange,
      onUrlChange: onUrlChange,
      onCredentialsCaptured: onCredentialsCaptured,
      onAutoLoginFailed: onAutoLoginFailed,
      onAttendanceExtracted: onAttendanceExtracted,
      onLoadError: onLoadError,
      onDomInspect: onDomInspect,
    );
  }
}
