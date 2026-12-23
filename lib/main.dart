import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'app/router.dart';
import 'data/services/academic_service.dart';
import 'data/services/apk_updater_service.dart';
import 'data/services/attendance_cache_service.dart';
import 'data/services/cache_service.dart';
import 'data/services/connectivity_service.dart';
import 'data/services/device_reliability_service.dart';
import 'data/services/notification_service.dart';
import 'data/services/offline_asset_service.dart';
import 'data/services/supabase_client_service.dart';
import 'ui/core/state/app_controller.dart';
import 'ui/core/theme/app_fonts.dart';
import 'ui/core/widgets/admin_broadcast_modal.dart';
import 'ui/core/widgets/boot_splash_window.dart';
import 'ui/core/widgets/create_action_sheet.dart';
import 'ui/core/widgets/document_preview_modal.dart';
import 'ui/core/widgets/patch_update_modal.dart';
import 'ui/core/widgets/reliability_permission_modal.dart';
import 'ui/core/widgets/status_popup_modal.dart';
import 'ui/core/widgets/toast_banner.dart';

@pragma('vm:entry-point')
Future<void> samayFirebaseBackgroundHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (_) {}
  await NotificationService.handleRemoteMessage(message, isBackground: true);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  PlatformDispatcher.instance.onError = (error, stack) {
    // Background SDK auto-refresh timers can emit transient network/TLS errors
    // when offline or behind an untrusted proxy; treat those as non-fatal.
    return isNetworkError(error);
  };
  await SupabaseClientService.initialize();

  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      FirebaseMessaging.onBackgroundMessage(samayFirebaseBackgroundHandler);
    } catch (_) {}
  }

  final reliability = DeviceReliabilityService();
  final controller = AppController(
    academicService: AcademicService(),
    cacheService: CacheService(reliability: reliability),
    attendanceCacheService: AttendanceCacheService(reliability: reliability),
    reliabilityService: reliability,
    apkUpdaterService: ApkUpdaterService(),
    notificationService: NotificationService(reliability: reliability),
    offlineAssetService: OfflineAssetService(),
    connectivityService: ConnectivityService(),
  );
  unawaited(controller.initialize());

  runApp(
    ChangeNotifierProvider.value(
      value: controller,
      child: const SamayApp(),
    ),
  );
}

class SamayApp extends StatefulWidget {
  const SamayApp({super.key});

  @override
  State<SamayApp> createState() => _SamayAppState();
}

class _SamayAppState extends State<SamayApp> with WidgetsBindingObserver {
  late final GoRouter _router;
  late final AppController _app;
  bool _minSplashDone = false;
  bool _checkingWidgetRoute = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _app = context.read<AppController>();
    _app.addListener(_onAppChangeForWidgetRoute);
    _router = createSamayRouter(_app);
    Timer(const Duration(milliseconds: 950), () {
      if (mounted) {
        setState(() => _minSplashDone = true);
        unawaited(_routeFromWidgetIfPending());
      }
    });
  }

  @override
  void dispose() {
    _app.removeListener(_onAppChangeForWidgetRoute);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onAppChangeForWidgetRoute() {
    if (_app.authReady && _app.isSignedIn && !_checkingWidgetRoute) {
      unawaited(_routeFromWidgetIfPending());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(_app.onAppResumedFromBackground());
      unawaited(_routeFromWidgetIfPending());
    }
  }

  Future<void> _routeFromWidgetIfPending() async {
    if (!mounted || kIsWeb || _checkingWidgetRoute) return;
    if (!_app.authReady ||
        !_app.isSignedIn ||
        _app.pendingApkUpdate != null ||
        _app.shouldShowUpdateScreen) {
      return;
    }
    _checkingWidgetRoute = true;
    try {
      final notifRoute = _app.consumePendingNotificationRoute();
      if (notifRoute != null && notifRoute.isNotEmpty) {
        if (!mounted) return;
        if (notifRoute == '/') {
          _router.go('/');
        } else {
          _router.go('/');
          _router.push(notifRoute);
        }
        return;
      }

      final targetRoute = await _app.consumePendingWidgetLaunchRoute();
      if (!mounted || targetRoute == null || targetRoute.isEmpty) return;
      if (targetRoute == '/') {
        _router.go('/');
      } else {
        _router.go('/');
        _router.push(targetRoute);
      }
    } finally {
      _checkingWidgetRoute = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final showSplash = !app.authReady || !_minSplashDone;

    SystemChrome.setSystemUIOverlayStyle(
      (tokens.isDark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark)
          .copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: tokens.canvas,
            systemNavigationBarIconBrightness: tokens.isDark
                ? Brightness.light
                : Brightness.dark,
          ),
    );

    return MaterialApp.router(
      title: 'Samay',
      debugShowCheckedModeBanner: false,
      routerConfig: _router,
      theme: AppFontStyles.buildMaterialTheme(
        tokens.canvas,
        tokens.surface,
        tokens.accent,
        tokens.inkPrimary,
        isDark: tokens.isDark,
      ),
      builder: (context, child) {
        final content = Stack(
          children: [
            if (child != null) child,
            const CreateActionSheet(),
            const DocumentPreviewModal(),
            const PatchUpdateModal(),
            const AdminBroadcastModal(),
            const ReliabilityPermissionModal(),
            const StatusPopupModal(),
            const ToastBanner(),
            if (showSplash)
              BootSplashWindow(
                textStyle: app.fontStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFFA1A1AA),
                ),
              ),
          ],
        );

        if (!kIsWeb) return content;

        final loc = _router.routeInformationProvider.value.uri.path;
        final isAdmin = loc == '/admin';
        final outerBg = tokens.isDark
            ? const Color(0xFF050507)
            : const Color(0xFFF5F5F5);

        return ColoredBox(
          color: outerBg,
          child: Center(
            child: Container(
              width: double.infinity,
              constraints: BoxConstraints(maxWidth: isAdmin ? 1140 : 430),
              decoration: BoxDecoration(
                color: tokens.canvas,
                border: Border.symmetric(
                  vertical: BorderSide(color: tokens.surfaceBorder),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: content,
            ),
          ),
        );
      },
    );
  }
}
