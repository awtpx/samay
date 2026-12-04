import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/academic_models.dart';
import '../../../utils/picked_file_reader.dart';
import '../state/app_controller.dart';
import 'due_date_time_picker.dart';
import 'motion_primitives.dart';

class CreateActionSheet extends StatefulWidget {
  const CreateActionSheet({super.key});

  @override
  State<CreateActionSheet> createState() => _CreateActionSheetState();
}

class _CreateActionSheetState extends State<CreateActionSheet> {
  // Deadline fields
  final _dlTitleCtrl = TextEditingController();
  final _dlModeCtrl = TextEditingController(text: 'LMS Portal Upload');
  final _dlDescCtrl = TextEditingController();
  String _dlSubject = 'General';
  DeadlineType _dlType = DeadlineType.assignment;
  late int _dlDueAtMs;

  // Asset fields
  final _asTitleCtrl = TextEditingController();
  final _asSizeCtrl = TextEditingController(text: '2.0');
  final _asSummaryCtrl = TextEditingController();
  String _asSubject = 'General';
  AssetCategory _asCategory = AssetCategory.lectureNotes;
  AssetFileType _asFileType = AssetFileType.pdf;
  final List<PickedFilePayload> _pickedFiles = [];

  // Notice fields
  final _noticeTitleCtrl = TextEditingController();
  final _noticeMsgCtrl = TextEditingController();
  AdminPopupSeverity _noticeSeverity = AdminPopupSeverity.info;

