import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../constants/mock_data.dart';
import '../../../domain/models/academic_models.dart';
import '../../core/state/app_controller.dart';
import '../../core/widgets/app_header.dart';
import '../../core/widgets/motion_primitives.dart';
import '../../core/widgets/study_illustrations.dart';

class AssetsScreen extends StatefulWidget {
  const AssetsScreen({super.key});

  @override
  State<AssetsScreen> createState() => _AssetsScreenState();
}

class _AssetsScreenState extends State<AssetsScreen> {
  String _selectedCategory = 'All';
  String _selectedSubject = 'All';
  String _localQuery = '';
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _canDeleteAsset(AppController app, AssetItem asset) {
    if (app.role == UserRole.admin) return true;
    if (app.role == UserRole.crFaculty &&
        app.profile.roomId != null &&
        asset.roomId == app.profile.roomId) {
      return true;
    }
    return false;
  }

  IconData _iconForType(AssetFileType ft) {
    switch (ft) {
      case AssetFileType.zip:
        return LucideIcons.fileArchive;
      case AssetFileType.docx:
        return LucideIcons.fileSpreadsheet;
      case AssetFileType.ppt:
        return LucideIcons.presentation;
      case AssetFileType.video:
        return LucideIcons.film;
      case AssetFileType.image:
        return LucideIcons.image;
      case AssetFileType.pdf:
        return LucideIcons.fileText;
      case AssetFileType.file:
        return LucideIcons.file;
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;

    final folderMap =
        <String, ({int count, double mb, String code, String label})>{};
    for (final c in app.classSubjects) {
      folderMap[c.subject] = (
        count: 0,
        mb: 0,
        code: c.code,
        label: c.shortLabel,
      );
    }
    for (final a in app.assets) {
      final prev = folderMap[a.subject];
      folderMap[a.subject] = (
        count: (prev?.count ?? 0) + 1,
        mb: (prev?.mb ?? 0) + a.sizeMb,
        code: prev?.code ?? a.courseCode,
        label: prev?.label ?? a.subject,
      );
    }

    final combinedQuery = (_localQuery.trim().isNotEmpty
            ? _localQuery
            : app.searchQuery)
        .trim()
        .toLowerCase();

    final filtered = app.assets.where((a) {
      if (_selectedCategory != 'All' &&
          a.category.wireValue != _selectedCategory) {
        return false;
      }
      if (_selectedSubject != 'All' && a.subject != _selectedSubject) {
        return false;
      }
      if (combinedQuery.isNotEmpty) {
        final hay =
            '${a.title} ${a.subject} ${a.courseCode} ${a.category.wireValue} ${a.summary}'
                .toLowerCase();
        if (!hay.contains(combinedQuery)) return false;
      }
      return true;
    }).toList();

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          const AppHeader(title: 'Assets'),
          Expanded(
            child: RefreshIndicator(
              onRefresh: app.refreshRemoteData,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 114),
                children: [
                  // Pill Search Bar matching clean reference inputs
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _localQuery = v),
                    decoration: InputDecoration(
                      hintText: 'Search notes, PYQs, lab manuals...',
                      prefixIcon: Icon(
                        LucideIcons.search,
                        size: 16,
                        color: tokens.inkMuted,
                      ),
                      suffixIcon: _localQuery.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _localQuery = '');
                              },
                              icon: const Icon(LucideIcons.x, size: 15),
                            )
                          : null,
                      filled: true,
                      fillColor: tokens.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9999),
                        borderSide: BorderSide(color: tokens.surfaceBorder),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9999),
                        borderSide: BorderSide(color: tokens.surfaceBorder),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9999),
                        borderSide: BorderSide(
                          color: tokens.inkPrimary,
                          width: 1.2,
                        ),
                      ),
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Category Pills
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: assetCategories.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final cat = assetCategories[idx];
                        final active = _selectedCategory == cat;
                        return InkWell(
                          onTap: () => setState(() => _selectedCategory = cat),
                          borderRadius: BorderRadius.circular(9999),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: active ? tokens.accent : tokens.chipFill,
                              borderRadius: BorderRadius.circular(9999),
                              border: Border.all(
                                color: active
                                    ? tokens.accent
                                    : tokens.chipBorder,
                              ),
                            ),
                            child: Text(
                              cat,
                              style: app.fontStyle(
                                fontSize: 12.5,
                                fontWeight: active
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: active
                                    ? tokens.accentInk
                                    : tokens.inkBody,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Folders Header
                  Row(
                    children: [
                      Text(
                        'Folders',
                        style: app.fontStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: tokens.inkPrimary,
                          letterSpacing: -0.25,
                        ),
                      ),
                      const Spacer(),
                      if (_selectedSubject != 'All')
                        GestureDetector(
                          onTap: () => setState(() => _selectedSubject = 'All'),
                          child: Text(
                            'SHOW ALL',
                            style: app.fontStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: tokens.urgentStatus.text,
                              letterSpacing: 1.0,
                            ),
                          ),
                        )
                      else
                        Text(
                          '${folderMap.length} SUBJECTS',
                          style: app.fontStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: tokens.inkMuted,
                            letterSpacing: 1.0,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 112,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: folderMap.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 10),
                      itemBuilder: (_, idx) {
                        final entry = folderMap.entries.elementAt(idx);
                        final active = _selectedSubject == entry.key;
                        return InkWell(
                          onTap: () => setState(() {
                            _selectedSubject = active ? 'All' : entry.key;
                          }),
                          borderRadius: BorderRadius.circular(22),
                          child: Container(
                            width: 164,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: active ? tokens.accent : tokens.surface,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: active
                                    ? tokens.accent
                                    : tokens.surfaceBorder,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: active
                                            ? tokens.accentInk.withValues(
                                                alpha: 0.16,
                                              )
                                            : tokens.surfaceElevated,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        entry.value.code,
                                        style: app.fontStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: active
                                              ? tokens.accentInk
                                              : tokens.inkPrimary,
                                          mono: true,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    Icon(
                                      LucideIcons.folder,
                                      size: 16,
                                      color: active
                                          ? tokens.accentInk
                                          : tokens.inkMuted,
                                    ),
                                  ],
                                ),
                                Text(
                                  entry.value.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: app.fontStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: active
                                        ? tokens.accentInk
                                        : tokens.inkPrimary,
                                  ),
                                ),
                                Text(
                                  '${entry.value.count} files • ${entry.value.mb.toStringAsFixed(1)} MB',
                                  style: app.fontStyle(
                                    fontSize: 11,
                                    color: active
                                        ? tokens.accentInk.withValues(
                                            alpha: 0.78,
                                          )
                                        : tokens.inkMuted,
                                    tabularNums: true,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Text(
                        _selectedSubject == 'All'
                            ? 'Recent Uploads'
                            : '$_selectedSubject Files',
                        style: app.fontStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: tokens.inkPrimary,
                          letterSpacing: -0.25,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${filtered.length} ITEMS',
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
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: tokens.surface,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: tokens.surfaceBorder),
                      ),
                      child: Column(
                        children: [
                          const CartoonBooksBuddy(size: 84),
                          const SizedBox(height: 10),
                          Text(
                            _selectedCategory == 'All' &&
                                    _selectedSubject == 'All' &&
                                    combinedQuery.isEmpty
                                ? 'No assets'
                                : 'No matching assets',
                            style: app.fontStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: tokens.inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton(
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {
                                _selectedCategory = 'All';
                                _selectedSubject = 'All';
                                _localQuery = '';
                              });
                            },
                            child: const Text('Reset filters'),
                          ),
                        ],
                      ),
                    )
                  else
                    ...filtered.map((a) {
                      final canDel = _canDeleteAsset(app, a);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: MotionPressable(
                          pressedScale: 0.98,
                          child: InkWell(
                            onTap: () => app.openPreviewAsset(a),
                            borderRadius: BorderRadius.circular(24),
                          child: Container(
                            padding: const EdgeInsets.all(15),
                            decoration: BoxDecoration(
                              color: tokens.surface,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: tokens.surfaceBorder),
                            ),
                            child: Row(
                              children: [
                                // Rounded-square file icon tile (from Image 2)
                                Container(
                                  width: 50,
                                  height: 50,
                                  decoration: BoxDecoration(
                                    color: a.offlineCached
                                        ? tokens.completedStatus.bg
                                        : tokens.surfaceElevated,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  alignment: Alignment.center,
                                  child: Icon(
                                    _iconForType(a.fileType),
                                    size: 20,
                                    color: a.offlineCached
                                        ? tokens.completedStatus.text
                                        : tokens.inkPrimary,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          _Pill(
                                            text: a.courseCode,
                                            bg: tokens.surfaceElevated,
                                            fg: tokens.inkPrimary,
                                            app: app,
                                          ),
                                          _Pill(
                                            text: a.category.wireValue,
                                            bg: tokens.surfaceElevated,
                                            fg: tokens.inkSecondary,
                                            app: app,
                                          ),
                                          if (a.offlineCached)
                                            _Pill(
                                              text: 'Offline',
                                              bg: tokens.completedStatus.bg,
                                              fg: tokens.completedStatus.text,
                                              app: app,
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        a.title,
                                        style: app.fontStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                          color: tokens.inkPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${a.fileType.wireValue} • ${a.sizeLabel} • ${a.uploaderName}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: app.fontStyle(
                                          fontSize: 11,
                                          color: tokens.inkMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (canDel)
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 34,
                                      minHeight: 34,
                                    ),
                                    onPressed: () => app.deleteAsset(a.id),
                                    icon: Icon(
                                      LucideIcons.trash2,
                                      size: 15,
                                      color: tokens.urgentStatus.text,
                                    ),
                                  ),
                                const SizedBox(width: 4),
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: tokens.accent,
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: Icon(
                                    LucideIcons.arrowUpRight,
                                    size: 16,
                                    color: tokens.accentInk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.text,
    required this.bg,
    required this.fg,
    required this.app,
  });

  final String text;
  final Color bg;
  final Color fg;
  final AppController app;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(9999),
      ),
      child: Text(
        text,
        style: app.fontStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}
