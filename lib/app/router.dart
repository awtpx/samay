import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../ui/core/state/app_controller.dart';
import '../ui/features/admin/admin_screen.dart';
import '../ui/features/attendance/attendance_screen.dart';
import '../ui/features/auth/login_screen.dart';
import '../ui/features/auth/register_screen.dart';
import '../ui/features/chat/direct_chat_screen.dart';
import '../ui/features/chat/dm_inbox_screen.dart';
import '../ui/features/chat/room_chat_screen.dart';
import '../ui/features/customizer/theme_customizer_screen.dart';
import '../ui/features/profile/avatar_customizer_screen.dart';
import '../ui/features/tabs/tabs_shell.dart';
import '../ui/features/timetable/timetable_screen.dart';
import '../ui/features/updates/app_update_screen.dart';

GoRouter createSamayRouter(AppController app) {
  return GoRouter(
    initialLocation: '/',
    refreshListenable: app,
    redirect: (context, state) {
      if (!app.authReady) return null;
      final loc = state.matchedLocation;
      final hasMandatoryUpdate =
          app.pendingApkUpdate != null || app.shouldShowUpdateScreen;

      if (hasMandatoryUpdate && !kIsWeb) {
        return loc == '/app-update' ? null : '/app-update';
      }

      if (!app.isSignedIn) {
        if (loc == '/login' || loc == '/register') return null;
        return '/login';
      }

      if (loc == '/login' || loc == '/register' || loc == '/app-update') {
        return '/';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const TabsShell(),
      ),
      GoRoute(
        path: '/login',
        builder: (_, _) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (_, _) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/admin',
        builder: (_, _) => const AdminScreen(),
      ),
      GoRoute(
        path: '/attendance',
        builder: (_, _) => const AttendanceScreen(),
      ),
      GoRoute(
        path: '/timetable',
        builder: (_, _) => const TimetableScreen(),
      ),
      GoRoute(
        path: '/room-chat',
        builder: (_, _) => const RoomChatScreen(),
      ),
      GoRoute(
        path: '/messages',
        builder: (_, _) => const DmInboxScreen(),
      ),
      GoRoute(
        path: '/dm/:peerId',
        builder: (_, state) =>
            DirectChatScreen(peerId: state.pathParameters['peerId'] ?? ''),
      ),
      GoRoute(
        path: '/theme-customizer',
        builder: (_, _) => const ThemeCustomizerScreen(),
      ),
      GoRoute(
        path: '/avatar-editor',
        builder: (_, _) => const AvatarCustomizerScreen(),
      ),
      GoRoute(
        path: '/app-update',
        builder: (_, _) => const AppUpdateScreen(),
      ),
    ],
  );
}
