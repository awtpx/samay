import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../../domain/models/academic_models.dart';
import '../../../../utils/picked_file_reader.dart';
import '../../../core/state/app_controller.dart';

class DashboardAssetsPanel extends StatefulWidget {
  const DashboardAssetsPanel({
    super.key,
    required this.isAdmin,
    required this.isDesktop,
    required this.onFeedback,
  });

  final bool isAdmin;
  final bool isDesktop;
  final void Function({required bool isError, required String text}) onFeedback;

  @override
  State<DashboardAssetsPanel> createState() => _DashboardAssetsPanelState();
}

class _DashboardAssetsPanelState extends State<DashboardAssetsPanel> {
  final _titleCtrl = TextEditingController();
  final _sizeCtrl = TextEditingController(text: '2.0');
  final _summaryCtrl = TextEditingController();

  String? _editingId;
  String? _selectedRoomId;
  String _selectedSubject = 'General';
  AssetCategory _selectedCategory = AssetCategory.lectureNotes;
  AssetFileType _selectedType = AssetFileType.pdf;
  final List<PickedFilePayload> _pickedFiles = [];
  String _listFilter = 'All';
  bool _saving = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _sizeCtrl.dispose();
    _summaryCtrl.dispose();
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
      if (_titleCtrl.text.trim().isEmpty) {
        final dot = first.name.lastIndexOf('.');
        _titleCtrl.text = dot > 0 ? first.name.substring(0, dot) : first.name;
      }
      _selectedType = inferFileTypeFromFile(first.name);
      if (first.size != null && first.size! > 0) {
        _sizeCtrl.text = (first.size! / (1024 * 1024)).toStringAsFixed(1);
      }
    });
  }

  void _startEdit(AssetItem a) {
    setState(() {
      _editingId = a.id;
      _selectedRoomId = a.roomId;
      _titleCtrl.text = a.title;
      _selectedSubject = a.subject;
      _selectedCategory = a.category;
      _selectedType = a.fileType;
      _sizeCtrl.text = a.sizeMb.toStringAsFixed(1);
      _summaryCtrl.text = a.summary;
      _pickedFiles.clear();
    });
  }

  void _cancelEdit() {
    setState(() {
      _editingId = null;
      _titleCtrl.clear();
      _summaryCtrl.clear();
      _sizeCtrl.text = '2.0';
      _pickedFiles.clear();
    });
  }

  Future<void> _submit(AppController app) async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty && _pickedFiles.isEmpty) {
      widget.onFeedback(
        isError: true,
        text: 'Enter a title or pick at least one file.',
      );
      return;
    }
    setState(() => _saving = true);
    String? err;
    final roomId = widget.isAdmin ? _selectedRoomId : app.profile.roomId;
    if (_editingId != null) {
      err = await app.updateAsset(
        _editingId!,
        NewAssetInput(
          title: title,
          subject: _selectedSubject,
          category: _selectedCategory,
          fileType: _selectedType,
          sizeLabel: '${_sizeCtrl.text.trim()} MB',
          summary: _summaryCtrl.text.trim(),
          pickedFile: _pickedFiles.isNotEmpty ? _pickedFiles.first : null,
          roomId: roomId,
        ),
      );
    } else if (_pickedFiles.length > 1) {
      final batch = _pickedFiles.map((f) {
        final dot = f.name.lastIndexOf('.');
        final fTitle = dot > 0 ? f.name.substring(0, dot) : f.name;
        final mb = f.size != null
            ? (f.size! / (1024 * 1024)).toStringAsFixed(1)
            : _sizeCtrl.text.trim();
        return NewAssetInput(
          title: fTitle,
          subject: _selectedSubject,
          category: _selectedCategory,
          fileType: inferFileTypeFromFile(f.name),
          sizeLabel: '$mb MB',
          summary: _summaryCtrl.text.trim(),
          pickedFile: f,
          roomId: roomId,
        );
      }).toList();
      final res = await app.addAssetsBatch(batch);
      err = res.error;
    } else {
      final picked = _pickedFiles.isNotEmpty ? _pickedFiles.first : null;
      err = await app.addAsset(
        NewAssetInput(
          title: title.isNotEmpty ? title : (picked?.name ?? 'Untitled'),
          subject: _selectedSubject,
          category: _selectedCategory,
          fileType: _selectedType,
          sizeLabel: '${_sizeCtrl.text.trim()} MB',
          summary: _summaryCtrl.text.trim(),
          pickedFile: picked,
          roomId: roomId,
        ),
      );
    }

    if (!mounted) return;
    setState(() => _saving = false);
    if (err != null) {
      widget.onFeedback(isError: true, text: err);
    } else {
      widget.onFeedback(
        isError: false,
        text: _editingId != null ? 'Asset updated.' : 'Asset uploaded.',
      );
      _cancelEdit();
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;

    final subjectNames = [
      'General',
      ...{for (final s in app.classSubjects) s.subject},
    ];
    if (!subjectNames.contains(_selectedSubject)) _selectedSubject = 'General';

    final list = app.assets
        .where((a) => _listFilter == 'All' || a.subject == _listFilter)
        .toList();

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
              Icon(LucideIcons.fileUp, size: 17, color: tokens.accentText),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _editingId != null
                      ? 'Update File / Asset'
                      : 'Upload File / Asset',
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
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
            ),
            onPressed: _pickFiles,
            icon: const Icon(LucideIcons.paperclip, size: 15),
            label: Text(
              _pickedFiles.isEmpty
                  ? 'Attach File(s)'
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
                      onDeleted: () =>
                          setState(() => _pickedFiles.removeAt(e.key)),
                    ),
                  )
                  .toList(),
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _titleCtrl,
            decoration: InputDecoration(
              labelText: 'Title',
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
            children: subjectNames
                .map(
                  (s) => ChoiceChip(
                    label: Text(s),
                    selected: _selectedSubject == s,
                    onSelected: (_) => setState(() => _selectedSubject = s),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: AssetCategory.values
                .map(
                  (c) => ChoiceChip(
                    label: Text(c.wireValue),
                    selected: _selectedCategory == c,
                    onSelected: (_) => setState(() => _selectedCategory = c),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 10),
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
                ].map(
                  (t) => ChoiceChip(
                    label: Text(t.wireValue),
                    selected: _selectedType == t,
                    onSelected: (_) => setState(() => _selectedType = t),
                  ),
                ).toList(),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _summaryCtrl,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: 'Summary',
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
                  ? 'Uploading...'
                  : _editingId != null
                  ? 'Save Changes'
                  : 'Upload Asset',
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
              Icon(LucideIcons.folderOpen, size: 17, color: tokens.accentText),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Uploaded Files & Assets (${list.length})',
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
            children: ['All', ...subjectNames]
                .map(
                  (f) => ChoiceChip(
                    label: Text(f),
                    selected: _listFilter == f,
                    onSelected: (_) => setState(() => _listFilter = f),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 12),
          ...list.map((a) {
            final canEdit =
                widget.isAdmin ||
                (app.profile.roomId != null && a.roomId == app.profile.roomId);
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
                          '${a.courseCode} • ${a.subject}',
                          style: app.fontStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: tokens.accentText,
                          ),
                        ),
                        Text(
                          a.title,
                          style: app.fontStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: tokens.inkPrimary,
                          ),
                        ),
                        Text(
                          '${a.fileType.wireValue} • ${a.sizeLabel} • ${a.uploaderName}',
                          style: app.fontStyle(
                            fontSize: 11.5,
                            color: tokens.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => app.openPreviewAsset(a),
                    icon: Icon(
                      LucideIcons.eye,
                      size: 15,
                      color: tokens.accentText,
                    ),
                  ),
                  if (canEdit) ...[
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _startEdit(a),
                      icon: Icon(
                        LucideIcons.pencil,
                        size: 15,
                        color: tokens.inkSecondary,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => app.deleteAsset(a.id),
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
