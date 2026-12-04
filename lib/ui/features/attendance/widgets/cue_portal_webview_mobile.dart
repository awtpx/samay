import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../../domain/models/attendance_models.dart';
import '../../../../utils/attendance_logic.dart';
import '../../../../utils/cue_extractor_script.dart';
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
  late final WebViewController _webView;
  Timer? _autoLoginWatchdog;

  @override
  void initState() {
    super.initState();
    _webView = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'SamayCueBridge',
        onMessageReceived: (msg) => _handleBridgeMessage(msg.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (req) {
            final uri = Uri.tryParse(req.url);
            if (uri == null || uri.scheme.toLowerCase() != 'https') {
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
          onPageStarted: (url) {
            widget.onUrlChange?.call(url);
            widget.onStatusChange?.call('loading');
          },
          onPageFinished: (url) async {
            widget.onUrlChange?.call(url);
            await _injectExtractor();
          },
          onWebResourceError: (err) {
            widget.onLoadError?.call(err.description);
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.initialUrl));

    widget.controllerRef?.onReload = () => _webView.reload();
    widget.controllerRef?.onGoBack = () async {
      if (await _webView.canGoBack()) {
        await _webView.goBack();
      }
    };
    widget.controllerRef?.onNavigateToAttendance = () {
      _webView.loadRequest(Uri.parse(cueAttendanceUrl));
    };
    widget.controllerRef?.onScanNow = () {
      _webView.runJavaScript(
        'if (window.__samayScanCueAttendance) { window.__samayScanCueAttendance(true); }',
      );
    };
    widget.controllerRef?.onInspectDom = () {
      _webView.runJavaScript(
        'if (window.__samayInspectDom) { window.__samayInspectDom(); }',
      );
    };
  }

  void _startAutoLoginWatchdog() {
    _autoLoginWatchdog?.cancel();
    _autoLoginWatchdog = Timer(const Duration(seconds: 10), () {
      widget.onAutoLoginFailed?.call(
        'Auto-login timed out. Complete sign-in or Cloudflare verification manually.',
      );
    });
  }

  Future<void> _injectExtractor() async {
    try {
      await _webView.runJavaScript(buildCueExtractorScript());
    } catch (_) {}
  }

  Future<void> _handleBridgeMessage(String raw) async {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      final type = decoded['type']?.toString();

      switch (type) {
        case 'PORTAL_STATUS':
          final status = decoded['status']?.toString() ?? 'loading';
          final url = decoded['url']?.toString() ?? '';
          if (url.isNotEmpty) widget.onUrlChange?.call(url);
          widget.onStatusChange?.call(status);
          if ((status == 'auth_required' || status == 'cloudflare_check') &&
              widget.savedCredentials != null) {
            final u = jsonEncode(widget.savedCredentials!.username);
            final p = jsonEncode(widget.savedCredentials!.password);
            await _webView.runJavaScript(
              'if (window.__samayFillCueCredentials) { window.__samayFillCueCredentials($u, $p, true); }',
            );
            if (status == 'cloudflare_check') {
              // Never time out while waiting for the user to finish human verification.
              _autoLoginWatchdog?.cancel();
            } else {
              _startAutoLoginWatchdog();
            }
          } else if (status == 'signing_in') {
            _startAutoLoginWatchdog();
          } else if (status == 'cloudflare_check') {
            _autoLoginWatchdog?.cancel();
          } else {
            _autoLoginWatchdog?.cancel();
          }
          break;
        case 'CUE_CREDENTIAL_CAPTURE':
          final u = decoded['username']?.toString() ?? '';
          final p = decoded['password']?.toString() ?? '';
          if (u.isNotEmpty && p.isNotEmpty) {
            widget.onCredentialsCaptured?.call(u, p);
          }
          break;
        case 'AUTO_LOGIN_FAILED':
          _autoLoginWatchdog?.cancel();
          widget.onAutoLoginFailed?.call(
            decoded['reason']?.toString() ?? 'Portal rejected saved credentials.',
          );
          break;
        case 'ATTENDANCE_DATA':
          _autoLoginWatchdog?.cancel();
          final payload = decoded['payload'];
          if (payload is Map<String, dynamic>) {
            final snap = normalizeAttendanceSnapshot(payload, widget.userId);
            if (snap != null) {
              if (widget.silent) {
                await _webView.runJavaScript(
                  'if (window.__samayStopScanner) { window.__samayStopScanner(); }',
                );
              }
              widget.onAttendanceExtracted?.call(snap);
            }
          }
          break;
        case 'DOM_INSPECT':
          final url = decoded['url']?.toString() ?? '';
          final count = decoded['tableCount']?.toString() ?? '0';
          final preview = decoded['bodyPreview']?.toString() ?? '';
          widget.onDomInspect?.call('Tables: $count • $url\n$preview');
          break;
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _autoLoginWatchdog?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.silent) {
      return IgnorePointer(
        child: Opacity(
          opacity: 0.01,
          child: SizedBox(
            width: 1,
            height: 1,
            child: WebViewWidget(controller: _webView),
          ),
        ),
      );
    }
    return WebViewWidget(controller: _webView);
  }
}
