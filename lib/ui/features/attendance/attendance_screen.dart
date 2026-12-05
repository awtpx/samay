import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/attendance_models.dart';
import '../../../utils/attendance_logic.dart';
import '../../../utils/cue_extractor_script.dart';
import '../../core/state/app_controller.dart';
import '../../core/widgets/atom_background.dart';
import 'widgets/attendance_hero_card.dart';
import 'widgets/cue_portal_webview.dart';
import 'widgets/cue_sync_modal.dart';
import 'widgets/subject_attendance_card.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  AttendanceSnapshot? _snapshot;
  CueCredentials? _savedCredentials;
  bool _loading = true;
  bool _silentSyncing = false;
  bool _syncModalOpen = false;
  Timer? _silentSyncWatchdog;
  String _query = '';
  String _filter = 'all'; // 'all' | 'below75' | 'eligible'
  final Map<String, SubjectSimDelta> _simMap = {};

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadInitial);
  }

  @override
  void dispose() {
    _silentSyncWatchdog?.cancel();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    final app = context.read<AppController>();
    final uid = app.session?.user.id ?? app.profile.id;
    final snap = await app.attendanceCache.readAttendanceSnapshot(uid);
    final creds = await app.attendanceCache.readCueCredentials(uid);
    if (!mounted) return;
    setState(() {
      _snapshot = snap;
      _savedCredentials = creds;
      _loading = false;
    });
  }

  Future<void> _handleSynced(AttendanceSnapshot snap) async {
    _silentSyncWatchdog?.cancel();
    _silentSyncWatchdog = null;
    final app = context.read<AppController>();
    final uid = app.session?.user.id ?? app.profile.id;
    await app.attendanceCache.writeAttendanceSnapshot(uid, snap);
    unawaited(app.syncHomeWidgetSnapshot());
    if (!mounted) return;
    setState(() {
      _snapshot = snap;
      _silentSyncing = false;
      _simMap.clear();
    });
    app.showToast('Attendance synced (${snap.subjects.length} courses)');
  }

  Future<void> _handleCredentialsCaptured(String u, String p) async {
    final app = context.read<AppController>();
    final uid = app.session?.user.id ?? app.profile.id;
    final creds = CueCredentials(
      username: u,
      password: p,
      savedAt: DateTime.now().millisecondsSinceEpoch,
    );
    await app.attendanceCache.writeCueCredentials(uid, creds);
    if (mounted) {
      setState(() => _savedCredentials = creds);
    }
  }

  Future<void> _openSyncModal() async {
    if (_syncModalOpen || !mounted) return;
    _silentSyncWatchdog?.cancel();
    _silentSyncWatchdog = null;
    setState(() {
      _silentSyncing = false;
      _syncModalOpen = true;
    });
    final app = context.read<AppController>();
    final uid = app.session?.user.id ?? app.profile.id;
    try {
      await CueSyncModal.show(
        context,
        userId: uid,
        savedCredentials: _savedCredentials,
        onCredentialsCaptured: _handleCredentialsCaptured,
        onSynced: _handleSynced,
      );
    } finally {
      if (mounted) {
        setState(() => _syncModalOpen = false);
      }
    }
  }

  void _promoteSilentSyncToModal() {
    _silentSyncWatchdog?.cancel();
    _silentSyncWatchdog = null;
    if (!mounted || !_silentSyncing || _syncModalOpen) return;
    _openSyncModal();
  }

  /// Attempts an automatic background CUE check when saved credentials exist.
  /// If CUE needs interactive login or Cloudflare verification, opens the visible modal once.
  void _startSmartSync() {
    if (_syncModalOpen || _silentSyncing || !mounted) return;
    if (!kIsWeb && _savedCredentials != null) {
      _silentSyncWatchdog?.cancel();
      setState(() => _silentSyncing = true);
      _silentSyncWatchdog = Timer(const Duration(seconds: 18), () {
        _promoteSilentSyncToModal();
      });
    } else {
      _openSyncModal();
    }
  }

  Future<void> _clearCache() async {
    final app = context.read<AppController>();
    final uid = app.session?.user.id ?? app.profile.id;
    await app.attendanceCache.clearAttendanceSnapshot(uid);
    unawaited(app.syncHomeWidgetSnapshot());
    if (!mounted) return;
    setState(() {
      _snapshot = null;
      _simMap.clear();
    });
    app.showToast('Attendance cache cleared');
  }

  void _simAttend(String simKey) {
    setState(() {
      final prev = _simMap[simKey] ?? const SubjectSimDelta();
      _simMap[simKey] = prev.copyWith(attend: prev.attend + 1);
    });
  }

  void _simMiss(String simKey) {
    setState(() {
      final prev = _simMap[simKey] ?? const SubjectSimDelta();
      _simMap[simKey] = prev.copyWith(miss: prev.miss + 1);
    });
  }

  void _resetGroupSim(GroupedSubjectAttendance group) {
    setState(() {
      _simMap.remove(group.groupKey);
      for (final c in group.components) {
        _simMap.remove(c.simKey);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final uid = app.session?.user.id ?? app.profile.id;
    final snap = _snapshot;

    final grouped = snap != null
        ? groupSubjectsIntoAggregates(snap.subjects, _simMap)
        : const <GroupedSubjectAttendance>[];

    final deltaAttend = _simMap.values.fold<int>(0, (s, d) => s + d.attend);
    final deltaMiss = _simMap.values.fold<int>(0, (s, d) => s + d.miss);
    final hasSimulation = deltaAttend > 0 || deltaMiss > 0;

    final overallAttended = (snap?.overallAttended ?? 0) + deltaAttend;
    final overallConducted =
        (snap?.overallConducted ?? 0) + deltaAttend + deltaMiss;
    final overallPct = overallConducted > 0
        ? calculatePercentage(overallAttended, overallConducted)
        : (snap?.overallPercentage ?? 0);

    final eligibility = evaluateExamEligibility(
      grouped,
      overallAttended,
      overallConducted,
    );

    final below75Count = grouped
        .where(
          (g) =>
              g.conducted > 0 &&
              !getThresholdMetrics(
                g.attended,
                g.conducted,
                subjectEligibilityThreshold,
              ).eligible,
        )
        .length;

    final filtered = grouped.where((g) {
      if (_filter == 'below75') {
        if (g.conducted == 0 ||
            getThresholdMetrics(
              g.attended,
              g.conducted,
              subjectEligibilityThreshold,
            ).eligible) {
          return false;
        }
      } else if (_filter == 'eligible') {
        if (g.conducted > 0 &&
            !getThresholdMetrics(
              g.attended,
              g.conducted,
              subjectEligibilityThreshold,
            ).eligible) {
          return false;
        }
      }
      if (_query.trim().isNotEmpty) {
        final q = _query.trim().toLowerCase();
        final hay = '${g.displayName} ${g.codes.join(' ')}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: tokens.canvas,
      body: Stack(
        children: [
          const AtomBackground(),
          if (!kIsWeb && _silentSyncing && _savedCredentials != null && !_syncModalOpen)
            CuePortalWebView(
              userId: uid,
              initialUrl: cueAttendanceUrl,
              savedCredentials: _savedCredentials,
              silent: true,
              onAttendanceExtracted: _handleSynced,
              onStatusChange: (status) {
                if ((status == 'cloudflare_check' ||
                        status == 'authenticated_browsing') &&
                    mounted) {
                  _promoteSilentSyncToModal();
                }
              },
              onAutoLoginFailed: (_) => _promoteSilentSyncToModal(),
              onLoadError: (_) => _promoteSilentSyncToModal(),
            ),
          SafeArea(
            child: Column(
              children: [
                // Top Bar inspired by Image 3 (circle back + tracked centered label + circle action)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
                  child: Column(
                    children: [
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: InkWell(
                              onTap: () => context.canPop()
                                  ? context.pop()
                                  : context.go('/'),
                              borderRadius: BorderRadius.circular(9999),
                              child: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: tokens.surface,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: tokens.surfaceBorder,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Icon(
                                  LucideIcons.arrowLeft,
                                  size: 18,
                                  color: tokens.inkPrimary,
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 88),
                            child: Column(
                              children: [
                                Text(
                                  'ATTENDANCE TRACKER',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: app.fontStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: tokens.inkMuted,
                                    letterSpacing: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'cue.christuniversity.in',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: app.fontStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: tokens.inkPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (snap != null) ...[
                                  InkWell(
                                    onTap: _clearCache,
                                    borderRadius: BorderRadius.circular(9999),
                                    child: Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: tokens.urgentStatus.bg,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: tokens.urgentStatus.border,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: Icon(
                                        LucideIcons.trash2,
                                        size: 15,
                                        color: tokens.urgentStatus.text,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                InkWell(
                                  onTap: _startSmartSync,
                                  borderRadius: BorderRadius.circular(9999),
                                  child: Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: tokens.accent,
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
                                    child: Icon(
                                      LucideIcons.refreshCw,
                                      size: 16,
                                      color: tokens.accentInk,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (snap != null) ...[
                        const SizedBox(height: 12),
                        // Segmented rule progress bar from Image 3 header
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                height: 3,
                                decoration: BoxDecoration(
                                  color: eligibility.overallEligible
                                      ? tokens.completedStatus.text
                                      : tokens.urgentStatus.text,
                                  borderRadius: BorderRadius.circular(9999),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Container(
                                height: 3,
                                decoration: BoxDecoration(
                                  color: eligibility.allSubjectsEligible
                                      ? tokens.completedStatus.text
                                      : tokens.dueSoonStatus.text,
                                  borderRadius: BorderRadius.circular(9999),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Container(
                                height: 3,
                                decoration: BoxDecoration(
                                  color: tokens.inkPrimary,
                                  borderRadius: BorderRadius.circular(9999),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () async => _startSmartSync(),
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_loading)
                            Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: tokens.surface,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(color: tokens.surfaceBorder),
                              ),
                              alignment: Alignment.center,
                              child: const CircularProgressIndicator(),
                            )
                          else if (snap == null)
                            Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: tokens.surface,
                                borderRadius: BorderRadius.circular(26),
                                border: Border.all(color: tokens.surfaceBorder),
                              ),
                              child: Column(
                                children: [
                                  Container(
                                    width: 60,
                                    height: 60,
                                    decoration: BoxDecoration(
                                      color: tokens.surfaceElevated,
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    alignment: Alignment.center,
                                    child: Icon(
                                      LucideIcons.graduationCap,
                                      size: 28,
                                      color: tokens.inkPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Connect CUE Portal',
                                    style: app.fontStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      color: tokens.inkPrimary,
                                      letterSpacing: -0.3,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Track >=85% overall and >=75% per subject with instant attend/skip simulations.',
                                    textAlign: TextAlign.center,
                                    style: app.fontStyle(
                                      fontSize: 13.5,
                                      color: tokens.inkSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        LucideIcons.shieldCheck,
                                        size: 14,
                                        color: tokens.completedStatus.text,
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          'Encrypted local credential vault',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: app.fontStyle(
                                            fontSize: 12,
                                            color: tokens.inkMuted,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 20),
                                  SizedBox(
                                    width: double.infinity,
                                    child: FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: tokens.accent,
                                        foregroundColor: tokens.accentInk,
                                        minimumSize: const Size.fromHeight(56),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 24,
                                          vertical: 18,
                                        ),
                                        shape: const StadiumBorder(),
                                      ),
                                      onPressed: _openSyncModal,
                                      icon: const Icon(
                                        LucideIcons.lock,
                                        size: 15,
                                      ),
                                      label: const Text('Connect & Sync'),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else ...[
                            AttendanceHeroCard(
                              overallAttended: overallAttended,
                              overallConducted: overallConducted,
                              overallPercentage: overallPct,
                              eligibility: eligibility,
                              fetchedAt: snap.fetchedAt,
                              semesterLabel: snap.semesterLabel,
                              hasSimulation: hasSimulation,
                              syncing: _silentSyncing,
                              onSyncPress: _startSmartSync,
                              onResetSimulation: () =>
                                  setState(() => _simMap.clear()),
                            ),
                            const SizedBox(height: 14),
                            TextField(
                              onChanged: (v) => setState(() => _query = v),
                              decoration: InputDecoration(
                                hintText: 'Filter courses...',
                                prefixIcon: Icon(
                                  LucideIcons.search,
                                  size: 16,
                                  color: tokens.inkMuted,
                                ),
                                filled: true,
                                fillColor: tokens.surface,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(9999),
                                  borderSide: BorderSide(
                                    color: tokens.surfaceBorder,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(9999),
                                  borderSide: BorderSide(
                                    color: tokens.surfaceBorder,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(9999),
                                  borderSide: BorderSide(
                                    color: tokens.inkPrimary,
                                    width: 1.2,
                                  ),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _AttendanceFilterPill(
                                  label: 'All (${grouped.length})',
                                  selected: _filter == 'all',
                                  onTap: () => setState(() => _filter = 'all'),
                                  app: app,
                                ),
                                _AttendanceFilterPill(
                                  label: '<75% ($below75Count)',
                                  selected: _filter == 'below75',
                                  onTap: () =>
                                      setState(() => _filter = 'below75'),
                                  app: app,
                                ),
                                _AttendanceFilterPill(
                                  label:
                                      '>=75% (${grouped.length - below75Count})',
                                  selected: _filter == 'eligible',
                                  onTap: () =>
                                      setState(() => _filter = 'eligible'),
                                  app: app,
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Text(
                                  'Courses',
                                  style: app.fontStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: tokens.inkPrimary,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '${eligibility.eligibleCount}/${eligibility.totalCount} ELIGIBLE',
                                  style: app.fontStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: tokens.inkMuted,
                                    letterSpacing: 1.0,
                                    tabularNums: true,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (filtered.isEmpty)
                              Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: tokens.surface,
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                    color: tokens.surfaceBorder,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'No matching courses',
                                  style: app.fontStyle(
                                    fontSize: 13.5,
                                    color: tokens.inkMuted,
                                  ),
                                ),
                              )
                            else
                              ...filtered.map(
                                (g) => Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: SubjectAttendanceCard(
                                    group: g,
                                    overallAttended: overallAttended,
                                    overallConducted: overallConducted,
                                    onSimulateAttend: _simAttend,
                                    onSimulateMiss: _simMiss,
                                    onResetGroupSim: _resetGroupSim,
                                  ),
                                ),
                              ),
                          ],
                        ],
                      ),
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

class _AttendanceFilterPill extends StatelessWidget {
  const _AttendanceFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.app,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final AppController app;

  @override
  Widget build(BuildContext context) {
    final tokens = app.tokens;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? tokens.accent : tokens.surface,
          borderRadius: BorderRadius.circular(9999),
          border: Border.all(
            color: selected ? tokens.accent : tokens.surfaceBorder,
          ),
        ),
        child: Text(
          label,
          style: app.fontStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? tokens.accentInk : tokens.inkBody,
          ),
        ),
      ),
    );
  }
}
