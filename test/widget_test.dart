import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:samay/data/services/academic_service.dart';
import 'package:samay/data/services/apk_updater_service.dart';
import 'package:samay/data/services/attendance_cache_service.dart';
import 'package:samay/data/services/cache_service.dart';
import 'package:samay/data/services/connectivity_service.dart';
import 'package:samay/data/services/device_reliability_service.dart';
import 'package:samay/data/services/home_widget_service.dart';
import 'package:samay/data/services/notification_service.dart';
import 'package:samay/data/services/offline_asset_service.dart';
import 'package:samay/data/services/supabase_client_service.dart';
import 'package:samay/domain/models/academic_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:samay/domain/models/attendance_models.dart';
import 'package:samay/domain/models/timetable_models.dart';
import 'package:samay/ui/core/state/app_controller.dart';
import 'package:samay/ui/core/theme/app_fonts.dart';
import 'package:samay/ui/core/theme/app_tokens.dart';
import 'package:samay/ui/features/auth/samay_auth_theme.dart';
import 'package:samay/ui/core/widgets/create_action_sheet.dart';
import 'package:samay/ui/core/widgets/progress_pie_chart.dart';
import 'package:samay/ui/core/widgets/samay_avatar_widget.dart';
import 'package:samay/ui/core/widgets/samay_logo.dart';
import 'package:samay/ui/features/admin/admin_screen.dart';
import 'package:samay/ui/features/attendance/attendance_screen.dart';
import 'package:samay/ui/features/auth/login_screen.dart';
import 'package:samay/ui/features/auth/register_screen.dart';
import 'package:samay/ui/features/chat/direct_chat_screen.dart';
import 'package:samay/ui/features/chat/dm_inbox_screen.dart';
import 'package:samay/ui/features/customizer/theme_customizer_screen.dart';
import 'package:samay/ui/features/profile/avatar_customizer_screen.dart';
import 'package:samay/ui/features/tabs/deadlines_screen.dart';
import 'package:samay/ui/features/tabs/profile_screen.dart';
import 'package:samay/ui/features/tabs/tabs_shell.dart';
import 'package:samay/ui/features/timetable/timetable_screen.dart';
import 'package:samay/ui/features/timetable/widgets/home_timetable_widget.dart';
import 'package:samay/utils/app_version.dart';
import 'package:samay/utils/attendance_logic.dart';
import 'package:samay/utils/cue_extractor_script.dart';
import 'package:samay/utils/ics_export.dart';
import 'package:samay/utils/time_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  group('Attendance eligibility math', () {
    test('85% overall and 75% subject threshold calculations', () {
      final overallOk = getOverallEligibilityAdvice(85, 100);
      expect(overallOk.eligible, isTrue);
      expect(overallOk.classesCanSkip, 0);

      final overallBuffer = getOverallEligibilityAdvice(90, 100);
      expect(overallBuffer.eligible, isTrue);
      expect(overallBuffer.classesCanSkip, 5);

      final overallShort = getOverallEligibilityAdvice(80, 100);
      expect(overallShort.eligible, isFalse);
      expect(overallShort.classesToAttend, greaterThan(0));
      expect(
        (80 + overallShort.classesToAttend) * 100 >=
            85 * (100 + overallShort.classesToAttend),
        isTrue,
      );

      final subjShort = getThresholdMetrics(14, 20, 75);
      expect(subjShort.eligible, isFalse);
      expect(subjShort.classesToAttend, 4); // (14+4)/(20+4) = 18/24 = 75%
    });

    test('groups Theory + Practical split rows and applies simulations', () {
      const subjects = [
        SubjectAttendance(
          id: 's1',
          code: 'CS301T',
          name: 'Cybersecurity (Theory)',
          attended: 15,
          conducted: 20,
          absent: 5,
          dutyLeave: 0,
          percentage: 75,
        ),
        SubjectAttendance(
          id: 's2',
          code: 'CS301P',
          name: 'Cybersecurity (Practical)',
          attended: 9,
          conducted: 10,
          absent: 1,
          dutyLeave: 0,
          percentage: 90,
        ),
      ];

      final grouped = groupSubjectsIntoAggregates(subjects, const {
        's1': SubjectSimDelta(attend: 2, miss: 0),
      });
      expect(grouped.length, 1);
      expect(grouped.first.displayName, 'Cybersecurity');
      expect(grouped.first.attended, 26);
      expect(grouped.first.conducted, 32);
      expect(grouped.first.hasSimulation, isTrue);
    });

    test('parses manual attendance rows and JSON', () {
      final snap = parseManualAttendanceInput(
        'CS301, Cybersecurity, 18/20\nCS302, Networks, 14/20',
        'user-1',
      );
      expect(snap, isNotNull);
      expect(snap!.subjects.length, 2);
      expect(snap.overallAttended, 32);
      expect(snap.overallConducted, 40);
    });
  });

  group('Time, ICS & Version utilities', () {
    test('builds valid VCALENDAR ICS with VALARM', () {
      final now = DateTime.now().millisecondsSinceEpoch;
      final dl = DeadlineItem(
        id: 'dl-1',
        title: 'TCP Lab',
        subject: 'Networks',
        courseCode: 'CS302',
        type: DeadlineType.lab,
        dueAt: now + 3 * 3600000,
        completed: false,
        postedBy: UploaderRole.faculty,
        description: 'Upload pcapng',
        submissionMode: 'LMS',
      );
      final ics = buildDeadlinesIcs([dl]);
      expect(ics, contains('BEGIN:VCALENDAR'));
      expect(ics, contains('SUMMARY:CS302: TCP Lab'));
      expect(ics, contains('TRIGGER:-PT2H'));
      expect(ics, contains('END:VCALENDAR'));
    });

    test('version comparison detects newer releases and ignores POPUP:', () {
      expect(isRemoteUpdateNewer('1.0.1', installedVersion: '1.0.0'), isTrue);
      expect(isRemoteUpdateNewer('1.0.0', installedVersion: '1.0.0'), isFalse);
      expect(
        isRemoteUpdateNewer('POPUP:urgent:ALL:', installedVersion: '1.0.0'),
        isFalse,
      );
      expect(isPopupVersionLabel('POPUP:info:ALL:'), isTrue);
    });

    test('parseGithubReleaseJson & mergeAppUpdatesNewestFirst prefer valid newest APK releases', () {
      final parsed = parseGithubReleaseJson({
        'tag_name': 'v1.0.14',
        'name': 'Samay v1.0.14',
        'body': 'Built-in GitHub updater',
        'published_at': '2026-12-05T00:00:00Z',
        'draft': false,
        'prerelease': false,
        'assets': [
          {
            'name': 'notes.txt',
            'browser_download_url': 'https://github.com/awtpx/samay/releases/download/v1.0.14/notes.txt',
          },
          {
            'name': 'Samay.apk',
            'browser_download_url': 'https://github.com/awtpx/samay/releases/download/v1.0.14/Samay.apk',
          },
        ],
      });
      expect(parsed, isNotNull);
      expect(parsed!.versionLabel, 'v1.0.14');
      expect(
        parsed.downloadUrl,
        'https://github.com/awtpx/samay/releases/download/v1.0.14/Samay.apk',
      );
      expect(ApkUpdaterService.isTrustedApkUrl(parsed.downloadUrl), isTrue);

      final rejectedEvil = parseGithubReleaseJson({
        'tag_name': 'v1.0.99',
        'assets': [
          {
            'name': 'Samay.apk',
            'browser_download_url': 'https://evil.example.com/Samay.apk',
          },
        ],
      });
      expect(rejectedEvil, isNull);

      final merged = mergeAppUpdatesNewestFirst([
        const AppPatchUpdate(
          id: 'db-1',
          versionLabel: 'v1.0.11',
          title: 'Old',
          message: '',
          downloadUrl: 'https://github.com/awtpx/samay/releases/download/v1.0.11/Samay.apk',
          createdAt: '',
        ),
        parsed,
      ]);
      expect(merged.first.versionLabel, 'v1.0.14');
    });

    test('countdown and urgency buckets', () {
      final now = 1000000000;
      expect(
        getDeadlineUrgency(now + 2 * 3600000, false, now),
        DeadlineUrgency.urgent,
      );
      expect(
        getDeadlineUrgency(now + 48 * 3600000, false, now),
        DeadlineUrgency.dueSoon,
      );
      expect(
        getDeadlineUrgency(now + 96 * 3600000, false, now),
        DeadlineUrgency.normal,
      );
      expect(
        getDeadlineUrgency(now + 2 * 3600000, true, now),
        DeadlineUrgency.completed,
      );
    });
  });

  group('Theme tokens & WCAG contrast', () {
    test('normalizes hex and builds accessible custom theme tokens', () {
      expect(normalizeHexColor('0af'), '#00AAFF');
      expect(normalizeHexColor('#123456'), '#123456');

      final tokens = buildThemeTokens(
        AppThemeMode.light,
        const CustomThemePalette(primary: '#0070F3', background: '#FFFFFF'),
      );
      expect(tokens.isDark, isFalse);
      expect(
        contrastRatioColors(tokens.accentText, tokens.surface),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('extractErrorInfo sanitizes Failed to fetch ClientException and keeps real auth messages', () {
      const rawFetchError =
          'ClientException: Failed to fetch, uri=https://ynqykzhfetywtfekjgri.supabase.co/auth/v1/token?grant_type=password';
      expect(isNetworkError(rawFetchError), isTrue);

      const wrappedAuth = AuthException(rawFetchError);
      expect(isNetworkError(wrappedAuth), isTrue);

      final info = extractErrorInfo(wrappedAuth);
      expect(info.code, 'NETWORK_ERROR');
      expect(info.message, isNot(contains('ClientException')));
      expect(info.message, isNot(contains('https://')));
      expect(info.message, isNot(contains('supabase.co')));

      final credsErr = extractErrorInfo(
        const AuthException('Invalid login credentials'),
      );
      expect(credsErr.message, 'Invalid login credentials');
    });

    test(
      'CUE extractor script gates submit on Cloudflare Turnstile completion',
      () {
        final script = buildCueExtractorScript();
        expect(script, contains('getVerificationState'));
        expect(script, contains('cf-turnstile-response'));
        expect(script, contains('turnstile_pending'));
        expect(script, contains('token_ready'));
        expect(script, contains('trySubmitAfterVerification'));
        expect(script, contains('__samayGetVerificationState'));
        expect(script, isNot(contains('?.')));
      },
    );

    test('CUE extractor script opens Course Overview on attendance route', () {
      expect(
        cueAttendanceUrl,
        'https://cue.christuniversity.in/main/attendence',
      );
      final script = buildCueExtractorScript();
      expect(
        script,
        contains(
          'TARGET_ATTENDANCE_URL = \'https://cue.christuniversity.in/main/attendence\'',
        ),
      );
      expect(script, contains('aria-controls="overview-panel"'));
      expect(script, contains('findCourseOverviewTab'));
      expect(script, contains('maybeOpenCourseOverview'));
      expect(script, contains('opening_course_overview'));
      expect(script, contains('__samayOpenCourseOverview'));
      expect(script, contains('emitPortalStatus'));
      expect(script, contains('__samayScannerStopped'));
    });
  });

  group('Core UI widgets', () {
    testWidgets('SamayLogo and ProgressPieChart render with AppController', (
      WidgetTester tester,
    ) async {
      final reliability = DeviceReliabilityService();
      final controller = AppController(
        academicService: AcademicService(),
        cacheService: CacheService(reliability: reliability),
        attendanceCacheService: AttendanceCacheService(
          reliability: reliability,
        ),
        reliabilityService: reliability,
        apkUpdaterService: ApkUpdaterService(),
        notificationService: NotificationService(reliability: reliability),
        offlineAssetService: OfflineAssetService(),
        connectivityService: ConnectivityService(autoStart: false),
      );

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: controller,
          child: const MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  SamayLogo(size: 32),
                  ProgressPieChart(
                    completedCount: 2,
                    urgentCount: 1,
                    totalCount: 4,
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.byType(SamayLogo), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('2/4 done'), findsOneWidget);
      expect(find.text('Done (2)'), findsOneWidget);
      expect(find.text('Urgent (1)'), findsOneWidget);
      expect(find.text('Left (1)'), findsOneWidget);
      expect(controller.themeMode, AppThemeMode.dark);
      expect(controller.fontStyle().fontFamily, dmSansFontFamily);
      expect(controller.fontStyle(mono: true).fontFamily, monoFontFamily);
      expect(controller.tokens.canvas, const Color(0xFF000000));
      expect(controller.tokens.accent, const Color(0xFFFFFFFF));
      expect(controller.tokens.inkPrimary, const Color(0xFFF5F5F7));
      expect(lightThemeTokens.canvas, const Color(0xFFFFFFFF));
      expect(lightThemeTokens.accent, const Color(0xFF0070F3));
      expect(lightThemeTokens.inkPrimary, const Color(0xFF141414));

      controller.dispose();
    });

    testWidgets(
      'TabsShell slides left and right with fade-in when switching tabs',
      (WidgetTester tester) async {
        final reliability = DeviceReliabilityService();
        final controller = AppController(
          academicService: AcademicService(),
          cacheService: CacheService(reliability: reliability),
          attendanceCacheService: AttendanceCacheService(
            reliability: reliability,
          ),
          reliabilityService: reliability,
          apkUpdaterService: ApkUpdaterService(),
          notificationService: NotificationService(reliability: reliability),
          offlineAssetService: OfflineAssetService(),
          connectivityService: ConnectivityService(autoStart: false),
        );

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: controller,
            child: const MaterialApp(home: TabsShell()),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 280));

        expect(find.byType(PageView), findsOneWidget);
        expect(find.byType(FadeTransition), findsWidgets);

        await tester.tap(find.byKey(const ValueKey('nav_tab_assets')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        // Mid-transition Assets opacity is strictly between 0 and 1 while sliding in.
        final midOpacity = tester
            .widgetList<Opacity>(find.byType(Opacity))
            .map((o) => o.opacity)
            .toList();
        expect(midOpacity.any((v) => v > 0.0 && v < 1.0), isTrue);

        await tester.pump(const Duration(milliseconds: 220));
        expect(find.text('Folders'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('nav_tab_deadlines')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 320));
        expect(find.text('ALL CAUGHT UP'), findsOneWidget);

        // Verify phone viewport (390x844) has no overflow and add '+' tab is removed.
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        expect(find.byKey(const ValueKey('nav_quick_create')), findsNothing);
        expect(find.byKey(const ValueKey('nav_tab_panel')), findsNothing);
        await tester.tap(find.byKey(const ValueKey('nav_tab_profile')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 380));
        expect(find.text('CR Dashboard'), findsNothing);
        expect(find.text('Admin Console'), findsNothing);

        // CR user sees CR panel tab in the center slot (between Assets and Members) and no '+' button.
        controller.debugSetRoleForTest(UserRole.crFaculty);
        await tester.pump();
        expect(find.byKey(const ValueKey('nav_quick_create')), findsNothing);
        expect(find.byKey(const ValueKey('nav_tab_panel')), findsOneWidget);
        final assetsX = tester
            .getCenter(find.byKey(const ValueKey('nav_tab_assets')))
            .dx;
        final panelX = tester
            .getCenter(find.byKey(const ValueKey('nav_tab_panel')))
            .dx;
        final membersX = tester
            .getCenter(find.byKey(const ValueKey('nav_tab_members')))
            .dx;
        final profileX = tester
            .getCenter(find.byKey(const ValueKey('nav_tab_profile')))
            .dx;
        expect(
          assetsX < panelX && panelX < membersX && membersX < profileX,
          isTrue,
        );

        await tester.tap(find.byKey(const ValueKey('nav_tab_panel')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
        expect(find.text('CR Dashboard'), findsWidgets);

        // Admin user sees Admin Console on the center panel segment and Profile jumps back to it.
        controller.debugSetRoleForTest(UserRole.admin);
        await tester.pump();
        expect(find.text('Admin Console'), findsWidgets);
        await tester.tap(find.byKey(const ValueKey('nav_tab_profile')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
        expect(find.text('Theme & Colors'), findsOneWidget);

        controller.dispose();
      },
    );

    testWidgets(
      'LoginScreen and RegisterScreen render Stitch dark auth shell',
      (WidgetTester tester) async {
        final reliability = DeviceReliabilityService();
        final controller = AppController(
          academicService: AcademicService(),
          cacheService: CacheService(reliability: reliability),
          attendanceCacheService: AttendanceCacheService(
            reliability: reliability,
          ),
          reliabilityService: reliability,
          apkUpdaterService: ApkUpdaterService(),
          notificationService: NotificationService(reliability: reliability),
          offlineAssetService: OfflineAssetService(),
          connectivityService: ConnectivityService(autoStart: false),
        );

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: controller,
            child: const MaterialApp(home: LoginScreen()),
          ),
        );
        await tester.pump();
        expect(find.byType(SamayAuthBeamHeader), findsOneWidget);
        expect(find.text('Welcome back'), findsOneWidget);
        expect(find.text('you@university.edu'), findsOneWidget);

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: controller,
            child: const MaterialApp(home: RegisterScreen()),
          ),
        );
        await tester.pump();
        expect(find.byType(SamayAuthBeamHeader), findsOneWidget);
        expect(find.text('Create your account'), findsOneWidget);
        expect(find.text('Room Code'), findsOneWidget);

        controller.dispose();
      },
    );

    testWidgets(
      'ThemeCustomizerScreen changes accent & background colors without getting stuck',
      (WidgetTester tester) async {
        final reliability = DeviceReliabilityService();
        final controller = AppController(
          academicService: AcademicService(),
          cacheService: CacheService(reliability: reliability),
          attendanceCacheService: AttendanceCacheService(
            reliability: reliability,
          ),
          reliabilityService: reliability,
          apkUpdaterService: ApkUpdaterService(),
          notificationService: NotificationService(reliability: reliability),
          offlineAssetService: OfflineAssetService(),
          connectivityService: ConnectivityService(autoStart: false),
        );

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: controller,
            child: const MaterialApp(home: ThemeCustomizerScreen()),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        // Verify dragging rainbow hue slider shifts away from default #0070F3 immediately
        final hueFinder = find.byWidgetPredicate(
          (w) => w.runtimeType.toString() == '_HueSlider',
        );
        await tester.ensureVisible(hueFinder);
        await tester.pump();
        await tester.tapAt(tester.getCenter(hueFinder));
        await tester.pump();
        final hexAfterHueDrag = tester
            .widget<TextField>(find.byType(TextField))
            .controller
            ?.text;
        expect(hexAfterHueDrag, isNot('#0070F3'));

        // Enter custom primary hex directly
        await tester.ensureVisible(find.byType(TextField));
        await tester.pump();
        await tester.enterText(find.byType(TextField), '#7928CA');
        await tester.pump();

        // Switch to Background target and set custom dark OLED tint
        await tester.ensureVisible(find.text('Background'));
        await tester.pump();
        await tester.tap(find.text('Background'));
        await tester.pump();
        await tester.ensureVisible(find.byType(TextField));
        await tester.pump();
        await tester.enterText(find.byType(TextField), '#090D16');
        await tester.pump();

        // Tap Save & Apply in OLED Dark mode
        await tester.ensureVisible(find.text('Save & Apply'));
        await tester.pump();
        await tester.tap(find.text('Save & Apply'));
        await tester.pump();

        expect(controller.themeMode, AppThemeMode.dark);
        expect(controller.tokens.accent, const Color(0xFF7928CA));
        expect(controller.tokens.canvas, const Color(0xFF090D16));
        expect(controller.tokens.heroBg, isNot(darkThemeTokens.heroBg));

        // Reset restores default #000000 & #FFFFFF accent
        await controller.resetCustomTheme(AppThemeMode.dark);
        expect(controller.tokens.accent, darkThemeTokens.accent);
        expect(controller.tokens.canvas, darkThemeTokens.canvas);

        // Light mode builder also keeps custom light background intact
        final customLight = buildThemeTokens(
          AppThemeMode.light,
          const CustomThemePalette(primary: '#7928CA', background: '#EFF6FF'),
        );
        expect(customLight.accent, const Color(0xFF7928CA));
        expect(customLight.canvas, const Color(0xFFEFF6FF));
        expect(customLight.heroBg, isNot(lightThemeTokens.heroBg));

        controller.dispose();
      },
    );

    testWidgets(
      'CreateActionSheet, ProfileScreen toggles, AttendanceScreen sim, and AdminScreen tabs work cleanly',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final reliability = DeviceReliabilityService();
        final controller = AppController(
          academicService: AcademicService(),
          cacheService: CacheService(reliability: reliability),
          attendanceCacheService: AttendanceCacheService(
            reliability: reliability,
          ),
          reliabilityService: reliability,
          apkUpdaterService: ApkUpdaterService(),
          notificationService: NotificationService(reliability: reliability),
          offlineAssetService: OfflineAssetService(),
          connectivityService: ConnectivityService(autoStart: false),
        );
        controller.debugSetRoleForTest(UserRole.admin);

        // Seed cached attendance snapshot for AttendanceScreen simulation check.
        await controller.attendanceCache.writeAttendanceSnapshot(
          controller.profile.id,
          AttendanceSnapshot(
            userId: controller.profile.id,
            portalUrl: 'https://cue.christuniversity.in/main/attendence',
            semesterLabel: 'SEMESTER III',
            fetchedAt: DateTime(2026, 12, 4, 10, 0).millisecondsSinceEpoch,
            overallAttended: 34,
            overallConducted: 40,
            overallPercentage: 85.0,
            subjects: const [
              SubjectAttendance(
                id: 'cs301',
                code: 'CS301',
                name: 'Cybersecurity',
                attended: 17,
                conducted: 20,
                absent: 3,
                dutyLeave: 0,
                percentage: 85.0,
              ),
            ],
          ),
        );

        // 1. CreateActionSheet opens, switches tabs, validates empty input, and closes.
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: controller,
            child: const MaterialApp(
              home: Scaffold(
                body: Stack(children: [SizedBox.expand(), CreateActionSheet()]),
              ),
            ),
          ),
        );
        controller.openCreateSheet('deadline');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Publish Deadline'), findsOneWidget);

        await tester.ensureVisible(find.text('Publish Deadline'));
        await tester.tap(find.text('Publish Deadline'));
        await tester.pump();
        expect(find.text('Enter a deadline title.'), findsOneWidget);

        await tester.ensureVisible(find.text('Asset'));
        await tester.tap(find.text('Asset'));
        await tester.pump();
        await tester.ensureVisible(find.text('Upload Asset'));
        expect(find.text('Upload Asset'), findsOneWidget);

        await tester.ensureVisible(find.text('Notice'));
        await tester.tap(find.text('Notice'));
        await tester.pump();
        await tester.ensureVisible(find.text('Post Announcement'));
        expect(find.text('Post Announcement'), findsOneWidget);

        controller.closeCreateSheet();
        await tester.pump();

        // 2. ProfileScreen Reminder toggle + Admin panel callback.
        var openedAdmin = false;
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: controller,
            child: MaterialApp(
              home: Scaffold(
                body: ProfileScreen(onOpenAdminPanel: () => openedAdmin = true),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.ensureVisible(find.text('Admin Console'));
        await tester.tap(find.text('Admin Console'));
        await tester.pump();
        expect(openedAdmin, isTrue);

        final before24hInitial = controller.reminderPrefs.before24h;
        await tester.drag(find.byType(ListView).first, const Offset(0, -320));
        await tester.pump();
        await tester.ensureVisible(find.text('24h before deadline'));
        await tester.pump();
        await tester.tap(find.text('24h before deadline'));
        await tester.pump();
        expect(controller.reminderPrefs.before24h, isNot(before24hInitial));

        // 3. AttendanceScreen renders cached snapshot & simulates attend/miss + reset.
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: controller,
            child: const MaterialApp(home: AttendanceScreen()),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Cybersecurity'), findsWidgets);

        await tester.ensureVisible(find.text('Attend').first);
        await tester.tap(find.text('Attend').first);
        await tester.pump();
        expect(find.text('Reset Preview'), findsOneWidget);
        await tester.ensureVisible(find.text('Reset Preview'));
        await tester.tap(find.text('Reset Preview'));
        await tester.pump();
        expect(find.text('Reset Preview'), findsNothing);

        // Tapping resync multiple times opens only a single CUE Portal Sync sheet.
        await tester.ensureVisible(find.text('Sync Portal'));
        await tester.tap(find.text('Sync Portal'));
        await tester.tap(find.text('Sync Portal'), warnIfMissed: false);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('CUE Portal Sync'), findsOneWidget);
        await tester.tap(find.byIcon(LucideIcons.x));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('CUE Portal Sync'), findsNothing);

        // 4. AdminScreen cycles through all admin management tabs cleanly without overflow.
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: controller,
            child: const MaterialApp(home: AdminScreen()),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Admin Console'), findsOneWidget);
        final horizTabs = find.byWidgetPredicate(
          (w) => w is ListView && w.scrollDirection == Axis.horizontal,
        );
        final horizScrollable = find.descendant(
          of: horizTabs,
          matching: find.byType(Scrollable),
        );
        for (final tabLabel in [
          'Subjects (0)',
          'Timetable (0)',
          'Deadlines (0)',
          'Files & Assets (0)',
          'People (0)',
          'Popups & Updates',
        ]) {
          final tabFinder = find.text(tabLabel);
          await tester.scrollUntilVisible(
            tabFinder,
            120,
            scrollable: horizScrollable,
          );
          await tester.ensureVisible(tabFinder);
          await tester.tap(tabFinder);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 260));
        }

        controller.dispose();
      },
    );

    testWidgets(
      'Tapping a deadline opens its instructions sheet with links and completion toggle',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final reliability = DeviceReliabilityService();
        final controller = AppController(
          academicService: AcademicService(),
          cacheService: CacheService(reliability: reliability),
          attendanceCacheService: AttendanceCacheService(
            reliability: reliability,
          ),
          reliabilityService: reliability,
          apkUpdaterService: ApkUpdaterService(),
          notificationService: NotificationService(reliability: reliability),
          offlineAssetService: OfflineAssetService(),
          connectivityService: ConnectivityService(autoStart: false),
        );
        controller.debugSetDeadlinesForTest([
          DeadlineItem(
            id: 'dl-101',
            title: 'OS Lab Viva & Record',
            subject: 'Operating Systems',
            courseCode: 'CS304',
            type: DeadlineType.lab,
            dueAt: DateTime.now().millisecondsSinceEpoch + 3600000 * 12,
            completed: false,
            postedBy: UploaderRole.faculty,
            description: 'Bring signed lab record and upload PDF at https://lms.christuniversity.in/submit',
            submissionMode: 'Moodle + Hardcopy',
          ),
        ]);

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: controller,
            child: const MaterialApp(home: Scaffold(body: DeadlinesScreen())),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('OS Lab Viva & Record'), findsWidgets);
        await tester.tap(find.text('OS Lab Viva & Record').last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('INSTRUCTIONS'), findsOneWidget);
        expect(
          find.text(
            'Bring signed lab record and upload PDF at https://lms.christuniversity.in/submit',
          ),
          findsWidgets,
        );
        expect(find.text('lms.christuniversity.in'), findsOneWidget);
        expect(find.text('Mark Completed'), findsOneWidget);

        await tester.tap(find.byIcon(LucideIcons.x));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('INSTRUCTIONS'), findsNothing);

        controller.dispose();
      },
    );

    test('buildHomeWidgetPayloadJson filters past/completed deadlines and computes attendance eligibility', () {
      const nowMs = 1000000000;
      final jsonStr = buildHomeWidgetPayloadJson(
        signedIn: true,
        nowMs: nowMs,
        deadlines: const [
          DeadlineItem(
            id: 'past',
            title: 'Old Task',
            subject: 'Math',
            courseCode: 'MA101',
            type: DeadlineType.assignment,
            dueAt: nowMs - 1000,
            completed: false,
            postedBy: UploaderRole.faculty,
            description: '',
            submissionMode: 'LMS',
          ),
          DeadlineItem(
            id: 'done',
            title: 'Done Task',
            subject: 'OS',
            courseCode: 'CS304',
            type: DeadlineType.lab,
            dueAt: nowMs + 7200000,
            completed: true,
            postedBy: UploaderRole.cr,
            description: '',
            submissionMode: 'Lab',
          ),
          DeadlineItem(
            id: 'later',
            title: 'Later Project',
            subject: 'Networks',
            courseCode: 'CS305',
            type: DeadlineType.exam,
            dueAt: nowMs + 86400000,
            completed: false,
            postedBy: UploaderRole.faculty,
            description: 'Submit report',
            submissionMode: 'Portal',
          ),
          DeadlineItem(
            id: 'next',
            title: 'Urgent Quiz',
            subject: 'AI',
            courseCode: 'CS310',
            type: DeadlineType.quiz,
            dueAt: nowMs + 3600000,
            completed: false,
            postedBy: UploaderRole.faculty,
            description: '',
            submissionMode: 'Quiz',
          ),
        ],
        attendanceSnapshot: const AttendanceSnapshot(
          userId: 'u1',
          portalUrl: 'https://cue.christuniversity.in/main/attendence',
          fetchedAt: nowMs,
          overallAttended: 34,
          overallConducted: 40,
          overallPercentage: 85.0,
          subjects: [
            SubjectAttendance(
              id: 's1',
              code: 'CS304',
              name: 'OS',
              attended: 10,
              conducted: 20,
              absent: 10,
              dutyLeave: 0,
              percentage: 50.0,
            ),
            SubjectAttendance(
              id: 's2',
              code: 'CS310',
              name: 'AI',
              attended: 18,
              conducted: 20,
              absent: 2,
              dutyLeave: 0,
              percentage: 90.0,
            ),
          ],
        ),
      );

      final parsed = jsonDecode(jsonStr) as Map<String, dynamic>;
      expect(parsed['signedIn'], isTrue);
      expect(parsed['attendanceSynced'], isTrue);
      expect(parsed['overallPct'], 85.0);
      expect(parsed['below75Count'], 1);
      final items = (parsed['deadlines'] as List).cast<Map<String, dynamic>>();
      expect(items.length, 2);
      expect(items.first['id'], 'next');
      expect(items[1]['id'], 'later');
    });
  });

  group('v1.0.18 Avatar Profiles', () {
    test(
      'generates deterministic demo avatars for new users and roundtrips JSON',
      () {
        final a1 = AvatarConfig.demoForSeed('user-alpha-123');
        final a2 = AvatarConfig.demoForSeed('user-alpha-123');
        final b1 = AvatarConfig.demoForSeed('user-beta-999');

        expect(a1, equals(a2));
        expect(a1 == b1, isFalse);

        final json = a1.toJson();
        final decoded = AvatarConfig.fromJson(json);
        expect(decoded, equals(a1));

        // Profile & RoomMember with missing/empty avatar_config receive auto demo avatar
        final profile = UserProfileRecord.fromJson({
          'id': 'user-alpha-123',
          'full_name': 'Priya Nair',
          'avatar_config': <String, dynamic>{},
        });
        expect(profile.avatar, equals(a1));

        final member = RoomMember.fromJson({
          'id': 'user-beta-999',
          'full_name': 'Rohan Verma',
        });
        expect(member.avatar, equals(b1));
      },
    );

    testWidgets(
      'SamayAvatarWidget paints all genders, hair, shirt styles, and accessories',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final hair in AvatarHairStyle.values)
                    SamayAvatarWidget(
                      config: AvatarConfig.defaults.copyWith(
                        gender: hair.suggestedGenders.first,
                        hairStyle: hair,
                        shirtStyle:
                            AvatarShirtStyle.values[hair.index %
                                AvatarShirtStyle.values.length],
                        accessory: AvatarAccessory
                            .values[hair.index % AvatarAccessory.values.length],
                      ),
                      size: 46,
                      showOnlineDot: hair.index.isEven,
                      isOnline: hair.index % 4 == 0,
                      showEditBadge: hair.index == 0,
                    ),
                ],
              ),
            ),
          ),
        );

        expect(
          find.byType(SamayAvatarWidget),
          findsNWidgets(AvatarHairStyle.values.length),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AvatarCustomizerScreen switches gender, skin, hair, and t-shirt options cleanly',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final reliability = DeviceReliabilityService();
        final ctrl = AppController(
          academicService: AcademicService(),
          cacheService: CacheService(reliability: reliability),
          attendanceCacheService: AttendanceCacheService(
            reliability: reliability,
          ),
          reliabilityService: reliability,
          apkUpdaterService: ApkUpdaterService(),
          notificationService: NotificationService(reliability: reliability),
          offlineAssetService: OfflineAssetService(),
          connectivityService: ConnectivityService(autoStart: false),
        );
        await tester.pumpWidget(
          ChangeNotifierProvider<AppController>.value(
            value: ctrl,
            child: const MaterialApp(home: AvatarCustomizerScreen()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Customize Avatar'), findsOneWidget);
        expect(find.text('Choose Gender Presentation'), findsOneWidget);

        await tester.tap(find.text('Female'));
        await tester.pump(const Duration(milliseconds: 250));

        await tester.tap(find.text('Skin'));
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Skin Tone'), findsOneWidget);

        await tester.tap(find.text('T-Shirt'));
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('T-Shirt Color'), findsOneWidget);

        await tester.tap(find.text('Hair'));
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Hair Style'), findsOneWidget);

        await tester.tap(find.text('Random'));
        await tester.pump(const Duration(milliseconds: 250));

        expect(tester.takeException(), isNull);

        final custom = ctrl.profile.avatar.copyWith(
          gender: AvatarGender.male,
          shirtColor: '#E11D48',
        );
        final err = await ctrl.updateAvatarConfig(custom);
        expect(err, isNull);
        expect(ctrl.profile.avatar.gender, AvatarGender.male);
        expect(ctrl.profile.avatar.shirtColor, '#E11D48');

        ctrl.dispose();
      },
    );

    test('AvatarConfig v2 upgrades legacy v1 accessory JSON and stays under 1.5 KB', () {
      final legacyGlasses = AvatarConfig.fromJson({
        'gender': 'male',
        'skinColor': '#C88A60',
        'hairStyle': 'shortCrop',
        'hairColor': '#1A1D24',
        'shirtStyle': 'hoodie',
        'shirtColor': '#0070F3',
        'accessory': 'glasses',
      });
      expect(legacyGlasses.eyewear, AvatarEyewear.rectGlasses);
      expect(legacyGlasses.headwear, AvatarHeadwear.none);
      expect(legacyGlasses.earwear, AvatarEarwear.none);

      final legacyHeadphones = AvatarConfig.fromJson({
        'gender': 'female',
        'accessory': 'headphones',
      });
      expect(legacyHeadphones.earwear, AvatarEarwear.headphones);

      const fullV2 = AvatarConfig(
        gender: AvatarGender.male,
        faceShape: AvatarFaceShape.square,
        skinColor: '#A66D46',
        hairStyle: AvatarHairStyle.curtainBangs,
        hairColor: '#1A1D24',
        hairHighlightColor: '#38BDF8',
        shirtStyle: AvatarShirtStyle.varsityJacket,
        shirtColor: '#E11D48',
        shirtAccentColor: '#F8FAFC',
        eyeStyle: AvatarEyeStyle.sparkle,
        eyeColor: '#047857',
        eyebrowStyle: AvatarEyebrowStyle.thick,
        noseStyle: AvatarNoseStyle.straight,
        mouthStyle: AvatarMouthStyle.laugh,
        cheekDetail: AvatarCheekDetail.freckles,
        facialHair: AvatarFacialHair.boxedBeard,
        facialHairColor: '#3B261D',
        eyewear: AvatarEyewear.aviators,
        eyewearColor: '#B45309',
        headwear: AvatarHeadwear.cap,
        headwearColor: '#0F172A',
        earwear: AvatarEarwear.headphones,
        bgStyle: AvatarBgStyle.campusGrid,
        bgColor: '#1E293B',
        bgSecondaryColor: '#334155',
      );

      final encoded = jsonEncode(fullV2.toJson());
      expect(utf8.encode(encoded).length, lessThan(1500));
      expect(AvatarConfig.fromJson(fullV2.toJson()), equals(fullV2));
    });

    testWidgets(
      'SamayAvatarWidget renders stacked gear, all presets, and LOD sizes cleanly',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final preset in AvatarConfig.presets)
                      SamayAvatarWidget(config: preset.config, size: 28),
                    for (final preset in AvatarConfig.presets)
                      SamayAvatarWidget(
                        config: preset.config,
                        size: 138,
                        interactive: true,
                      ),
                    for (final face in AvatarFaceShape.values)
                      SamayAvatarWidget(
                        config: AvatarConfig.defaults.copyWith(
                          faceShape: face,
                          hairStyle: AvatarHairStyle.hijab,
                          eyewear: AvatarEyewear.catEyeGlasses,
                          earwear: AvatarEarwear.headphones,
                          bgStyle: AvatarBgStyle.polkaDots,
                        ),
                        size: 46,
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AvatarCustomizerScreen Studio v2 Undo/Redo, Beard, Gear, and Backdrop work cleanly',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final reliability = DeviceReliabilityService();
        final ctrl = AppController(
          academicService: AcademicService(),
          cacheService: CacheService(reliability: reliability),
          attendanceCacheService: AttendanceCacheService(
            reliability: reliability,
          ),
          reliabilityService: reliability,
          apkUpdaterService: ApkUpdaterService(),
          notificationService: NotificationService(reliability: reliability),
          offlineAssetService: OfflineAssetService(),
          connectivityService: ConnectivityService(autoStart: false),
        );
        await tester.pumpWidget(
          ChangeNotifierProvider<AppController>.value(
            value: ctrl,
            child: const MaterialApp(home: AvatarCustomizerScreen()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));

        // Switch through new v2 tabs
        await tester.tap(find.text('Beard'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Facial Hair'), findsOneWidget);

        await tester.tap(find.text('Gear'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Eyewear (Stackable!)'), findsOneWidget);

        await tester.tap(find.text('Backdrop'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Backdrop Style'), findsOneWidget);

        // Randomize -> Undo -> Redo
        await tester.tap(find.text('Random'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Save Avatar'), findsOneWidget);

        await tester.tap(find.byTooltip('Undo'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Done'), findsOneWidget);

        await tester.tap(find.byTooltip('Redo'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Save Avatar'), findsOneWidget);

        expect(tester.takeException(), isNull);
        ctrl.dispose();
      },
    );
  });

  group('v1.0.18 Personal 1-on-1 DM Chat', () {
    test('DmConversation unread and read-receipt logic behaves accurately', () {
      const conv = DmConversation(
        id: 'conv-1',
        userLow: 'u-a',
        userHigh: 'u-b',
        lastMessageText: 'Did you submit OS lab?',
        lastMessageSenderId: 'u-b',
        lastMessageAt: '2026-12-05T10:15:00.000Z',
        userLowLastReadAt: '2026-12-05T10:10:00.000Z',
        userHighLastReadAt: '2026-12-05T10:15:00.000Z',
        createdAt: '2026-12-05T10:00:00.000Z',
      );

      expect(conv.peerIdFor('u-a'), 'u-b');
      expect(conv.peerIdFor('u-b'), 'u-a');
      expect(conv.hasUnreadFor('u-a'), isTrue);
      expect(conv.hasUnreadFor('u-b'), isFalse);

      const sentByA = DmMessage(
        id: 'm-1',
        conversationId: 'conv-1',
        senderId: 'u-a',
        body: 'Working on it now',
        createdAt: '2026-12-05T10:12:00.000Z',
      );
      expect(sentByA.isReadByPeer(conv, 'u-a'), isTrue);

      const newerByA = DmMessage(
        id: 'm-2',
        conversationId: 'conv-1',
        senderId: 'u-a',
        body: 'Almost done',
        createdAt: '2026-12-05T10:20:00.000Z',
      );
      expect(newerByA.isReadByPeer(conv, 'u-a'), isFalse);
    });

    testWidgets(
      'DirectChatScreen guards self-DM cleanly and DmInboxScreen builds safely',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final reliability = DeviceReliabilityService();
        final ctrl = AppController(
          academicService: AcademicService(),
          cacheService: CacheService(reliability: reliability),
          attendanceCacheService: AttendanceCacheService(
            reliability: reliability,
          ),
          reliabilityService: reliability,
          apkUpdaterService: ApkUpdaterService(),
          notificationService: NotificationService(reliability: reliability),
          offlineAssetService: OfflineAssetService(),
          connectivityService: ConnectivityService(autoStart: false),
        );
        await tester.pumpWidget(
          ChangeNotifierProvider<AppController>.value(
            value: ctrl,
            child: const MaterialApp(
              home: DirectChatScreen(peerId: 'default-profile'),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          find.text('Choose another member to start a direct chat.'),
          findsOneWidget,
        );

        await tester.pumpWidget(
          ChangeNotifierProvider<AppController>.value(
            value: ctrl,
            child: const MaterialApp(home: DmInboxScreen()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Direct Messages'), findsOneWidget);
        expect(tester.takeException(), isNull);
        ctrl.dispose();
      },
    );

    test('NotificationService routes DM, room chat, app update, and deadline pushes cleanly', () {
      expect(
        NotificationService.routeFromNotificationData({
          'kind': 'dm-message',
          'senderId': 'peer-42',
        }),
        '/dm/peer-42',
      );
      expect(
        NotificationService.routeFromNotificationData({'kind': 'room-message'}),
        '/room-chat',
      );
      expect(
        NotificationService.routeFromNotificationData({'kind': 'app-update'}),
        '/app-update',
      );
      expect(
        NotificationService.routeFromNotificationData({
          'kind': 'deadline-event',
        }),
        '/',
      );
    });
  });

  group('University Class Timetable (Section & Split Batches)', () {
    RoomTimetableMeta buildTestMeta(String roomId) => RoomTimetableMeta(
      roomId: roomId,
      semesterLabel: '2026-27 (EVEN SEM)',
      departmentName: 'Department of Computer Science',
      classTeacher: 'Dr. A. Nair',
      defaultRoomNo: 'Room 204',
      batches: const ['E1', 'E2'],
      periodDefinitions: TimetablePeriodDef.standardDefaults,
    );

    List<TimetableSlot> buildTestSlots(String roomId) => [
      TimetableSlot(
        id: 'slot-mon-1',
        roomId: roomId,
        dayOfWeek: 1,
        startPeriod: 1,
        periodSpan: 2,
        batch: 'ALL',
        slotKind: TimetableSlotKind.lab,
        courseCode: 'EG 235',
        courseName: 'ENGINEERING GRAPHICS LAB',
        facultyName: 'Dr Ramesha K & Dr Sajna Parimita Panigrahi',
        notes: 'Batch E1 & E2',
      ),
      TimetableSlot(
        id: 'slot-mon-3',
        roomId: roomId,
        dayOfWeek: 1,
        startPeriod: 3,
        courseCode: 'PH 232P',
        courseName: 'PHYSICS',
        facultyName: 'Dr. A. Nair',
      ),
      TimetableSlot(
        id: 'slot-mon-5',
        roomId: roomId,
        dayOfWeek: 1,
        startPeriod: 5,
        periodSpan: 2,
        slotKind: TimetableSlotKind.activity,
        courseCode: 'TRN',
        courseName: 'Placement Training',
      ),
      TimetableSlot(
        id: 'slot-tue-1-e1',
        roomId: roomId,
        dayOfWeek: 2,
        startPeriod: 1,
        periodSpan: 2,
        batch: 'E1',
        slotKind: TimetableSlotKind.lab,
        courseCode: 'PH 232P',
        courseName: 'PHYSICS LAB',
        facultyName: 'Dr. Midhunlal P V & Dr. Aparna S',
      ),
      TimetableSlot(
        id: 'slot-tue-1-e2',
        roomId: roomId,
        dayOfWeek: 2,
        startPeriod: 1,
        periodSpan: 2,
        batch: 'E2',
        slotKind: TimetableSlotKind.lab,
        courseCode: 'EE 233P',
        courseName: 'BASICS ELECTRICAL ENGINEERING LAB',
        facultyName: 'Mr Haneesh K M + Dr Venkatswamy',
      ),
      TimetableSlot(
        id: 'slot-tue-5',
        roomId: roomId,
        dayOfWeek: 2,
        startPeriod: 5,
        courseCode: 'MA 231',
        courseName: 'MATHEMATICS - II',
        facultyName: 'Dr. Manjunatha S',
      ),
      TimetableSlot(
        id: 'slot-wed-1',
        roomId: roomId,
        dayOfWeek: 3,
        startPeriod: 1,
        courseCode: 'CE 234P',
        courseName: 'BASICS OF CIVIL',
        facultyName: 'Dr Beulah M',
      ),
      TimetableSlot(
        id: 'slot-fri-3-e1',
        roomId: roomId,
        dayOfWeek: 5,
        startPeriod: 3,
        periodSpan: 2,
        batch: 'E1',
        slotKind: TimetableSlotKind.lab,
        courseCode: 'EE 233P',
        courseName: 'BASICS ELECTRICAL LAB',
        facultyName: 'Dr. A. Nair & Dr. Aparna S',
      ),
      TimetableSlot(
        id: 'slot-fri-3-e2',
        roomId: roomId,
        dayOfWeek: 5,
        startPeriod: 3,
        periodSpan: 2,
        batch: 'E2',
        slotKind: TimetableSlotKind.lab,
        courseCode: 'PH 232P',
        courseName: 'PHYSICS LAB',
        facultyName: 'Dr Varaprasad + Dr Anusree',
      ),
    ];

    test('handles Mon-Sat schedule, 2-hour labs, Lunch Break, and E1/E2 split batches', () {
      const roomId = 'room-sec-e';
      final meta = buildTestMeta(roomId);
      final slots = buildTestSlots(roomId);

      // Tuesday Period 1-2 split labs: E1 -> Physics Lab, E2 -> Basic Electrical Lab
      final tueE1 = TimetableScheduleHelper.slotsForDay(
        slots,
        dayOfWeek: 2,
        selectedBatch: 'E1',
      );
      final tueE2 = TimetableScheduleHelper.slotsForDay(
        slots,
        dayOfWeek: 2,
        selectedBatch: 'E2',
      );
      expect(tueE1.first.courseCode, 'PH 232P');
      expect(tueE1.first.periodSpan, 2);
      expect(tueE2.first.courseCode, 'EE 233P');
      expect(tueE2.first.courseName, 'BASICS ELECTRICAL ENGINEERING LAB');

      // Friday Period 3-4 split labs: E1 -> EE 233P, E2 -> PH 232P
      final friE1 = TimetableScheduleHelper.slotsForDay(
        slots,
        dayOfWeek: 5,
        selectedBatch: 'E1',
      );
      final friE2 = TimetableScheduleHelper.slotsForDay(
        slots,
        dayOfWeek: 5,
        selectedBatch: 'E2',
      );
      expect(
        friE1.where((s) => s.startPeriod == 3).single.courseCode,
        'EE 233P',
      );
      expect(
        friE2.where((s) => s.startPeriod == 3).single.courseCode,
        'PH 232P',
      );

      // Live status during Monday 09:30 AM (inside 2-hour EG 235 Lab P1-P2)
      final monMorning = DateTime(2026, 12, 7, 9, 30); // Monday
      final live = TimetableScheduleHelper.resolveLiveStatus(
        now: monMorning,
        meta: meta,
        slots: slots,
        selectedBatch: 'E1',
      );
      expect(live.currentSlot?.courseCode, 'EG 235');
      expect(live.nextSlot?.courseCode, 'PH 232P');
      expect(live.minutesRemaining, 80); // ends 10:50 AM

      // Live status during Lunch Break (13:10)
      final lunchTime = DateTime(2026, 12, 7, 13, 10);
      final lunchLive = TimetableScheduleHelper.resolveLiveStatus(
        now: lunchTime,
        meta: meta,
        slots: slots,
      );
      expect(lunchLive.isLunchBreak, isTrue);
      expect(lunchLive.nextSlot?.displayTitle, 'Placement Training');

      // Attendance code match handles space formatting differences
      const snap = AttendanceSnapshot(
        userId: 'u1',
        portalUrl: 'https://cue.christuniversity.in/main/attendence',
        fetchedAt: 1,
        overallAttended: 34,
        overallConducted: 40,
        overallPercentage: 85.0,
        subjects: [
          SubjectAttendance(
            id: 's-ph',
            code: 'PH232P',
            name: 'Physics',
            attended: 17,
            conducted: 20,
            absent: 3,
            dutyLeave: 0,
            percentage: 85.0,
          ),
        ],
      );
      final matched = TimetableScheduleHelper.findAttendanceMatch(
        'PH 232P',
        snap,
      );
      expect(matched?.percentage, 85.0);
    });

    testWidgets(
      'TimetableScreen and HomeTimetableWidget render Day, Week Grid, and Faculty tabs cleanly',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final reliability = DeviceReliabilityService();
        final ctrl = AppController(
          academicService: AcademicService(),
          cacheService: CacheService(reliability: reliability),
          attendanceCacheService: AttendanceCacheService(
            reliability: reliability,
          ),
          reliabilityService: reliability,
          apkUpdaterService: ApkUpdaterService(),
          notificationService: NotificationService(reliability: reliability),
          offlineAssetService: OfflineAssetService(),
          connectivityService: ConnectivityService(autoStart: false),
        );
        const roomId = 'room-sec-e';
        ctrl.debugSetTimetableForTest(
          buildTestMeta(roomId),
          buildTestSlots(roomId),
          preferredBatch: 'E1',
        );

        await tester.pumpWidget(
          ChangeNotifierProvider<AppController>.value(
            value: ctrl,
            child: const MaterialApp(
              home: Scaffold(body: Column(children: [HomeTimetableWidget()])),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.textContaining('Batch E1'), findsOneWidget);

        await tester.pumpWidget(
          ChangeNotifierProvider<AppController>.value(
            value: ctrl,
            child: const MaterialApp(home: TimetableScreen()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Class Timetable'), findsOneWidget);

        await tester.tap(find.text('Week Grid'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('DAY'), findsOneWidget);

        await tester.tap(find.text('Faculty & Courses'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('CE 234P'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('MATHEMATICS - II'),
          120,
          scrollable: find.byType(Scrollable).last,
        );
        expect(find.text('MATHEMATICS - II'), findsOneWidget);

        expect(tester.takeException(), isNull);
        ctrl.dispose();
      },
    );

    test('Production multi-room hierarchy, section batches, dynamic periods & 5-day schedules work accurately', () {
      final roomE = ClassRoom.fromJson({
        'id': 'r-sec-e',
        'room_name': 'CSE E',
        'semester_badge': '2026-27 EVEN SEM',
        'secret_code': 'CSE-E',
        'university': 'Sample University',
        'department': 'Computer Science',
        'section': 'e',
        'class_teacher': 'Prof. Meera Rao',
      });
      expect(roomE.defaultBatchesFromSection, ['E1', 'E2']);
      expect(roomE.classTeacher, 'Prof. Meera Rao');
      expect(
        roomE.institutionLine,
        'Sample University • Computer Science • Section E',
      );
      final inheritedMeta = RoomTimetableMeta.forRoom(roomE);
      expect(inheritedMeta.classTeacher, 'Prof. Meera Rao');
      expect(inheritedMeta.batches, ['E1', 'E2']);

      final metaA =
          RoomTimetableMeta(
                roomId: 'r-other-college',
                batches: const ['A1', 'A2'],
                workingDays: const [1, 2, 3, 4, 5], // Mon-Fri only
              )
              .withUpdatedPeriodTiming(1, startTime: '08:00', endTime: '08:50')
              .withAddedPeriod(startTime: '15:40', endTime: '16:30');

      expect(metaA.teachingPeriods.length, 7);
      expect(metaA.periodByNumber(1)?.startTime, '08:00');
      expect(metaA.periodByNumber(7)?.endTime, '16:30');

      // On Friday after classes, next class skips Saturday when workingDays is Mon-Fri!
      final friEvening = DateTime(2026, 12, 11, 18, 0); // Friday 6 PM
      final monSlot = TimetableSlot(
        id: 'mon-p1',
        roomId: 'r-other-college',
        dayOfWeek: 1,
        startPeriod: 1,
        courseCode: 'CS101',
        courseName: 'Algorithms',
      );
      final satSlot = TimetableSlot(
        id: 'sat-p1',
        roomId: 'r-other-college',
        dayOfWeek: 6,
        startPeriod: 1,
        courseCode: 'SAT999',
        courseName: 'Weekend Extra',
      );
      final live = TimetableScheduleHelper.resolveLiveStatus(
        now: friEvening,
        meta: metaA,
        slots: [monSlot, satSlot],
      );
      expect(live.nextSlot?.courseCode, 'CS101');
      expect(live.nextSlotDayOfWeek, 1);

      // Per-room isolation in AppController
      final reliability = DeviceReliabilityService();
      final ctrl = AppController(
        academicService: AcademicService(),
        cacheService: CacheService(reliability: reliability),
        attendanceCacheService: AttendanceCacheService(
          reliability: reliability,
        ),
        reliabilityService: reliability,
        apkUpdaterService: ApkUpdaterService(),
        notificationService: NotificationService(reliability: reliability),
        offlineAssetService: OfflineAssetService(),
        connectivityService: ConnectivityService(autoStart: false),
      );
      ctrl.debugSetTimetableForTest(
        buildTestMeta('r-1'),
        buildTestSlots('r-1'),
      );
      ctrl.debugSetTimetableForTest(metaA, [monSlot]);

      expect(ctrl.timetableSlotsForRoom('r-1').length, greaterThan(5));
      expect(ctrl.timetableSlotsForRoom('r-other-college').length, 1);
      expect(ctrl.timetableMetaForRoom('r-1')?.batches, ['E1', 'E2']);
      expect(
        ctrl.timetableMetaForRoom('r-other-college')?.teachingPeriods.length,
        7,
      );
      ctrl.dispose();
    });

    testWidgets(
      'Admin Rooms tab exposes University, Department, and Section fields cleanly',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final reliability = DeviceReliabilityService();
        final ctrl = AppController(
          academicService: AcademicService(),
          cacheService: CacheService(reliability: reliability),
          attendanceCacheService: AttendanceCacheService(
            reliability: reliability,
          ),
          reliabilityService: reliability,
          apkUpdaterService: ApkUpdaterService(),
          notificationService: NotificationService(reliability: reliability),
          offlineAssetService: OfflineAssetService(),
          connectivityService: ConnectivityService(autoStart: false),
        );
        ctrl.debugSetRoleForTest(UserRole.admin);

        await tester.pumpWidget(
          ChangeNotifierProvider<AppController>.value(
            value: ctrl,
            child: const MaterialApp(home: AdminScreen()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.text('University / College'), findsOneWidget);
        expect(find.text('Department'), findsOneWidget);
        expect(find.text('Section'), findsOneWidget);
        expect(find.text('Class Teacher'), findsOneWidget);
        expect(tester.takeException(), isNull);
        ctrl.dispose();
      },
    );

    test('Period timing validator catches AM/PM mixups, overlaps, and resolveLiveStatus advances cleanly past Period 3', () {
      final amPmError = RoomTimetableMeta.validatePeriodTiming(
        '11:00',
        '23:55',
        label: 'Period 3',
      );
      expect(amPmError, contains('Check AM/PM'));

      final reversedError = RoomTimetableMeta.validatePeriodTiming(
        '12:00',
        '11:00',
        label: 'Period 4',
      );
      expect(reversedError, contains('must be after start time'));

      final brokenMeta = const RoomTimetableMeta(roomId: 'r-overlap')
          .withUpdatedPeriodTiming(3, startTime: '11:00', endTime: '23:55');
      expect(
        RoomTimetableMeta.validateEntries(brokenMeta.periodDefinitions),
        isNotNull,
      );

      // Even if a stored period mistakenly had endTime 23:55, Period 4 (starting 12:00) takes precedence after 12:00
      final slots = [
        const TimetableSlot(
          id: 'p3',
          roomId: 'r-overlap',
          dayOfWeek: 3,
          startPeriod: 3,
          courseCode: 'MA231',
          courseName: 'Mathematics II',
        ),
        const TimetableSlot(
          id: 'p4',
          roomId: 'r-overlap',
          dayOfWeek: 3,
          startPeriod: 4,
          courseCode: 'PH232P',
          courseName: 'Physics',
        ),
        const TimetableSlot(
          id: 'p5',
          roomId: 'r-overlap',
          dayOfWeek: 3,
          startPeriod: 5,
          courseCode: 'ADS234P',
          courseName: 'Python Programming',
        ),
      ];
      final at1215 = TimetableScheduleHelper.resolveLiveStatus(
        now: DateTime(2026, 12, 9, 12, 15),
        meta: brokenMeta,
        slots: slots,
      );
      expect(at1215.currentSlot?.courseCode, 'PH232P');
      expect(at1215.nextSlot?.courseCode, 'ADS234P');
    });

    test('buildHomeWidgetPayloadJson serializes batch-filtered timetable periods, slots, and attendance for SamayTimetableWidgetProvider', () {
      // Wednesday 2026-12-09 09:20 local
      final nowDt = DateTime(2026, 12, 9, 9, 20);
      final meta = const RoomTimetableMeta(
        roomId: 'room-tt-widget',
        semesterLabel: 'SEM 3',
        departmentName: 'CSE',
        defaultRoomNo: 'Room 204',
        batches: ['E1', 'E2'],
        workingDays: [1, 2, 3, 4, 5],
      );

      final jsonStr = buildHomeWidgetPayloadJson(
        signedIn: true,
        nowMs: nowDt.millisecondsSinceEpoch,
        deadlines: const [],
        preferredBatch: 'e1',
        timetableMeta: meta,
        timetableSlots: const [
          TimetableSlot(
            id: 'wed-p1',
            roomId: 'room-tt-widget',
            dayOfWeek: 3,
            startPeriod: 1,
            courseCode: 'CS301',
            courseName: 'Operating Systems',
            facultyName: 'Dr. Rao',
          ),
          TimetableSlot(
            id: 'wed-p2-e1',
            roomId: 'room-tt-widget',
            dayOfWeek: 3,
            startPeriod: 2,
            periodSpan: 2,
            batch: 'E1',
            slotKind: TimetableSlotKind.lab,
            courseCode: 'CS301L',
            courseName: 'OS Lab',
            roomOverride: 'Lab 3',
          ),
          TimetableSlot(
            id: 'wed-p2-e2',
            roomId: 'room-tt-widget',
            dayOfWeek: 3,
            startPeriod: 2,
            periodSpan: 2,
            batch: 'E2',
            slotKind: TimetableSlotKind.lab,
            courseCode: 'CS302L',
            courseName: 'Networks Lab',
            roomOverride: 'Lab 4',
          ),
          TimetableSlot(
            id: 'wed-cancelled',
            roomId: 'room-tt-widget',
            dayOfWeek: 3,
            startPeriod: 5,
            courseCode: 'CS305',
            courseName: 'Cancelled Class',
            isCancelled: true,
          ),
          TimetableSlot(
            id: 'wed-free',
            roomId: 'room-tt-widget',
            dayOfWeek: 3,
            startPeriod: 6,
            slotKind: TimetableSlotKind.free,
            courseCode: '',
            courseName: 'Free',
          ),
        ],
        attendanceSnapshot: AttendanceSnapshot(
          userId: 'u1',
          portalUrl: 'https://cue.christuniversity.in/main/attendence',
          fetchedAt: nowDt.millisecondsSinceEpoch,
          overallAttended: 36,
          overallConducted: 40,
          overallPercentage: 90.0,
          subjects: const [
            SubjectAttendance(
              id: 'a1',
              code: 'CS301',
              name: 'Operating Systems',
              attended: 18,
              conducted: 20,
              absent: 2,
              dutyLeave: 0,
              percentage: 90.0,
            ),
          ],
        ),
      );

      final parsed = jsonDecode(jsonStr) as Map<String, dynamic>;
      final tt = parsed['timetable'] as Map<String, dynamic>;
      expect(tt['hasSchedule'], isTrue);
      expect(tt['preferredBatch'], 'E1');
      expect(tt['workingDays'], [1, 2, 3, 4, 5]);

      final periods = (tt['periods'] as List).cast<Map<String, dynamic>>();
      expect(periods.any((p) => p['isBreak'] == true), isTrue);

      final slots = (tt['slots'] as List).cast<Map<String, dynamic>>();
      expect(slots.length, 2);
      expect(slots[0]['id'], 'wed-p1');
      expect(slots[0]['room'], 'Room 204');
      expect(slots[0]['startLabel'], '9:00 AM');
      expect(slots[0]['attendancePct'], 90.0);
      expect(slots[0]['attendanceEligible'], isTrue);

      expect(slots[1]['id'], 'wed-p2-e1');
      expect(slots[1]['room'], 'Lab 3');
      expect(slots[1]['periodSpan'], 2);
      expect(slots[1]['endPeriod'], 3);

      // Signed-out snapshot clears timetable slots cleanly
      final signedOutStr = buildHomeWidgetPayloadJson(
        signedIn: false,
        nowMs: nowDt.millisecondsSinceEpoch,
        deadlines: const [],
        timetableMeta: meta,
        timetableSlots: const [
          TimetableSlot(
            id: 'wed-p1',
            roomId: 'room-tt-widget',
            dayOfWeek: 3,
            startPeriod: 1,
            courseCode: 'CS301',
            courseName: 'Operating Systems',
          ),
        ],
      );
      final signedOutTt =
          (jsonDecode(signedOutStr) as Map<String, dynamic>)['timetable']
              as Map<String, dynamic>;
      expect(signedOutTt['hasSchedule'], isFalse);
      expect(signedOutTt['slots'], isEmpty);
    });

    test(
      'validateRegistrationDetails enforces Step 2 inputs before avatar step',
      () {
        expect(
          validateRegistrationDetails(
            fullName: '',
            rollNumber: '24CSE01',
            email: 'student@univ.edu',
            password: 'password1',
          ),
          isNotNull,
        );
        expect(
          validateRegistrationDetails(
            fullName: 'Ada Lovelace',
            rollNumber: '',
            email: 'student@univ.edu',
            password: 'password1',
          ),
          isNotNull,
        );
        expect(
          validateRegistrationDetails(
            fullName: 'Ada Lovelace',
            rollNumber: '24CSE01',
            email: 'not-an-email',
            password: 'password1',
          ),
          isNotNull,
        );
        expect(
          validateRegistrationDetails(
            fullName: 'Ada Lovelace',
            rollNumber: '24CSE01',
            email: 'student@univ.edu',
            password: '123',
          ),
          isNotNull,
        );
        expect(
          validateRegistrationDetails(
            fullName: 'Ada Lovelace',
            rollNumber: '24CSE01',
            email: 'student@univ.edu',
            password: 'password1',
          ),
          isNull,
        );
      },
    );

    test('CacheService pending avatar matches email/userId and clears only on success', () async {
      SharedPreferences.setMockInitialValues({});
      final cache = CacheService(reliability: DeviceReliabilityService());
      final customAvatar = AvatarConfig.demoForSeed('onboarding-user-seed');

      await cache.writePendingAvatar(
        config: customAvatar,
        email: 'NewStudent@Univ.EDU',
      );

      // Non-matching user/email must NOT flush or clear.
      var remoteCalls = 0;
      final wrongUser = await cache.flushPendingAvatar(
        userId: 'other-id',
        email: 'other@univ.edu',
        saveRemote: (_) async => remoteCalls += 1,
      );
      expect(wrongUser.synced, isFalse);
      expect(remoteCalls, 0);
      expect(await cache.readPendingAvatar(), isNotNull);

      // Matching email with failing remote save must keep pending key intact.
      final failedSave = await cache.flushPendingAvatar(
        userId: 'new-uid',
        email: 'newstudent@univ.edu',
        saveRemote: (_) async => throw Exception('offline'),
      );
      expect(failedSave.synced, isFalse);
      expect(failedSave.avatar, equals(customAvatar));
      expect(await cache.readPendingAvatar(), isNotNull);

      // Matching email with successful save must flush AND clear pending key.
      AvatarConfig? savedConfig;
      final okSave = await cache.flushPendingAvatar(
        userId: 'new-uid',
        email: 'newstudent@univ.edu',
        saveRemote: (cfg) async => savedConfig = cfg,
      );
      expect(okSave.synced, isTrue);
      expect(savedConfig, equals(customAvatar));
      expect(await cache.readPendingAvatar(), isNull);

      // Matching by userId also works.
      await cache.writePendingAvatar(
        config: customAvatar,
        userId: 'uid-match-123',
      );
      final byId = await cache.flushPendingAvatar(
        userId: 'uid-match-123',
        saveRemote: (_) async {},
      );
      expect(byId.synced, isTrue);
      expect(await cache.readPendingAvatar(), isNull);
    });

    testWidgets(
      'Step 3 embedded avatar customizer keeps Create Account and Skip pinned on 360x640 phones',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final reliability = DeviceReliabilityService();
        final controller = AppController(
          academicService: AcademicService(),
          cacheService: CacheService(reliability: reliability),
          attendanceCacheService: AttendanceCacheService(
            reliability: reliability,
          ),
          reliabilityService: reliability,
          apkUpdaterService: ApkUpdaterService(),
          notificationService: NotificationService(reliability: reliability),
          offlineAssetService: OfflineAssetService(),
          connectivityService: ConnectivityService(autoStart: false),
        );

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: controller,
            child: MaterialApp(
              home: SamayAuthScaffold(
                beamHeight: 104,
                compactBeam: true,
                enableSheetBlur: false,
                sheetTopPadding: 18,
                topBar: const SizedBox(height: 38),
                body: AvatarCustomizerScreen(
                  embedded: true,
                  darkChrome: true,
                  showInlineActions: false,
                  onConfirm: (_) {},
                  onSkip: () {},
                ),
                footer: const SizedBox.shrink(),
                pinnedFooter: Row(
                  children: [
                    OutlinedButton(onPressed: () {}, child: const Text('Skip')),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SamayAuthPrimaryButton(
                        label: 'Create Account',
                        onPressed: () {},
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final createFinder = find.text('Create Account');
        final skipFinder = find.text('Skip');
        expect(createFinder, findsOneWidget);
        expect(skipFinder, findsOneWidget);
        final createRect = tester.getRect(createFinder);
        final skipRect = tester.getRect(skipFinder);
        expect(createRect.bottom, lessThanOrEqualTo(640));
        expect(createRect.top, greaterThanOrEqualTo(0));
        expect(skipRect.bottom, lessThanOrEqualTo(640));

        controller.dispose();
      },
    );
  });
}
