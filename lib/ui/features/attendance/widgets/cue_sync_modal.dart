import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../../domain/models/attendance_models.dart';
import '../../../../utils/cue_extractor_script.dart';
import '../../../core/state/app_controller.dart';
import 'cue_portal_webview.dart';

class CueSyncModal extends StatefulWidget {
  const CueSyncModal({
    super.key,
    required this.userId,
    this.savedCredentials,
    this.onCredentialsCaptured,
    required this.onSynced,
  });

  final String userId;
  final CueCredentials? savedCredentials;
  final void Function(String username, String password)? onCredentialsCaptured;
  final ValueChanged<AttendanceSnapshot> onSynced;

  static Future<void> show(
    BuildContext context, {
    required String userId,
    CueCredentials? savedCredentials,
    void Function(String username, String password)? onCredentialsCaptured,
    required ValueChanged<AttendanceSnapshot> onSynced,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CueSyncModal(
        userId: userId,
        savedCredentials: savedCredentials,
        onCredentialsCaptured: onCredentialsCaptured,
        onSynced: onSynced,
      ),
    );
  }

  @override
  State<CueSyncModal> createState() => _CueSyncModalState();
}

class _CueSyncModalState extends State<CueSyncModal> {
  final CuePortalController _portalCtrl = CuePortalController();
  String _status = 'loading';
  String _currentUrl = cueAttendanceUrl;
  String? _errorBanner;
  String? _inspectSummary;
  bool _syncedOnce = false;

  String get _statusLabel {
    switch (_status) {
      case 'auth_required':
        return 'Sign in required';
      case 'cloudflare_check':
        return 'Complete Cloudflare check';
      case 'signing_in':
        return 'Signing in';
      case 'redirecting_attendance':
        return 'Opening attendance';
      case 'opening_course_overview':
        return 'Opening Course Overview';
      case 'authenticated_browsing':
        return _currentUrl.toLowerCase().contains('attend')
            ? 'Signed in • Open Course Overview'
            : 'Signed in • Navigate to attendance';
      default:
        return 'Loading portal';
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final offAttendance =
        _status == 'authenticated_browsing' &&
        !_currentUrl.toLowerCase().contains('attend');

    return Scaffold(
      backgroundColor: tokens.canvas,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
              decoration: BoxDecoration(
                color: tokens.surface,
                border: Border(
                  bottom: BorderSide(color: tokens.surfaceBorder),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.shieldCheck,
                    size: 18,
                    color: tokens.accentText,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'CUE Portal Sync',
                          style: app.fontStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: tokens.inkPrimary,
                          ),
                        ),
                        Row(
                          children: [
                            Icon(
                              LucideIcons.lock,
                              size: 10,
                              color: tokens.inkMuted,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                _currentUrl,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: app.fontStyle(
                                  fontSize: 11,
                                  color: tokens.inkMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(LucideIcons.x, color: tokens.inkSecondary),
                  ),
                ],
              ),
            ),
            // Status & Toolbar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: tokens.surfaceElevated,
                border: Border(
                  bottom: BorderSide(color: tokens.surfaceBorder),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.accentSoft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _statusLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: app.fontStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: tokens.accentText,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (!kIsWeb) ...[
                    const SizedBox(width: 4),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: _portalCtrl.goBack,
                      icon: const Icon(LucideIcons.arrowLeft, size: 16),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: _portalCtrl.reload,
                      icon: const Icon(LucideIcons.refreshCw, size: 16),
                    ),
                    if (offAttendance)
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        onPressed: _portalCtrl.navigateToAttendance,
                        icon: const Icon(LucideIcons.externalLink, size: 13),
                        label: const Text('Attendance'),
                      ),
                    const SizedBox(width: 4),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: tokens.accent,
                        foregroundColor: tokens.accentInk,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      onPressed: () {
                        _portalCtrl.scanNow();
                        app.showToast('Scanning page for attendance...');
                      },
                      icon: const Icon(LucideIcons.scanSearch, size: 14),
                      label: const Text('Read'),
                    ),
                  ],
                ],
              ),
            ),
            if (_status == 'cloudflare_check' && !kIsWeb)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                color: tokens.dueSoonStatus.bg,
                child: Text(
                  widget.savedCredentials != null
                      ? 'Credentials filled. Complete the Cloudflare verification below — Samay will click Sign In once verified.'
                      : 'Complete the Cloudflare verification below and sign in to sync your attendance.',
                  style: app.fontStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: tokens.dueSoonStatus.text,
                  ),
                ),
              ),
            if (_errorBanner != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                color: tokens.urgentStatus.bg,
                child: Text(
                  _errorBanner!,
                  style: app.fontStyle(
                    fontSize: 12,
                    color: tokens.urgentStatus.text,
                  ),
                ),
              ),
            if (_inspectSummary != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                color: tokens.chipFill,
                child: Text(
                  _inspectSummary!,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: app.fontStyle(
                    fontSize: 11,
                    color: tokens.inkSecondary,
                    mono: true,
                  ),
                ),
              ),
            Expanded(
              child: CuePortalWebView(
                userId: widget.userId,
                initialUrl: cueAttendanceUrl,
                savedCredentials: widget.savedCredentials,
                controllerRef: _portalCtrl,
                onStatusChange: (s) => setState(() {
                  _status = s;
                  if (s == 'cloudflare_check' ||
                      s == 'signing_in' ||
                      s == 'redirecting_attendance' ||
                      s == 'opening_course_overview') {
                    _errorBanner = null;
                  }
                }),
                onUrlChange: (u) => setState(() => _currentUrl = u),
                onCredentialsCaptured: widget.onCredentialsCaptured,
                onAutoLoginFailed: (err) => setState(() => _errorBanner = err),
                onLoadError: (err) => setState(() => _errorBanner = err),
                onDomInspect: (info) => setState(() => _inspectSummary = info),
                onAttendanceExtracted: (snap) {
                  if (_syncedOnce) return;
                  _syncedOnce = true;
                  widget.onSynced(snap);
                  if (mounted) Navigator.of(context).pop();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
