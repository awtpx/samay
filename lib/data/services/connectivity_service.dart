import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'supabase_client_service.dart';

class ConnectivityService extends ChangeNotifier {
  ConnectivityService({bool autoStart = true}) {
    if (autoStart) {
      _init();
    }
  }

  bool _isOnline = true;
  bool get isOnline => _isOnline;

  StreamSubscription<List<ConnectivityResult>>? _sub;
  Timer? _probeTimer;

  void _init() {
    checkNow();
    _sub = Connectivity().onConnectivityChanged.listen((results) {
      final hasTransport = results.any((r) => r != ConnectivityResult.none);
      if (!hasTransport) {
        _setOnline(false);
      } else {
        checkNow();
      }
    });
    _probeTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => checkNow(),
    );
  }

  Future<bool> checkNow() async {
    try {
      final results = await Connectivity().checkConnectivity();
      final hasTransport = results.any((r) => r != ConnectivityResult.none);
      if (!hasTransport) {
        _setOnline(false);
        return false;
      }

      if (!isSupabaseConfigured) {
        _setOnline(true);
        return true;
      }

      // Web uses GET /auth/v1/health because browser preflights/HEAD to /rest/v1/
      // can vary, whereas GoTrue /auth/v1/health exposes clean CORS headers.
      final uri = kIsWeb
          ? Uri.parse('$supabaseUrl/auth/v1/health')
          : Uri.parse('$supabaseUrl/rest/v1/');
      final headers = {'apikey': supabasePublishableKey};
      final res = await (kIsWeb
              ? http.get(uri, headers: headers)
              : http.head(uri, headers: headers))
          .timeout(const Duration(seconds: 4));
      final ok = res.statusCode < 500;
      _setOnline(ok);
      return ok;
    } catch (_) {
      _setOnline(false);
      return false;
    }
  }

  void _setOnline(bool next) {
    if (_isOnline == next) return;
    _isOnline = next;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _probeTimer?.cancel();
    super.dispose();
  }
}
