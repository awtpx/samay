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
  WebViewController? _webView;
  Timer? _autoLoginWatchdog;
  bool _disposed = false;
  bool _attendanceEmitted = false;
  String? _lastCredentialsFillUrl;

  @override
  void initState() {
    super.initState();
    WebViewController? controller;
    try {
      controller = WebViewController()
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
              _lastCredentialsFillUrl = null;
              if (!mounted || _disposed) return;
              widget.onUrlChange?.call(url);
              widget.onStatusChange?.call('loading');
            },
            onPageFinished: (url) async {
              if (!mounted || _disposed) return;
              widget.onUrlChange?.call(url);
              await _injectExtractor();
            },
            onWebResourceError: (err) {
              if (!mounted || _disposed) return;
              widget.onLoadError?.call(err.description);
            },
          ),
        )
        ..loadRequest(Uri.parse(widget.initialUrl));
    } catch (_) {
      // Desktop / widget-test host without a native WebViewPlatform registered.
      controller = null;
    }
    _webView = controller;

    widget.controllerRef?.onReload = () => _webView?.reload();
    widget.controllerRef?.onGoBack = () async {
      final wv = _webView;
      if (wv != null && await wv.canGoBack()) {
        await wv.goBack();
      }
    };
    widget.controllerRef?.onNavigateToAttendance = () {
      _webView?.loadRequest(Uri.parse(cueAttendanceUrl));
    };
    widget.controllerRef?.onScanNow = () {
      _webView?.runJavaScript(
        'if (window.__samayScanCueAttendance) { window.__samayScanCueAttendance(true); }',
      );
    };
    widget.controllerRef?.onInspectDom = () {
      _webView?.runJavaScript(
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
      await _webView?.runJavaScript(buildCueExtractorScript());
    } catch (_) {}
  }

  Future<void> _handleBridgeMessage(String raw) async {
    if (!mounted || _disposed || _attendanceEmitted) return;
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
          final fillKey = url.isNotEmpty ? url : widget.initialUrl;
          if ((status == 'auth_required' || status == 'cloudflare_check') &&
              widget.savedCredentials != null &&
              _lastCredentialsFillUrl != fillKey) {
            _lastCredentialsFillUrl = fillKey;
            final u = jsonEncode(widget.savedCredentials!.username);
            final p = jsonEncode(widget.savedCredentials!.password);
            await _webView?.runJavaScript(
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
              _attendanceEmitted = true;
              try {
                await _webView?.runJavaScript(
                  'if (window.__samayStopScanner) { window.__samayStopScanner(); }',
                );
              } catch (_) {}
              if (mounted && !_disposed) {
                widget.onAttendanceExtracted?.call(snap);
              }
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
    _disposed = true;
    _autoLoginWatchdog?.cancel();
    try {
      _webView?.runJavaScript(
        'if (window.__samayStopScanner) { window.__samayStopScanner(); }',
      );
    } catch (_) {}
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wv = _webView;
    if (wv == null) {
      return widget.silent
          ? const SizedBox.shrink()
          : const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Embedded CUE portal browser is only available on mobile devices.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
    }
    if (widget.silent) {
      return IgnorePointer(
        child: Opacity(
          opacity: 0.01,
          child: SizedBox(
            width: 1,
            height: 1,
            child: WebViewWidget(controller: wv),
          ),
        ),
      );
    }
    return WebViewWidget(controller: wv);
  }
}
