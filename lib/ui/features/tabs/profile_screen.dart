import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../data/services/notification_service.dart';
import '../../../data/services/offline_asset_stub.dart'
    if (dart.library.io) '../../../data/services/offline_asset_io.dart'
    as platform_io;
import '../../../domain/models/academic_models.dart';
import '../../../utils/time_utils.dart';
import '../../core/state/app_controller.dart';
import '../../core/widgets/app_header.dart';
import '../../core/widgets/clock_time_picker_modal.dart';
import '../../core/widgets/motion_primitives.dart';
import '../../core/widgets/samay_avatar_widget.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, this.onOpenAdminPanel});

  final VoidCallback? onOpenAdminPanel;

  Future<void> _pickCustomSound(AppController app) async {
    if (kIsWeb) {
      app.showToast(
        'Custom phone audio files are supported on Android mobile.',
        isSuccess: false,
      );
      return;
    }
    final file = await FilePicker.pickFile(type: FileType.audio);
    if (file == null) return;
    final path = file.path;
    if (path == null || path.isEmpty) return;
    var soundUri = path;
    final copied = await platform_io.copyFileToPersistentDir(
      sourcePath: path,
      folderName: 'samay-sounds',
      targetFileName:
          '${DateTime.now().millisecondsSinceEpoch}-${file.name}',
    );
    if (copied != null) soundUri = copied;
    final next = app.reminderPrefs.copyWith(
      notificationSound: 'custom',
      customSoundUri: soundUri,
      customSoundName: file.name,
    );
    await app.updateReminderPrefs(next);
    await app.notifications.previewSound('custom', customSoundUri: soundUri);
    app.showToast('Custom sound selected: ${file.name}');
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final profile = app.profile;
    final doneCount = app.deadlines.where((d) => d.completed).length;
    final totalMb = app.assets.fold<double>(0, (s, a) => s + a.sizeMb);

    final allCoursesEnabled = app.classSubjects.every(
      (c) => app.courseAlerts[c.code] != false,
    );

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          const AppHeader(title: 'Profile'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 114),
              children: [
                if (app.canPublish) ...[
                  InkWell(
                    onTap: onOpenAdminPanel ?? () => context.push('/admin'),
                    borderRadius: BorderRadius.circular(24),
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color.lerp(tokens.heroBg, tokens.accent, 0.25) ??
                                tokens.heroBg,
                            tokens.heroBg,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: tokens.heroBorder),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: tokens.heroChipBg,
                              borderRadius: BorderRadius.circular(15),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              app.role == UserRole.admin
                                  ? LucideIcons.shieldCheck
                                  : LucideIcons.keyRound,
                              size: 20,
                              color: tokens.heroText,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  app.role == UserRole.admin
                                      ? 'Admin Console'
                                      : 'CR Dashboard',
                                  style: app.fontStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: tokens.heroText,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  app.role == UserRole.admin
                                      ? 'Manage rooms, subjects, users & broadcasts'
                                      : 'Manage room deadlines, files & notices',
                                  style: app.fontStyle(
                                    fontSize: 12,
                                    color: tokens.heroSubtext,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 38,
                            height: 38,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              LucideIcons.arrowRight,
                              size: 16,
                              color: Color(0xFF1A1A18),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                // Student Identity Card
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: tokens.surface,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: tokens.surfaceBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          SamayAvatarWidget(
                            config: profile.avatar,
                            size: 60,
                            borderRadius: 19,
                            borderColor: tokens.accentBorder,
                            borderWidth: 1.5,
                            showEditBadge: true,
                            editBadgeBgColor: tokens.accent,
                            editBadgeIconColor: tokens.accentInk,
                            onlineDotBgColor: tokens.surface,
                            onTap: () => context.push('/avatar-editor'),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        profile.fullName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: app.fontStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          color: tokens.inkPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: tokens.accentSoft,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        app.role.displayLabel,
                                        style: app.fontStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: tokens.accentText,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  [
                                    profile.rollNumber,
                                    if (profile.roomName != null)
                                      profile.roomName!,
                                    if (profile.roomCode != null)
                                      'Room ${profile.roomCode!}',
                                  ].join(' • '),
                                  style: app.fontStyle(
                                    fontSize: 12,
                                    color: tokens.inkSecondary,
                                  ),
                                ),
                                if (profile.roomId != null)
                                  ...() {
                                    final matchedRoom = app.rooms
                                        .where((r) => r.id == profile.roomId)
                                        .firstOrNull;
                                    if (matchedRoom == null ||
                                        matchedRoom.institutionLine.isEmpty) {
                                      return const <Widget>[];
                                    }
                                    return [
                                      const SizedBox(height: 2),
                                      Text(
                                        matchedRoom.institutionLine,
                                        style: app.fontStyle(
                                          fontSize: 11,
                                          color: tokens.inkMuted,
                                        ),
                                      ),
                                    ];
                                  }(),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: _MetricTile(
                              label: 'Tasks Done',
                              value: '$doneCount/${app.deadlines.length}',
                              app: app,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _MetricTile(
                              label: 'Assets',
                              value:
                                  '${app.assets.length} (${totalMb.toStringAsFixed(1)} MB)',
                              app: app,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                // Customize Avatar entry
                _NavTile(
                  icon: LucideIcons.userRoundCog,
                  title: 'Customize Avatar',
                  subtitle: profile.avatar ==
                          AvatarConfig.demoForSeed(profile.id)
                      ? 'Demo avatar active — tap to personalize hair, face, beard & gear'
                      : 'Hair, face shape, beard, outfits, eyewear, headwear & backdrop',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SamayAvatarWidget(
                        config: profile.avatar,
                        size: 28,
                        isCircle: true,
                        borderColor: tokens.accentBorder,
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        LucideIcons.chevronRight,
                        size: 16,
                        color: tokens.inkMuted,
                      ),
                    ],
                  ),
                  onTap: () => context.push('/avatar-editor'),
                  app: app,
                ),
                const SizedBox(height: 10),
                // Theme & Colors customizer entry
                _NavTile(
                  icon: LucideIcons.palette,
                  title: 'Theme & Colors',
                  subtitle: 'Customize accent & background colors',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ColorDot(tokens.canvas, tokens.surfaceBorder),
                      const SizedBox(width: 4),
                      _ColorDot(tokens.accent, tokens.accentBorder),
                      const SizedBox(width: 6),
                      Icon(
                        LucideIcons.chevronRight,
                        size: 16,
                        color: tokens.inkMuted,
                      ),
                    ],
                  ),
                  onTap: () => context.push('/theme-customizer'),
                  app: app,
                ),
                const SizedBox(height: 10),
                _NavTile(
                  icon: LucideIcons.calendarDays,
                  title: 'Class Timetable',
                  subtitle: app.timetableSlots.isEmpty
                      ? 'View Mon–Sat class schedule & lab batches'
                      : 'Mon–Sat schedule • ${app.preferredBatch == 'ALL' ? 'All Batches' : 'Batch ${app.preferredBatch}'}',
                  trailing: Icon(
                    LucideIcons.chevronRight,
                    size: 16,
                    color: tokens.inkMuted,
                  ),
                  onTap: () => context.push('/timetable'),
                  app: app,
                ),
                const SizedBox(height: 14),
                // Reminders Card
                Material(
                  color: tokens.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                    side: BorderSide(color: tokens.surfaceBorder),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Reminders',
                        style: app.fontStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: tokens.inkPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '24h before deadline',
                          style: app.fontStyle(fontSize: 13.5),
                        ),
                        value: app.reminderPrefs.before24h,
                        onChanged: (v) => app.updateReminderPrefs(
                          app.reminderPrefs.copyWith(before24h: v),
                        ),
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '2h before deadline',
                          style: app.fontStyle(fontSize: 13.5),
                        ),
                        value: app.reminderPrefs.before2h,
                        onChanged: (v) => app.updateReminderPrefs(
                          app.reminderPrefs.copyWith(before2h: v),
                        ),
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '10m before scheduled classes',
                          style: app.fontStyle(fontSize: 13.5),
                        ),
                        value: app.classReminderEnabled,
                        onChanged: (v) => app.setClassReminderEnabled(v),
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'New asset alerts',
                          style: app.fontStyle(fontSize: 13.5),
                        ),
                        value: app.reminderPrefs.instantAssetAlerts,
                        onChanged: (v) => app.updateReminderPrefs(
                          app.reminderPrefs.copyWith(instantAssetAlerts: v),
                        ),
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'Quiet Hours (DND)',
                          style: app.fontStyle(fontSize: 13.5),
                        ),
                        value: app.reminderPrefs.quietHoursEnabled,
                        onChanged: (v) => app.updateReminderPrefs(
                          app.reminderPrefs.copyWith(quietHoursEnabled: v),
                        ),
                      ),
                      if (app.reminderPrefs.quietHoursEnabled) ...[
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            (label: '10 PM – 6 AM', s: '22:00', e: '06:00'),
                            (label: '11 PM – 7 AM', s: '23:00', e: '07:00'),
                            (label: '12 AM – 7 AM', s: '00:00', e: '07:00'),
                          ].map((p) {
                            final active =
                                app.reminderPrefs.quietHoursStart == p.s &&
                                app.reminderPrefs.quietHoursEnd == p.e;
                            return ChoiceChip(
                              label: Text(p.label),
                              selected: active,
                              onSelected: (_) => app.updateReminderPrefs(
                                app.reminderPrefs.copyWith(
                                  quietHoursStart: p.s,
                                  quietHoursEnd: p.e,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () async {
                                  final picked =
                                      await ClockTimePickerModal.show(
                                        context,
                                        title: 'Quiet Hours Start',
                                        valueHHMM:
                                            app.reminderPrefs.quietHoursStart,
                                      );
                                  if (picked != null) {
                                    await app.updateReminderPrefs(
                                      app.reminderPrefs.copyWith(
                                        quietHoursStart: picked,
                                      ),
                                    );
                                  }
                                },
                                child: Text(
                                  'Start: ${formatHHMM12h(app.reminderPrefs.quietHoursStart)}',
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () async {
                                  final picked =
                                      await ClockTimePickerModal.show(
                                        context,
                                        title: 'Quiet Hours End',
                                        valueHHMM:
                                            app.reminderPrefs.quietHoursEnd,
                                      );
                                  if (picked != null) {
                                    await app.updateReminderPrefs(
                                      app.reminderPrefs.copyWith(
                                        quietHoursEnd: picked,
                                      ),
                                    );
                                  }
                                },
                                child: Text(
                                  'End: ${formatHHMM12h(app.reminderPrefs.quietHoursEnd)}',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const Divider(height: 22),
                      Text(
                        'Notification Sound',
                        style: app.fontStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: tokens.inkSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          ...notificationSoundOptions.map((opt) {
                            final active =
                                app.reminderPrefs.notificationSound == opt.id;
                            return ChoiceChip(
                              label: Text(opt.label),
                              selected: active,
                              onSelected: (_) async {
                                await app.updateReminderPrefs(
                                  app.reminderPrefs.copyWith(
                                    notificationSound: opt.id,
                                  ),
                                );
                                await app.notifications.previewSound(opt.id);
                              },
                            );
                          }),
                          ActionChip(
                            avatar: const Icon(LucideIcons.music, size: 14),
                            label: Text(
                              app.reminderPrefs.notificationSound == 'custom' &&
                                      app
                                          .reminderPrefs
                                          .customSoundName
                                          .isNotEmpty
                                  ? app.reminderPrefs.customSoundName
                                  : 'Custom Audio...',
                            ),
                            onPressed: () => _pickCustomSound(app),
                          ),
                        ],
                      ),
                      const Divider(height: 22),
                      // Phone Alerts & Reliability
                      Row(
                        children: [
                          Text(
                            'Phone Alerts',
                            style: app.fontStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: tokens.inkPrimary,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  (app
                                              .reliabilityStatus
                                              ?.allCriticalAllowed ??
                                          false)
                                      ? tokens.completedStatus.bg
                                      : tokens.dueSoonStatus.bg,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              (app.reliabilityStatus?.allCriticalAllowed ??
                                      false)
                                  ? 'Ready'
                                  : 'Setup',
                              style: app.fontStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color:
                                    (app
                                                .reliabilityStatus
                                                ?.allCriticalAllowed ??
                                            false)
                                        ? tokens.completedStatus.text
                                        : tokens.dueSoonStatus.text,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton(
                            onPressed: () => app.refreshReliabilityStatus(false),
                            child: const Text('Re-check'),
                          ),
                          OutlinedButton(
                            onPressed: app.sendTestPhoneAlert,
                            child: const Text('Test Alert'),
                          ),
                          OutlinedButton(
                            onPressed: app.openReliabilityPrompt,
                            child: const Text('Permissions'),
                          ),
                          OutlinedButton(
                            onPressed: app.openBatteryWhitelistSettings,
                            child: const Text('Settings'),
                          ),
                        ],
                      ),
                      const Divider(height: 22),
                      // Home-Screen Widgets rows
                      if (!kIsWeb) ...[
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Summary Widget',
                                    style: app.fontStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: tokens.inkPrimary,
                                    ),
                                  ),
                                  Text(
                                    'Live deadlines & attendance summary',
                                    style: app.fontStyle(
                                      fontSize: 12,
                                      color: tokens.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            OutlinedButton.icon(
                              onPressed: app.pinHomeScreenWidget,
                              icon: const Icon(LucideIcons.layoutGrid, size: 14),
                              label: const Text('Add Widget'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Timetable Widget',
                                    style: app.fontStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: tokens.inkPrimary,
                                    ),
                                  ),
                                  Text(
                                    'Live period, breaks & upcoming classes',
                                    style: app.fontStyle(
                                      fontSize: 12,
                                      color: tokens.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            OutlinedButton.icon(
                              onPressed: app.pinTimetableHomeScreenWidget,
                              icon: const Icon(
                                LucideIcons.calendarClock,
                                size: 14,
                              ),
                              label: const Text('Add Widget'),
                            ),
                          ],
                        ),
                        const Divider(height: 22),
                      ],
                      // App Updates row
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'App Updates',
                                  style: app.fontStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: tokens.inkPrimary,
                                  ),
                                ),
                                Text(
                                  'APK v${app.installedAppVersion}',
                                  style: app.fontStyle(
                                    fontSize: 12,
                                    color: tokens.inkMuted,
                                    mono: true,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: tokens.accent,
                              foregroundColor: tokens.accentInk,
                              minimumSize: const Size(0, 48),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 14,
                              ),
                            ),
                            onPressed: () {
                              if (app.pendingApkUpdate != null) {
                                app.startApkUpdateInstall(
                                  app.pendingApkUpdate!,
                                );
                              } else {
                                app.checkForAppUpdatesManual();
                              }
                            },
                            child: Text(
                              app.pendingApkUpdate != null
                                  ? 'Install ${app.pendingApkUpdate!.versionLabel}'
                                  : 'Check Update',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  ),
                ),
                const SizedBox(height: 14),
                // Course Alerts Card
                Material(
                  color: tokens.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                    side: BorderSide(color: tokens.surfaceBorder),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Course Alerts',
                            style: app.fontStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: tokens.inkPrimary,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () =>
                                app.setAllCourseAlerts(!allCoursesEnabled),
                            child: Text(
                              allCoursesEnabled ? 'Mute All' : 'Enable All',
                            ),
                          ),
                        ],
                      ),
                      ...app.classSubjects.map(
                        (c) => SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            '${c.code} • ${c.subject}',
                            style: app.fontStyle(fontSize: 13.5),
                          ),
                          subtitle: Text(
                            c.instructor,
                            style: app.fontStyle(
                              fontSize: 11.5,
                              color: tokens.inkMuted,
                            ),
                          ),
                          value: app.courseAlerts[c.code] ?? true,
                          onChanged: (_) => app.toggleCourseAlert(c.code),
                        ),
                      ),
                    ],
                  ),
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: tokens.urgentStatus.text,
                    backgroundColor: tokens.urgentStatus.bg,
                    side: BorderSide(color: tokens.urgentStatus.border),
                    minimumSize: const Size.fromHeight(58),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 26,
                      vertical: 19,
                    ),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: app.signOut,
                  icon: const Icon(LucideIcons.logOut, size: 17),
                  label: Text(
                    'Sign Out',
                    style: app.fontStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: tokens.urgentStatus.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.app,
  });

  final String label;
  final String value;
  final AppController app;

  @override
  Widget build(BuildContext context) {
    final tokens = app.tokens;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tokens.surfaceElevated,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: app.fontStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: tokens.inkMuted,
              letterSpacing: 0.9,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: app.fontStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: tokens.inkPrimary,
              tabularNums: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
    required this.app,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget trailing;
  final VoidCallback onTap;
  final AppController app;

  @override
  Widget build(BuildContext context) {
    final tokens = app.tokens;
    return MotionPressable(
      pressedScale: 0.98,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: tokens.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: tokens.surfaceBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: tokens.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 18, color: tokens.inkPrimary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: app.fontStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: tokens.inkPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: app.fontStyle(fontSize: 12, color: tokens.inkMuted),
                  ),
                ],
              ),
            ),
            trailing,
          ],
        ),
        ),
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot(this.fill, this.border);
  final Color fill;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill,
        border: Border.all(color: border),
      ),
    );
  }
}
