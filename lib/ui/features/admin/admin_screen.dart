import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../data/services/academic_service.dart';
import '../../../data/services/supabase_client_service.dart';
import '../../../domain/models/academic_models.dart';
import '../../../utils/picked_file_reader.dart';
import '../../core/state/app_controller.dart';
import '../../core/widgets/atom_background.dart';
import '../../core/widgets/network_status_dot.dart';
import 'widgets/dashboard_assets_panel.dart';
import 'widgets/dashboard_deadlines_panel.dart';
import 'widgets/dashboard_people_panel.dart';
import 'widgets/dashboard_timetable_panel.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({
    super.key,
    this.embedded = false,
    this.onBack,
  });

  /// When true, renders directly inside [TabsShell]'s swipeable [PageView]
  /// without a nested [Scaffold] and reserves bottom clearance for [FloatingTabBar].
  final bool embedded;
  final VoidCallback? onBack;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  String _tab = 'deadlines';
  int _tabDirection = 1;
  String _selectedRoomId = 'all';
  String? _feedbackText;
  bool _feedbackIsError = false;

  // Room create/edit
  final _roomNameCtrl = TextEditingController();
  final _roomUnivCtrl = TextEditingController();
  final _roomDeptCtrl = TextEditingController();
  final _roomSectionCtrl = TextEditingController();
  final _roomClassTeacherCtrl = TextEditingController();
  final _semBadgeCtrl = TextEditingController(
    text: 'SEMESTER III • B.TECH CSE',
  );
  final _secretCodeCtrl = TextEditingController();
  String? _editingRoomId;
  final _editRoomNameCtrl = TextEditingController();
  final _editRoomUnivCtrl = TextEditingController();
  final _editRoomDeptCtrl = TextEditingController();
  final _editRoomSectionCtrl = TextEditingController();
  final _editRoomTeacherCtrl = TextEditingController();
  final _editRoomSemCtrl = TextEditingController();
  final _editRoomCodeCtrl = TextEditingController();

  // Subject create/edit
  final _subNameCtrl = TextEditingController();
  final _subCodeCtrl = TextEditingController();
  final _subShortCtrl = TextEditingController();
  final _subInstCtrl = TextEditingController();
  String? _subjectRoomId;
  bool _showAllSubjects = true;

  // Broadcast & App Update
  final _popupTitleCtrl = TextEditingController();
  final _popupMsgCtrl = TextEditingController();
  final _popupBtnLabelCtrl = TextEditingController();
  final _popupBtnUrlCtrl = TextEditingController();
  AdminPopupSeverity _popupSeverity = AdminPopupSeverity.info;
  String _popupAudience = 'all'; // 'all' | 'room' | 'user'
  String? _popupTargetRoomId;
  String? _popupTargetUserId;
  PickedFilePayload? _popupImage;

  final _updVerCtrl = TextEditingController();
  final _updTitleCtrl = TextEditingController();
  final _updMsgCtrl = TextEditingController();
  final _updUrlCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      final app = context.read<AppController>();
      setState(() {
        _tab = app.role == UserRole.admin ? 'rooms' : 'deadlines';
      });
    });
  }

  @override
  void dispose() {
    _roomNameCtrl.dispose();
    _roomUnivCtrl.dispose();
    _roomDeptCtrl.dispose();
    _roomSectionCtrl.dispose();
    _roomClassTeacherCtrl.dispose();
    _semBadgeCtrl.dispose();
    _secretCodeCtrl.dispose();
    _editRoomNameCtrl.dispose();
    _editRoomUnivCtrl.dispose();
    _editRoomDeptCtrl.dispose();
    _editRoomSectionCtrl.dispose();
    _editRoomTeacherCtrl.dispose();
    _editRoomSemCtrl.dispose();
    _editRoomCodeCtrl.dispose();
    _subNameCtrl.dispose();
    _subCodeCtrl.dispose();
    _subShortCtrl.dispose();
    _subInstCtrl.dispose();
    _popupTitleCtrl.dispose();
    _popupMsgCtrl.dispose();
    _popupBtnLabelCtrl.dispose();
    _popupBtnUrlCtrl.dispose();
    _updVerCtrl.dispose();
    _updTitleCtrl.dispose();
    _updMsgCtrl.dispose();
    _updUrlCtrl.dispose();
    super.dispose();
  }

  void _setFeedback({required bool isError, required String text}) {
    setState(() {
      _feedbackIsError = isError;
      _feedbackText = text;
    });
  }

  String _generateCode() {
    final num = 1000 + math.Random().nextInt(9000);
    return 'CSE-$num';
  }

  Future<void> _resetRoomChat(AppController app, ClassRoom room) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Reset ${room.roomName} Chat?'),
        content: const Text('Deletes all chat messages in this room.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: app.tokens.urgentStatus.text,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reset Chat'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await AcademicService().resetRoomMessages(room.id);
    await SupabaseClientService.client
        .channel('room-chat-${room.id}')
        .sendBroadcastMessage(
          event: 'room_reset',
          payload: {'room_id': room.id},
        );
    _setFeedback(isError: false, text: 'Chat reset for ${room.roomName}.');
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final isAdmin = app.role == UserRole.admin;
    final isDesktop = MediaQuery.sizeOf(context).width >= 820;

    final tabs = isAdmin
        ? [
            (id: 'rooms', label: 'Rooms (${app.rooms.length})'),
            (id: 'subjects', label: 'Subjects (${app.subjects.length})'),
            (id: 'timetable', label: 'Timetable (${app.timetableSlots.length})'),
            (id: 'deadlines', label: 'Deadlines (${app.deadlines.length})'),
            (id: 'files', label: 'Files & Assets (${app.assets.length})'),
            (id: 'people', label: 'People (${app.participants.length})'),
            (id: 'updates', label: 'Popups & Updates'),
          ]
        : [
            (id: 'deadlines', label: 'Deadlines (${app.deadlines.length})'),
            (id: 'timetable', label: 'Timetable (${app.timetableSlots.length})'),
            (id: 'files', label: 'Files & Assets (${app.assets.length})'),
            (id: 'updates', label: 'Announcements'),
          ];

    if (!tabs.any((t) => t.id == _tab)) {
      _tab = tabs.first.id;
    }

    final content = SafeArea(
      bottom: !widget.embedded,
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
            decoration: BoxDecoration(
              color: widget.embedded ? Colors.transparent : tokens.canvas,
              border: Border(
                bottom: BorderSide(color: tokens.surfaceBorder),
              ),
            ),
            child: Row(
              children: [
                const SizedBox(width: 4),
                const NetworkStatusDot(size: 8),
                IconButton(
                  onPressed: widget.onBack ??
                      () => context.canPop()
                          ? context.pop()
                          : context.go('/'),
                  icon: Icon(
                    LucideIcons.arrowLeft,
                    color: tokens.inkPrimary,
                  ),
                ),
                Expanded(
                  child: Text(
                    isAdmin ? 'Admin Console' : 'CR Dashboard',
                    style: app.fontStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: tokens.inkPrimary,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: app.canPublish
                        ? tokens.accentSoft
                        : tokens.urgentStatus.bg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    isAdmin
                        ? 'Admin Verified'
                        : (app.canPublish ? 'CR' : 'Restricted'),
                    style: app.fontStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: app.canPublish
                          ? tokens.accentText
                          : tokens.urgentStatus.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (!app.canPublish)
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        LucideIcons.shieldAlert,
                        size: 46,
                        color: tokens.urgentStatus.text,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Admin or CR Access Required',
                        style: app.fontStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: tokens.inkPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: widget.onBack ?? () => context.go('/'),
                        child: const Text('Return'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            Expanded(
              child: ListView(
                padding: widget.embedded
                    ? const EdgeInsets.fromLTRB(16, 16, 16, 114)
                    : const EdgeInsets.all(16),
                      children: [
                        // Summary Strip
                        GridView.count(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisCount: isDesktop ? 4 : 2,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: isDesktop ? 2.4 : 2.1,
                          children: [
                            _SummaryTile(
                              label: isAdmin ? 'Class Rooms' : 'Room Subjects',
                              value: isAdmin
                                  ? '${app.rooms.length}'
                                  : '${app.classSubjects.length}',
                              app: app,
                            ),
                            _SummaryTile(
                              label: 'Deadlines',
                              value: '${app.deadlines.length}',
                              app: app,
                            ),
                            _SummaryTile(
                              label: 'Files & Assets',
                              value: '${app.assets.length}',
                              app: app,
                            ),
                            _SummaryTile(
                              label: isAdmin
                                  ? 'Active Room Code'
                                  : 'Assigned Room',
                              value: isAdmin
                                  ? (app.rooms.firstOrNull?.secretCode ?? '—')
                                  : (app.profile.roomCode ?? '—'),
                              isHero: true,
                              app: app,
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        // Horizontal Tabs
                        SizedBox(
                          height: 44,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: tabs.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 8),
                            itemBuilder: (_, idx) {
                              final t = tabs[idx];
                              final active = _tab == t.id;
                              return ChoiceChip(
                                label: Text(t.label),
                                selected: active,
                                onSelected: (_) {
                                  final prevIdx = tabs.indexWhere(
                                    (item) => item.id == _tab,
                                  );
                                  setState(() {
                                    _tabDirection = idx >= prevIdx ? 1 : -1;
                                    _tab = t.id;
                                  });
                                },
                              );
                            },
                          ),
                        ),
                        if (_feedbackText != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: _feedbackIsError
                                  ? tokens.urgentStatus.bg
                                  : tokens.completedStatus.bg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: _feedbackIsError
                                    ? tokens.urgentStatus.border
                                    : tokens.completedStatus.border,
                              ),
                            ),
                            child: Text(
                              _feedbackText!,
                              style: app.fontStyle(
                                fontSize: 12.5,
                                color: _feedbackIsError
                                    ? tokens.urgentStatus.text
                                    : tokens.completedStatus.text,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        ClipRect(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 240),
                            switchInCurve: const Cubic(0, 0, 0.2, 1),
                            switchOutCurve: const Cubic(0.4, 0, 0.2, 1),
                            transitionBuilder: (child, animation) {
                              final isIncoming =
                                  child.key == ValueKey<String>(_tab);
                              final beginOffset = isIncoming
                                  ? Offset(0.18 * _tabDirection, 0)
                                  : Offset(-0.18 * _tabDirection, 0);
                              return FadeTransition(
                                opacity: animation,
                                child: SlideTransition(
                                  position: Tween<Offset>(
                                    begin: beginOffset,
                                    end: Offset.zero,
                                  ).animate(animation),
                                  child: child,
                                ),
                              );
                            },
                            child: KeyedSubtree(
                              key: ValueKey<String>(_tab),
                              child: _tab == 'rooms' && isAdmin
                                  ? _buildRoomsTab(app)
                                  : _tab == 'subjects' && isAdmin
                                  ? _buildSubjectsTab(app)
                                  : _tab == 'timetable'
                                  ? DashboardTimetablePanel(
                                      isAdmin: isAdmin,
                                      onFeedback: _setFeedback,
                                    )
                                  : _tab == 'deadlines'
                                  ? DashboardDeadlinesPanel(
                                      isAdmin: isAdmin,
                                      isDesktop: isDesktop,
                                      onFeedback: _setFeedback,
                                    )
                                  : _tab == 'files'
                                  ? DashboardAssetsPanel(
                                      isAdmin: isAdmin,
                                      isDesktop: isDesktop,
                                      onFeedback: _setFeedback,
                                    )
                                  : _tab == 'people' && isAdmin
                                  ? DashboardPeoplePanel(
                                      selectedRoomId: _selectedRoomId,
                                      onSelectRoom: (r) =>
                                          setState(() => _selectedRoomId = r),
                                      onFeedback: _setFeedback,
                                    )
                                  : _tab == 'updates'
                                  ? _buildUpdatesTab(app, isAdmin)
                                  : const SizedBox.shrink(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );

    if (widget.embedded) {
      return content;
    }

    return Scaffold(
      backgroundColor: tokens.canvas,
      body: Stack(
        children: [
          const AtomBackground(),
          content,
        ],
      ),
    );
  }

  Widget _buildRoomsTab(AppController app) {
    final tokens = app.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: tokens.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: tokens.surfaceBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Create Secret Room ID',
                style: app.fontStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: tokens.inkPrimary,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _roomUnivCtrl,
                decoration: const InputDecoration(
                  labelText: 'University / College',
                  hintText: 'e.g. University or Institute Name',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _roomDeptCtrl,
                decoration: const InputDecoration(
                  labelText: 'Department',
                  hintText: 'e.g. Computer Science & Engineering',
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _roomNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Class / Room Name',
                        hintText: 'e.g. B.Tech CSE-A',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _roomSectionCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Section',
                        hintText: 'e.g. A (Batches A1, A2)',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _roomClassTeacherCtrl,
                decoration: const InputDecoration(
                  labelText: 'Class Teacher',
                  hintText: 'e.g. Prof. / Dr. Name',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _semBadgeCtrl,
                decoration: const InputDecoration(labelText: 'Semester Badge'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _secretCodeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Secret Code',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: () => _secretCodeCtrl.text = _generateCode(),
                    child: const Text('Generate'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () async {
                  final err = await app.createRoom(
                    roomName: _roomNameCtrl.text,
                    semesterBadge: _semBadgeCtrl.text,
                    secretCode: _secretCodeCtrl.text,
                    university: _roomUnivCtrl.text,
                    department: _roomDeptCtrl.text,
                    section: _roomSectionCtrl.text,
                    classTeacher: _roomClassTeacherCtrl.text,
                  );
                  if (err == null) {
                    _roomNameCtrl.clear();
                    _roomUnivCtrl.clear();
                    _roomDeptCtrl.clear();
                    _roomSectionCtrl.clear();
                    _roomClassTeacherCtrl.clear();
                    _secretCodeCtrl.clear();
                  }
                  _setFeedback(
                    isError: err != null,
                    text: err ?? 'Class room created.',
                  );
                },
                child: const Text('Create Room'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ...app.rooms.map((r) {
          final isEdit = _editingRoomId == r.id;
          final effectiveTeacher = r.classTeacher.trim().isNotEmpty
              ? r.classTeacher.trim()
              : app.effectiveTimetableMetaForRoom(r.id).classTeacher.trim();
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: tokens.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: tokens.surfaceBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.roomName,
                            style: app.fontStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: tokens.inkPrimary,
                            ),
                          ),
                          Text(
                            [
                              r.secretCode,
                              if (r.semesterBadge.isNotEmpty) r.semesterBadge,
                            ].join(' • '),
                            style: app.fontStyle(
                              fontSize: 12,
                              color: tokens.inkMuted,
                            ),
                          ),
                          if (r.institutionLine.isNotEmpty)
                            Text(
                              r.institutionLine,
                              style: app.fontStyle(
                                fontSize: 11.5,
                                color: tokens.inkSecondary,
                              ),
                            ),
                          if (effectiveTeacher.isNotEmpty)
                            Text(
                              'Class Teacher: $effectiveTeacher',
                              style: app.fontStyle(
                                fontSize: 11.5,
                                color: tokens.inkSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        setState(() {
                          if (isEdit) {
                            _editingRoomId = null;
                          } else {
                            _editingRoomId = r.id;
                            _editRoomNameCtrl.text = r.roomName;
                            _editRoomUnivCtrl.text = r.university;
                            _editRoomDeptCtrl.text = r.department;
                            _editRoomSectionCtrl.text = r.section;
                            _editRoomTeacherCtrl.text = effectiveTeacher;
                            _editRoomSemCtrl.text = r.semesterBadge;
                            _editRoomCodeCtrl.text = r.secretCode;
                          }
                        });
                      },
                      icon: const Icon(LucideIcons.pencil, size: 15),
                    ),
                    IconButton(
                      onPressed: () => _resetRoomChat(app, r),
                      icon: const Icon(LucideIcons.messageSquareOff, size: 15),
                    ),
                    IconButton(
                      onPressed: () async {
                        final err = await app.deleteRoom(r.id);
                        _setFeedback(
                          isError: err != null,
                          text: err ?? 'Room deleted.',
                        );
                      },
                      icon: Icon(
                        LucideIcons.trash2,
                        size: 15,
                        color: tokens.urgentStatus.text,
                      ),
                    ),
                  ],
                ),
                if (isEdit) ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: _editRoomUnivCtrl,
                    decoration: const InputDecoration(labelText: 'University / College'),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _editRoomDeptCtrl,
                    decoration: const InputDecoration(labelText: 'Department'),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _editRoomNameCtrl,
                          decoration: const InputDecoration(labelText: 'Room / Class Name'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _editRoomSectionCtrl,
                          decoration: const InputDecoration(labelText: 'Section'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _editRoomTeacherCtrl,
                    decoration: const InputDecoration(labelText: 'Class Teacher'),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _editRoomSemCtrl,
                    decoration: const InputDecoration(labelText: 'Semester Badge'),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _editRoomCodeCtrl,
                    decoration: const InputDecoration(labelText: 'Secret Code'),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: () async {
                      final err = await app.updateRoomDetails(
                        roomId: r.id,
                        secretCode: _editRoomCodeCtrl.text,
                        roomName: _editRoomNameCtrl.text,
                        semesterBadge: _editRoomSemCtrl.text,
                        university: _editRoomUnivCtrl.text,
                        department: _editRoomDeptCtrl.text,
                        section: _editRoomSectionCtrl.text,
                        classTeacher: _editRoomTeacherCtrl.text,
                      );
                      if (err == null) setState(() => _editingRoomId = null);
                      _setFeedback(
                        isError: err != null,
                        text: err ?? 'Room details updated.',
                      );
                    },
                    child: const Text('Save Room'),
                  ),
                ],
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildSubjectsTab(AppController app) {
    final tokens = app.tokens;
    final list = _showAllSubjects
        ? app.subjects
        : app.subjects.where((s) => s.roomId == _subjectRoomId).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: tokens.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: tokens.surfaceBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Add Subject',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: app.fontStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: tokens.inkPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: TextButton(
                      onPressed: () =>
                          setState(() => _showAllSubjects = !_showAllSubjects),
                      child: Text(
                        _showAllSubjects ? 'All Rooms' : 'Selected Room',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: [
                  ChoiceChip(
                    label: const Text('All Rooms'),
                    selected: _subjectRoomId == null,
                    onSelected: (_) => setState(() => _subjectRoomId = null),
                  ),
                  ...app.rooms.map(
                    (r) => ChoiceChip(
                      label: Text(r.roomName),
                      selected: _subjectRoomId == r.id,
                      onSelected: (_) => setState(() => _subjectRoomId = r.id),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _subNameCtrl,
                decoration: const InputDecoration(labelText: 'Subject Name'),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _subCodeCtrl,
                decoration: const InputDecoration(labelText: 'Course Code'),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _subShortCtrl,
                decoration: const InputDecoration(labelText: 'Short Label'),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _subInstCtrl,
                decoration: const InputDecoration(labelText: 'Instructor'),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () async {
                  final err = await app.addSubject(
                    subject: _subNameCtrl.text,
                    code: _subCodeCtrl.text,
                    shortLabel: _subShortCtrl.text,
                    instructor: _subInstCtrl.text,
                    roomId: _subjectRoomId,
                  );
                  if (err == null) {
                    _subNameCtrl.clear();
                    _subCodeCtrl.clear();
                    _subShortCtrl.clear();
                    _subInstCtrl.clear();
                  }
                  _setFeedback(
                    isError: err != null,
                    text: err ?? 'Subject added.',
                  );
                },
                child: const Text('Add Subject'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ...list.map(
          (s) => Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: tokens.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: tokens.surfaceBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${s.code} • ${s.subject}',
                        style: app.fontStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: tokens.inkPrimary,
                        ),
                      ),
                      Text(
                        '${s.shortLabel} • ${s.instructor}',
                        style: app.fontStyle(
                          fontSize: 12,
                          color: tokens.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (s.id != null)
                  IconButton(
                    onPressed: () async {
                      final err = await app.deleteSubject(s.id!);
                      _setFeedback(
                        isError: err != null,
                        text: err ?? 'Subject deleted.',
                      );
                    },
                    icon: Icon(
                      LucideIcons.trash2,
                      size: 15,
                      color: tokens.urgentStatus.text,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUpdatesTab(AppController app, bool isAdmin) {
    final tokens = app.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: tokens.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: tokens.surfaceBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isAdmin
                    ? 'Send In-App Popup Message'
                    : 'Post Room Announcement',
                style: app.fontStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: tokens.inkPrimary,
                ),
              ),
              if (isAdmin) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: [
                    ChoiceChip(
                      label: const Text('All Users'),
                      selected: _popupAudience == 'all',
                      onSelected: (_) => setState(() => _popupAudience = 'all'),
                    ),
                    ChoiceChip(
                      label: const Text('Class Room'),
                      selected: _popupAudience == 'room',
                      onSelected: (_) => setState(() => _popupAudience = 'room'),
                    ),
                    ChoiceChip(
                      label: const Text('Specific User'),
                      selected: _popupAudience == 'user',
                      onSelected: (_) => setState(() => _popupAudience = 'user'),
                    ),
                  ],
                ),
                if (_popupAudience == 'room') ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    children: app.rooms
                        .map(
                          (r) => ChoiceChip(
                            label: Text(r.roomName),
                            selected: _popupTargetRoomId == r.id,
                            onSelected: (_) =>
                                setState(() => _popupTargetRoomId = r.id),
                          ),
                        )
                        .toList(),
                  ),
                ],
                if (_popupAudience == 'user') ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    children: app.participants
                        .map(
                          (p) => ChoiceChip(
                            label: Text(p.fullName),
                            selected: _popupTargetUserId == p.id,
                            onSelected: (_) =>
                                setState(() => _popupTargetUserId = p.id),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: AdminPopupSeverity.values
                    .map(
                      (s) => ChoiceChip(
                        label: Text(s.wireValue.toUpperCase()),
                        selected: _popupSeverity == s,
                        onSelected: (_) => setState(() => _popupSeverity = s),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _popupTitleCtrl,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _popupMsgCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Message'),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _popupBtnLabelCtrl,
                decoration: const InputDecoration(
                  labelText: 'Optional Button Text',
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _popupBtnUrlCtrl,
                decoration: const InputDecoration(
                  labelText: 'Optional Action URL',
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  final f = await FilePicker.pickFile(type: FileType.image);
                  if (f != null) {
                    final bytes = await readPickedPlatformFileBytes(f);
                    final size = readPickedPlatformFileSize(f, bytes);
                    if (!mounted) return;
                    setState(
                      () => _popupImage = PickedFilePayload(
                        name: f.name,
                        uri: readPickedPlatformFileUri(f),
                        size: size,
                        bytes: bytes,
                      ),
                    );
                  }
                },
                icon: const Icon(LucideIcons.image, size: 15),
                label: Text(
                  _popupImage != null
                      ? 'Attached: ${_popupImage!.name}'
                      : 'Attach Image (optional)',
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () async {
                  final err = await app.publishAdminPopup(
                    title: _popupTitleCtrl.text,
                    message: _popupMsgCtrl.text,
                    severity: _popupSeverity,
                    targetRoomId:
                        isAdmin && _popupAudience == 'room'
                            ? _popupTargetRoomId
                            : null,
                    targetUserId:
                        isAdmin && _popupAudience == 'user'
                            ? _popupTargetUserId
                            : null,
                    actionLabel: _popupBtnLabelCtrl.text,
                    actionUrl: _popupBtnUrlCtrl.text,
                    pickedImage: _popupImage,
                  );
                  if (err == null) {
                    _popupTitleCtrl.clear();
                    _popupMsgCtrl.clear();
                    _popupBtnLabelCtrl.clear();
                    _popupBtnUrlCtrl.clear();
                    setState(() => _popupImage = null);
                  }
                  _setFeedback(
                    isError: err != null,
                    text: err ?? 'Popup sent.',
                  );
                },
                child: Text(isAdmin ? 'Send In-App Popup' : 'Post Announcement'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ...app.adminPopups.map(
          (p) => Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: tokens.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: tokens.surfaceBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${p.severity.wireValue.toUpperCase()} • ${p.title}',
                        style: app.fontStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: tokens.inkPrimary,
                        ),
                      ),
                      Text(
                        p.message,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: app.fontStyle(
                          fontSize: 12,
                          color: tokens.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => app.previewAdminPopup(p),
                  child: const Text('Preview'),
                ),
                IconButton(
                  onPressed: () => app.deleteAdminPopup(
                    p.id,
                    source: p.source,
                    imageStoragePath: p.imageStoragePath,
                  ),
                  icon: Icon(
                    LucideIcons.trash2,
                    size: 15,
                    color: tokens.urgentStatus.text,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (isAdmin) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: tokens.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: tokens.surfaceBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Notify Users of App Patch Update',
                  style: app.fontStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: tokens.inkPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _updVerCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Version Label (e.g. 1.0.1)',
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _updTitleCtrl,
                  decoration: const InputDecoration(labelText: 'Popup Title'),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _updMsgCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Release Notes'),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _updUrlCtrl,
                  decoration: const InputDecoration(
                    labelText: 'GitHub Release Download URL',
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () async {
                    final err = await app.publishAppUpdate(
                      versionLabel: _updVerCtrl.text,
                      title: _updTitleCtrl.text,
                      message: _updMsgCtrl.text,
                      downloadUrl: _updUrlCtrl.text,
                    );
                    if (err == null) {
                      _updVerCtrl.clear();
                      _updTitleCtrl.clear();
                      _updMsgCtrl.clear();
                      _updUrlCtrl.clear();
                    }
                    _setFeedback(
                      isError: err != null,
                      text: err ?? 'App patch published.',
                    );
                  },
                  child: const Text('Notify All Users & Publish Update'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ...app.appUpdates.map(
            (u) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: tokens.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: tokens.surfaceBorder),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${u.versionLabel} • ${u.title}',
                          style: app.fontStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: tokens.inkPrimary,
                          ),
                        ),
                        Text(
                          u.message,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: app.fontStyle(
                            fontSize: 12,
                            color: tokens.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => app.openPatchUpdate(u),
                    child: const Text('Preview'),
                  ),
                  IconButton(
                    onPressed: () => app.deleteAppUpdate(u.id),
                    icon: Icon(
                      LucideIcons.trash2,
                      size: 15,
                      color: tokens.urgentStatus.text,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.label,
    required this.value,
    this.isHero = false,
    required this.app,
  });

  final String label;
  final String value;
  final bool isHero;
  final AppController app;

  @override
  Widget build(BuildContext context) {
    final tokens = app.tokens;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isHero ? tokens.heroBg : tokens.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isHero ? tokens.heroBorder : tokens.surfaceBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: app.fontStyle(
              fontSize: 11,
              color: isHero ? tokens.heroSubtext : tokens.inkMuted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: app.fontStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: isHero ? tokens.heroText : tokens.inkPrimary,
              tabularNums: true,
            ),
          ),
        ],
      ),
    );
  }
}
