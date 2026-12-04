import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const String defaultSupabaseUrl = 'https://ynqykzhfetywtfekjgri.supabase.co';
const String defaultSupabasePublishableKey =
    'sb_publishable_qjn7Xm1fa-Wo6SamiwUMow_KiT0cJsQ';

const String supabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: defaultSupabaseUrl,
);

const String supabasePublishableKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
  defaultValue: defaultSupabasePublishableKey,
);

bool get isSupabaseConfigured =>
    supabaseUrl.trim().isNotEmpty && supabasePublishableKey.trim().isNotEmpty;

class SupabaseClientService {
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) return;
    await Supabase.initialize(
      url: supabaseUrl.trim(),
      publishableKey: supabasePublishableKey.trim(),
      authOptions: const FlutterAuthClientOptions(
        authFlowType: kIsWeb ? AuthFlowType.implicit : AuthFlowType.pkce,
        autoRefreshToken: true,
      ),
    );
    _initialized = true;
  }

  static SupabaseClient get client => Supabase.instance.client;
}

({String message, String? code}) extractErrorInfo(
  Object error, {
  String fallbackMessage = 'An unexpected error occurred.',
}) {
  if (isNetworkError(error)) {
    return (
      message: kIsWeb
          ? 'Cannot reach the sign-in server. Check your internet connection, VPN, or network firewall/SSL settings and try again.'
          : 'No internet connection. Please check your network and try again.',
      code: 'NETWORK_ERROR',
    );
  }
  if (error is PostgrestException) {
    return (
      message: _sanitizeUserErrorMessage(error.message, fallbackMessage),
      code: error.code,
    );
  }
  if (error is AuthException) {
    return (
      message: _sanitizeUserErrorMessage(error.message, fallbackMessage),
      code: error.statusCode,
    );
  }
  if (error is StorageException) {
    return (
      message: _sanitizeUserErrorMessage(error.message, fallbackMessage),
      code: error.statusCode,
    );
  }
  final text = error.toString();
  return (
    message: _sanitizeUserErrorMessage(text, fallbackMessage),
    code: null,
  );
}

String _sanitizeUserErrorMessage(String raw, String fallbackMessage) {
  final clean = raw
      .replaceFirst(
        RegExp(
          r'^(error|exception|clientexception|authretryablefetchexception|authexception):\s*',
          caseSensitive: false,
        ),
        '',
      )
      .replaceAll(RegExp(r'''https?://[^\s"')]+''', caseSensitive: false), '')
      .replaceAll(
        RegExp(r'''[a-z0-9-]+\.supabase\.co[^\s"')]*''', caseSensitive: false),
        '',
      )
      .replaceAll(RegExp(r'\bsupabase\b', caseSensitive: false), 'server')
      .replaceAll(RegExp(r',?\s*uri=\s*', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (clean.isEmpty || clean.length > 140) {
    return fallbackMessage;
  }
  return clean;
}

/// Retries an auth/network operation once after a brief delay on transient
/// fetch or network-switch failures.
Future<T> retryOnNetworkGlitch<T>(Future<T> Function() action) async {
  try {
    return await action();
  } catch (err) {
    if (!isNetworkError(err)) rethrow;
    await Future<void>.delayed(const Duration(milliseconds: 350));
    return action();
  }
}

bool isSchemaMissingError(Object error) {
  final info = extractErrorInfo(error);
  final msg = info.message.toLowerCase();
  final code = info.code ?? '';
  return code == '42P01' ||
      code == '42883' ||
      code == 'PGRST202' ||
      code == 'PGRST205' ||
      msg.contains('does not exist') ||
      msg.contains('could not find the function') ||
      msg.contains('could not find the table') ||
      msg.contains('schema cache');
}

bool isNetworkError(Object error) {
  final msg = error.toString().toLowerCase();
  return msg.contains('socketexception') ||
      msg.contains('clientexception') ||
      msg.contains('authretryablefetchexception') ||
      msg.contains('failed host lookup') ||
      msg.contains('network is unreachable') ||
      msg.contains('network request failed') ||
      msg.contains('networkerror') ||
      msg.contains('connection refused') ||
      msg.contains('connection reset') ||
      msg.contains('connection timed out') ||
      msg.contains('timed out') ||
      msg.contains('failed to fetch') ||
      msg.contains('fetch failed') ||
      msg.contains('load failed') ||
      msg.contains('xmlhttprequest error') ||
      msg.contains('err_cert') ||
      msg.contains('sslhandshake') ||
      msg.contains('handshakeexception');
}
