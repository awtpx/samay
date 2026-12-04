import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../../domain/models/academic_models.dart';
import '../../../../utils/time_utils.dart';
import '../../../core/state/app_controller.dart';
import '../../../core/widgets/due_date_time_picker.dart';

class DashboardDeadlinesPanel extends StatefulWidget {
  const DashboardDeadlinesPanel({
    super.key,
    required this.isAdmin,
    required this.isDesktop,
    required this.onFeedback,
  });

  final bool isAdmin;
  final bool isDesktop;
  final void Function({required bool isError, required String text}) onFeedback;

  @override
  State<DashboardDeadlinesPanel> createState() =>
      _DashboardDeadlinesPanelState();
}

class _DashboardDeadlinesPanelState extends State<DashboardDeadlinesPanel> {
  final _titleCtrl = TextEditingController();
  final _modeCtrl = TextEditingController(text: 'LMS Portal Upload');
  final _descCtrl = TextEditingController();

  String? _editingId;
  String? _selectedRoomId;
  String _selectedSubject = 'General';
  DeadlineType _selectedType = DeadlineType.assignment;
  late int _dueAtMs;
  String _listFilter = 'All';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _dueAtMs = DateTime.now()
        .add(const Duration(hours: 24))
        .millisecondsSinceEpoch;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _modeCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _startEdit(DeadlineItem d) {
    setState(() {
      _editingId = d.id;
      _titleCtrl.text = d.title;
      _modeCtrl.text = d.submissionMode;
      _descCtrl.text = d.description;
      _selectedRoomId = d.roomId;
      _selectedSubject = d.subject;
      _selectedType = d.type;
      _dueAtMs = d.dueAt;
    });
  }

  void _cancelEdit() {
    setState(() {
      _editingId = null;
      _titleCtrl.clear();
      _descCtrl.clear();
      _modeCtrl.text = 'LMS Portal Upload';
      _selectedSubject = 'General';
      _selectedType = DeadlineType.assignment;
      _dueAtMs = DateTime.now()
          .add(const Duration(hours: 24))
          .millisecondsSinceEpoch;
    });
  }

