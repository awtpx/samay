import 'dart:async';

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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  PlatformDispatcher.instance.onError = (error, stack) {
    // Background SDK auto-refresh timers can emit transient network/TLS errors
    // when offline or behind an untrusted proxy; treat those as non-fatal.
    return isNetworkError(error);
  };
  await SupabaseClientService.initialize();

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
  bool _minSplashDone = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final app = context.read<AppController>();
    _router = createSamayRouter(app);
    Timer(const Duration(milliseconds: 950), () {
      if (mounted) setState(() => _minSplashDone = true);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(context.read<AppController>().onAppResumedFromBackground());
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final showSplash = !app.authReady || !_minSplashDone;

    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark);

    return MaterialApp.router(
      title: 'Samay',
      debugShowCheckedModeBanner: false,
      routerConfig: _router,
      theme: AppFontStyles.buildMaterialTheme(
        tokens.canvas,
        tokens.surface,
        tokens.accent,
        tokens.inkPrimary,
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
        const outerBg = Color(0xFFF5F5F5);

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
