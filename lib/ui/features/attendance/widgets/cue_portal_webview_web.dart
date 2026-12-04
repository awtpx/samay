import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../domain/models/attendance_models.dart';
import '../../../../utils/attendance_logic.dart';
import '../../../../utils/cue_extractor_script.dart';
import '../../../core/state/app_controller.dart';
import 'cue_portal_webview_types.dart';

export 'cue_portal_webview_types.dart';

class PlatformCuePortalWebView extends StatefulWidget {
  const PlatformCuePortalWebView({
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
  final CuePortalController? controllerRef;
  final ValueChanged<String>? onStatusChange;
  final ValueChanged<String>? onUrlChange;
  final void Function(String username, String password)? onCredentialsCaptured;
  final ValueChanged<String>? onAutoLoginFailed;
  final ValueChanged<AttendanceSnapshot>? onAttendanceExtracted;
  final ValueChanged<String>? onLoadError;
  final ValueChanged<String>? onDomInspect;

  @override
  State<PlatformCuePortalWebView> createState() =>
      _PlatformCuePortalWebViewState();
}

class _PlatformCuePortalWebViewState extends State<PlatformCuePortalWebView> {
  final _pasteCtrl = TextEditingController();

  @override
  void dispose() {
    _pasteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.silent) return const SizedBox.shrink();
    final app = context.watch<AppController>();
    final tokens = app.tokens;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: tokens.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: tokens.surfaceBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  LucideIcons.fileSpreadsheet,
                  size: 18,
                  color: tokens.accentText,
                ),
                const SizedBox(width: 8),
                Text(
                  'Web Browser Import',
                  style: app.fontStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: tokens.inkPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Open cue.christuniversity.in in a browser tab, copy your attendance table rows or JSON, and paste below to import.',
              style: app.fontStyle(
                fontSize: 13,
                color: tokens.inkSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => launchUrl(
                Uri.parse(cuePortalUrl),
                mode: LaunchMode.externalApplication,
              ),
              icon: const Icon(LucideIcons.externalLink, size: 15),
              label: const Text('Open cue.christuniversity.in'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _pasteCtrl,
              maxLines: 8,
              decoration: InputDecoration(
                hintText:
                    'Paste copied CUE attendance rows (e.g. CS301, Cybersecurity, 22/25) or JSON...',
                filled: true,
                fillColor: tokens.inputFill,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: tokens.surfaceBorder),
                ),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: tokens.accent,
                foregroundColor: tokens.accentInk,
                minimumSize: const Size.fromHeight(54),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 17,
                ),
              ),
              onPressed: () {
                final snap = parseManualAttendanceInput(
                  _pasteCtrl.text,
                  widget.userId,
                );
                if (snap == null) {
                  widget.onLoadError?.call(
                    'Could not detect course rows. Paste tab/comma-separated rows or JSON.',
                  );
                } else {
                  widget.onAttendanceExtracted?.call(snap);
                }
              },
              child: const Text('Parse & Save Attendance'),
            ),
          ],
        ),
      ),
    );
  }
}