  Future<void> _submit(AppController app) async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      widget.onFeedback(isError: true, text: 'Enter a deadline title.');
      return;
    }
    if (_dueAtMs <= DateTime.now().millisecondsSinceEpoch) {
      widget.onFeedback(
        isError: true,
        text: 'Select a future due date and time.',
      );
      return;
    }
    setState(() => _saving = true);
    final input = NewDeadlineInput(
      title: title,
      subject: _selectedSubject,
      type: _selectedType,
      dueAt: _dueAtMs,
      description: _descCtrl.text.trim(),
      submissionMode: _modeCtrl.text.trim(),
      roomId: widget.isAdmin ? _selectedRoomId : app.profile.roomId,
    );

    final err = _editingId != null
        ? await app.updateDeadline(_editingId!, input)
        : await app.addDeadline(input);

    if (!mounted) return;
    setState(() => _saving = false);
    if (err != null) {
      widget.onFeedback(isError: true, text: err);
    } else {
      widget.onFeedback(
        isError: false,
        text: _editingId != null ? 'Deadline updated.' : 'Deadline published.',
      );
      _cancelEdit();
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    final subjectNames = [
      'General',
      ...{for (final s in app.classSubjects) s.subject},
    ];
    if (!subjectNames.contains(_selectedSubject)) _selectedSubject = 'General';

    final upcoming = app.deadlines
        .where((d) => d.dueAt > nowMs)
        .where((d) => _listFilter == 'All' || d.subject == _listFilter)
        .toList()
      ..sort((a, b) => a.dueAt.compareTo(b.dueAt));

    final formCard = Container(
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
              Icon(LucideIcons.calendarPlus, size: 17, color: tokens.accentText),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _editingId != null ? 'Update Deadline' : 'Post New Deadline',
                  style: app.fontStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: tokens.inkPrimary,
                  ),
                ),
              ),
              if (_editingId != null)
                TextButton.icon(
                  onPressed: _cancelEdit,
                  icon: const Icon(LucideIcons.x, size: 14),
                  label: const Text('Cancel Edit'),
                ),
            ],
          ),
          if (widget.isAdmin) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('General (All Rooms)'),
                  selected: _selectedRoomId == null,
                  onSelected: (_) => setState(() => _selectedRoomId = null),
                ),
                ...app.rooms.map(
                  (r) => ChoiceChip(
                    label: Text(r.roomName),
                    selected: _selectedRoomId == r.id,
                    onSelected: (_) => setState(() => _selectedRoomId = r.id),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _titleCtrl,
            decoration: InputDecoration(
              labelText: 'Deadline Title',
              filled: true,
              fillColor: tokens.inputFill,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: subjectNames.map((s) {
              return ChoiceChip(
                label: Text(s),
                selected: _selectedSubject == s,
                onSelected: (_) => setState(() => _selectedSubject = s),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            children: DeadlineType.values.map((t) {
              return ChoiceChip(
                label: Text(t.wireValue),
                selected: _selectedType == t,
                onSelected: (_) => setState(() => _selectedType = t),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          DueDateTimePicker(
            valueMs: _dueAtMs,
            onChangeMs: (ms) => setState(() => _dueAtMs = ms),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _modeCtrl,
            decoration: InputDecoration(
              labelText: 'Submission Mode',
              filled: true,
              fillColor: tokens.inputFill,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _descCtrl,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: 'Instructions',
              filled: true,
              fillColor: tokens.inputFill,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: tokens.accent,
              foregroundColor: tokens.accentInk,
              minimumSize: const Size.fromHeight(56),
              padding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 18,
              ),
            ),
            onPressed: _saving ? null : () => _submit(app),
            icon: const Icon(LucideIcons.check, size: 16),
            label: Text(
              _saving
                  ? 'Saving...'
                  : _editingId != null
                  ? 'Save Deadline Changes'
                  : 'Publish Deadline',
            ),
          ),
        ],
      ),
    );

    final listCard = Container(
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
              Icon(
                LucideIcons.calendarClock,
                size: 17,
                color: tokens.accentText,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Posted Deadlines (${upcoming.length})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: app.fontStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: tokens.inkPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: ['All', ...subjectNames].map((f) {
              return ChoiceChip(
                label: Text(f),
                selected: _listFilter == f,
                onSelected: (_) => setState(() => _listFilter = f),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          if (upcoming.isEmpty)
            Text(
              'No upcoming deadlines in this scope.',
              style: app.fontStyle(fontSize: 13, color: tokens.inkMuted),
            )
          else
            ...upcoming.map((d) {
              final canEdit =
                  widget.isAdmin ||
                  (app.profile.roomId != null &&
                      d.roomId == app.profile.roomId);
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: tokens.inputFill,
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
                            '${d.courseCode} • ${d.subject}',
                            style: app.fontStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: tokens.accentText,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            d.title,
                            style: app.fontStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: tokens.inkPrimary,
                            ),
                          ),
                          Text(
                            formatDueTimestamp(d.dueAt, nowMs),
                            style: app.fontStyle(
                              fontSize: 11.5,
                              color: tokens.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (canEdit) ...[
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _startEdit(d),
                        icon: Icon(
                          LucideIcons.pencil,
                          size: 15,
                          color: tokens.inkSecondary,
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => app.deleteDeadline(d.id),
                        icon: Icon(
                          LucideIcons.trash2,
                          size: 15,
                          color: tokens.urgentStatus.text,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
        ],
      ),
    );

    if (widget.isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: formCard),
          const SizedBox(width: 14),
          Expanded(child: listCard),
        ],
      );
    }
    return Column(
      children: [formCard, const SizedBox(height: 14), listCard],
    );
  }
}