  String? _errorText;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _dlDueAtMs = DateTime.now()
        .add(const Duration(hours: 24))
        .millisecondsSinceEpoch;
  }

  @override
  void dispose() {
    _dlTitleCtrl.dispose();
    _dlModeCtrl.dispose();
    _dlDescCtrl.dispose();
    _asTitleCtrl.dispose();
    _asSizeCtrl.dispose();
    _asSummaryCtrl.dispose();
    _noticeTitleCtrl.dispose();
    _noticeMsgCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickFiles() async {
    final files = await FilePicker.pickFiles();
    if (files.isEmpty) return;

    final loaded = <PickedFilePayload>[];
    for (final f in files) {
      final bytes = await readPickedPlatformFileBytes(f);
      final size = readPickedPlatformFileSize(f, bytes);
      loaded.add(
        PickedFilePayload(
          name: f.name,
          uri: readPickedPlatformFileUri(f),
          size: size,
          bytes: bytes,
        ),
      );
    }
    if (!mounted || loaded.isEmpty) return;

    setState(() {
      _pickedFiles.addAll(loaded);
      final first = _pickedFiles.first;
      if (_asTitleCtrl.text.trim().isEmpty) {
        final dot = first.name.lastIndexOf('.');
        _asTitleCtrl.text = dot > 0 ? first.name.substring(0, dot) : first.name;
      }
      _asFileType = inferFileTypeFromFile(first.name, first.mimeType);
      if (first.size != null && first.size! > 0) {
        _asSizeCtrl.text = (first.size! / (1024 * 1024)).toStringAsFixed(1);
      }
    });
  }

  Future<void> _submitDeadline(AppController app) async {
    final title = _dlTitleCtrl.text.trim();
    if (title.isEmpty) {
      setState(() => _errorText = 'Enter a deadline title.');
      return;
    }
    if (_dlDueAtMs <= DateTime.now().millisecondsSinceEpoch) {
      setState(() => _errorText = 'Choose a future due date and time.');
      return;
    }
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    final err = await app.addDeadline(
      NewDeadlineInput(
        title: title,
        subject: _dlSubject,
        type: _dlType,
        dueAt: _dlDueAtMs,
        description: _dlDescCtrl.text.trim(),
        submissionMode: _dlModeCtrl.text.trim(),
      ),
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (err != null) {
      setState(() => _errorText = err);
    } else {
      _dlTitleCtrl.clear();
      _dlDescCtrl.clear();
      app.showToast('Deadline published');
      app.closeCreateSheet();
    }
  }

  Future<void> _submitAsset(AppController app) async {
    final title = _asTitleCtrl.text.trim();
    if (title.isEmpty && _pickedFiles.isEmpty) {
      setState(() => _errorText = 'Enter a title or pick at least one file.');
      return;
    }
    setState(() {
      _submitting = true;
      _errorText = null;
    });

    String? err;
    if (_pickedFiles.length > 1) {
      final batch = _pickedFiles.map((f) {
        final fType = inferFileTypeFromFile(f.name, f.mimeType);
        final mb = f.size != null
            ? (f.size! / (1024 * 1024)).toStringAsFixed(1)
            : _asSizeCtrl.text.trim();
        final dot = f.name.lastIndexOf('.');
        final fTitle = dot > 0 ? f.name.substring(0, dot) : f.name;
        return NewAssetInput(
          title: fTitle,
          subject: _asSubject,
          category: _asCategory,
          fileType: fType,
          sizeLabel: '$mb MB',
          summary: _asSummaryCtrl.text.trim(),
          pickedFile: f,
        );
      }).toList();
      final res = await app.addAssetsBatch(batch);
      err = res.error;
    } else {
      final picked = _pickedFiles.isNotEmpty ? _pickedFiles.first : null;
      err = await app.addAsset(
        NewAssetInput(
          title: title.isNotEmpty ? title : (picked?.name ?? 'Untitled Asset'),
          subject: _asSubject,
          category: _asCategory,
          fileType: _asFileType,
          sizeLabel: '${_asSizeCtrl.text.trim()} MB',
          summary: _asSummaryCtrl.text.trim(),
          pickedFile: picked,
        ),
      );
    }

    if (!mounted) return;
    setState(() => _submitting = false);
    if (err != null) {
      setState(() => _errorText = err);
    } else {
      _asTitleCtrl.clear();
      _asSummaryCtrl.clear();
      _pickedFiles.clear();
      app.showToast('Asset uploaded');
      app.closeCreateSheet();
    }
  }

  Future<void> _submitNotice(AppController app) async {
    final title = _noticeTitleCtrl.text.trim();
    final msg = _noticeMsgCtrl.text.trim();
    if (title.isEmpty || msg.isEmpty) {
      setState(() => _errorText = 'Enter both announcement title and message.');
      return;
    }
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    final err = await app.publishAdminPopup(
      title: title,
      message: msg,
      severity: _noticeSeverity,
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (err != null) {
      setState(() => _errorText = err);
    } else {
      _noticeTitleCtrl.clear();
      _noticeMsgCtrl.clear();
      app.showToast('Announcement posted');
      app.closeCreateSheet();
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    if (!app.isCreateSheetOpen) return const SizedBox.shrink();

    final tokens = app.tokens;
    final subjectOptions = [
      'General',
      ...{for (final s in app.classSubjects) s.subject},
    ];
    if (!subjectOptions.contains(_dlSubject)) _dlSubject = 'General';
    if (!subjectOptions.contains(_asSubject)) _asSubject = 'General';

    return ColoredBox(
      color: const Color(0x7A000000),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: MotionSlideEntrance(
          beginOffsetY: 36,
          duration: const Duration(milliseconds: 260),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 500,
              maxHeight: MediaQuery.sizeOf(context).height * 0.86,
            ),
          child: Material(
            color: tokens.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: tokens.surfaceBorder,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 12, 8),
                  child: Row(
                    children: [
                      Text(
                        'Quick Create',
                        style: app.fontStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: tokens.inkPrimary,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: app.closeCreateSheet,
                        icon: Icon(LucideIcons.x, color: tokens.inkSecondary),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Privilege banner
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: app.canPublish
                                ? tokens.accentSoft
                                : tokens.urgentStatus.bg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                app.canPublish
                                    ? LucideIcons.shieldCheck
                                    : LucideIcons.lock,
                                size: 16,
                                color: app.canPublish
                                    ? tokens.accentText
                                    : tokens.urgentStatus.text,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  app.canPublish
                                      ? 'Publishing as ${app.role.displayLabel} • ${app.profile.roomName ?? "Global"}'
                                      : 'Student accounts have read-only access.',
                                  style: app.fontStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: app.canPublish
                                        ? tokens.accentText
                                        : tokens.urgentStatus.text,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (app.canPublish) ...[
                          const SizedBox(height: 12),
                          // Segmented Tabs
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: tokens.chipFill,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: tokens.chipBorder),
                            ),
                            child: Row(
                              children: [
                                _TabOption(
                                  label: 'Deadline',
                                  icon: LucideIcons.calendarPlus,
                                  active: app.createTab == 'deadline',
                                  onTap: () => app.setCreateTab('deadline'),
                                ),
                                _TabOption(
                                  label: 'Asset',
                                  icon: LucideIcons.fileUp,
                                  active: app.createTab == 'asset',
                                  onTap: () => app.setCreateTab('asset'),
                                ),
                                _TabOption(
                                  label: 'Notice',
                                  icon: LucideIcons.megaphone,
                                  active: app.createTab == 'notice',
                                  onTap: () => app.setCreateTab('notice'),
                                ),
                              ],
                            ),
                          ),
                          if (_errorText != null) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: tokens.urgentStatus.bg,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: tokens.urgentStatus.border,
                                ),
                              ),
                              child: Text(
                                _errorText!,
                                style: app.fontStyle(
                                  fontSize: 12.5,
                                  color: tokens.urgentStatus.text,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          if (app.createTab == 'deadline') ...[
                            _FieldLabel('Title', app),
                            TextField(
                              controller: _dlTitleCtrl,
                              decoration: _inputDeco(
                                app,
                                'e.g. Wireshark Lab 05 Report',
                              ),
                            ),
                            const SizedBox(height: 12),
                            _FieldLabel('Course', app),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: subjectOptions.map((s) {
                                final active = _dlSubject == s;
                                return ChoiceChip(
                                  label: Text(s),
                                  selected: active,
                                  onSelected: (_) =>
                                      setState(() => _dlSubject = s),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 12),
                            _FieldLabel('Type', app),
                            Wrap(
                              spacing: 6,
                              children: DeadlineType.values.map((t) {
                                return ChoiceChip(
                                  label: Text(t.wireValue),
                                  selected: _dlType == t,
                                  onSelected: (_) =>
                                      setState(() => _dlType = t),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 12),
                            DueDateTimePicker(
                              label: 'Due Date & Time',
                              valueMs: _dlDueAtMs,
                              onChangeMs: (ms) =>
                                  setState(() => _dlDueAtMs = ms),
                            ),
                            const SizedBox(height: 12),
                            _FieldLabel('Submission Channel', app),
                            TextField(
                              controller: _dlModeCtrl,
                              decoration: _inputDeco(app, 'LMS Portal Upload'),
                            ),
                            const SizedBox(height: 12),
                            _FieldLabel('Instructions (optional)', app),
                            TextField(
                              controller: _dlDescCtrl,
                              maxLines: 3,
                              decoration: _inputDeco(
                                app,
                                'Add submission rubric or instructions...',
                              ),
                            ),
                            const SizedBox(height: 16),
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
                              onPressed: _submitting
                                  ? null
                                  : () => _submitDeadline(app),
                              icon: const Icon(LucideIcons.check, size: 16),
                              label: Text(
                                _submitting
                                    ? 'Publishing...'
                                    : 'Publish Deadline',
                              ),
                            ),
                          ] else if (app.createTab == 'asset') ...[
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(52),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 15,
                                ),
                              ),
                              onPressed: _pickFiles,
                              icon: const Icon(LucideIcons.paperclip, size: 16),
                              label: Text(
                                _pickedFiles.isEmpty
                                    ? 'Pick File(s) from Device'
                                    : '${_pickedFiles.length} file(s) attached',
                              ),
                            ),
                            if (_pickedFiles.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: _pickedFiles
                                    .asMap()
                                    .entries
                                    .map(
                                      (e) => InputChip(
                                        label: Text(e.value.name),
                                        onDeleted: () => setState(
                                          () => _pickedFiles.removeAt(e.key),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ],
                            const SizedBox(height: 12),
                            _FieldLabel('Resource Title', app),
                            TextField(
                              controller: _asTitleCtrl,
                              decoration: _inputDeco(
                                app,
                                'e.g. Unit 3 Lecture Slides',
                              ),
                            ),
                            const SizedBox(height: 12),
                            _FieldLabel('Course Folder', app),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: subjectOptions.map((s) {
                                return ChoiceChip(
                                  label: Text(s),
                                  selected: _asSubject == s,
                                  onSelected: (_) =>
                                      setState(() => _asSubject = s),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 12),
                            _FieldLabel('Category', app),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: AssetCategory.values.map((c) {
                                return ChoiceChip(
                                  label: Text(c.wireValue),
                                  selected: _asCategory == c,
                                  onSelected: (_) =>
                                      setState(() => _asCategory = c),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 12),
                            _FieldLabel('File Type', app),
                            Wrap(
                              spacing: 6,
                              children:
                                  [
                                    AssetFileType.pdf,
                                    AssetFileType.zip,
                                    AssetFileType.docx,
                                    AssetFileType.ppt,
                                    AssetFileType.video,
                                    AssetFileType.image,
                                  ].map((ft) {
                                    return ChoiceChip(
                                      label: Text(ft.wireValue),
                                      selected: _asFileType == ft,
                                      onSelected: (_) =>
                                          setState(() => _asFileType = ft),
                                    );
                                  }).toList(),
                            ),
                            const SizedBox(height: 12),
                            _FieldLabel('Summary Note', app),
                            TextField(
                              controller: _asSummaryCtrl,
                              maxLines: 2,
                              decoration: _inputDeco(
                                app,
                                'Brief topic summary...',
                              ),
                            ),
                            const SizedBox(height: 16),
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
                              onPressed: _submitting
                                  ? null
                                  : () => _submitAsset(app),
                              icon: const Icon(LucideIcons.fileUp, size: 16),
                              label: Text(
                                _submitting ? 'Uploading...' : 'Upload Asset',
                              ),
                            ),
                          ] else ...[
                            _FieldLabel('Announcement Title', app),
                            TextField(
                              controller: _noticeTitleCtrl,
                              decoration: _inputDeco(
                                app,
                                'e.g. Lab Schedule Shift',
                              ),
                            ),
                            const SizedBox(height: 12),
                            _FieldLabel('Priority', app),
                            Wrap(
                              spacing: 6,
                              children: AdminPopupSeverity.values.map((s) {
                                return ChoiceChip(
                                  label: Text(s.wireValue.toUpperCase()),
                                  selected: _noticeSeverity == s,
                                  onSelected: (_) =>
                                      setState(() => _noticeSeverity = s),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 12),
                            _FieldLabel('Message', app),
                            TextField(
                              controller: _noticeMsgCtrl,
                              maxLines: 4,
                              decoration: _inputDeco(
                                app,
                                'Write an instant room announcement...',
                              ),
                            ),
                            const SizedBox(height: 16),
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
                              onPressed: _submitting
                                  ? null
                                  : () => _submitNotice(app),
                              icon: const Icon(LucideIcons.send, size: 16),
                              label: Text(
                                _submitting
                                    ? 'Posting...'
                                    : 'Post Announcement',
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDeco(AppController app, String hint) {
    final tokens = app.tokens;
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: tokens.inputFill,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: tokens.surfaceBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: tokens.surfaceBorder),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text, this.app);
  final String text;
  final AppController app;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: app.fontStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: app.tokens.inkSecondary,
        ),
      ),
    );
  }
}

class _TabOption extends StatelessWidget {
  const _TabOption({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          decoration: BoxDecoration(
            color: active ? tokens.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 14,
                  color: active ? tokens.inkPrimary : tokens.inkMuted,
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: app.fontStyle(
                    fontSize: 12,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: active ? tokens.inkPrimary : tokens.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
