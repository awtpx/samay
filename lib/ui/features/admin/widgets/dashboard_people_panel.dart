import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../../domain/models/academic_models.dart';
import '../../../core/state/app_controller.dart';

class DashboardPeoplePanel extends StatefulWidget {
  const DashboardPeoplePanel({
    super.key,
    required this.selectedRoomId,
    required this.onSelectRoom,
    required this.onFeedback,
  });

  final String selectedRoomId; // 'all' | 'unassigned' | roomId
  final ValueChanged<String> onSelectRoom;
  final void Function({required bool isError, required String text}) onFeedback;

  @override
  State<DashboardPeoplePanel> createState() => _DashboardPeoplePanelState();
}

class _DashboardPeoplePanelState extends State<DashboardPeoplePanel> {
  String _query = '';
  String _roleFilter = 'all'; // 'all' | 'cr_faculty' | 'student'
  String? _editingId;
  String? _movingId;
  String? _confirmDeleteId;

  final _nameCtrl = TextEditingController();
  final _rollCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  String? _editRoomId;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _rollCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  void _startEdit(RoomParticipant p) {
    setState(() {
      _editingId = p.id;
      _movingId = null;
      _confirmDeleteId = null;
      _nameCtrl.text = p.fullName;
      _rollCtrl.text = p.rollNumber;
      _emailCtrl.text = p.email;
      _passCtrl.clear();
      _editRoomId = p.roomId.isNotEmpty ? p.roomId : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;

    final scoped = app.participants.where((p) {
      if (widget.selectedRoomId == 'unassigned') return p.roomId.isEmpty;
      if (widget.selectedRoomId != 'all' && p.roomId != widget.selectedRoomId) {
        return false;
      }
      return true;
    }).toList();

    final crCount = scoped.where((p) => p.role == UserRole.crFaculty).length;
    final studentCount = scoped.where((p) => p.role == UserRole.student).length;

    final filtered = scoped.where((p) {
      if (_roleFilter == 'cr_faculty' && p.role != UserRole.crFaculty) {
        return false;
      }
      if (_roleFilter == 'student' && p.role != UserRole.student) {
        return false;
      }
      if (_query.trim().isNotEmpty) {
        final q = _query.trim().toLowerCase();
        final hay = '${p.fullName} ${p.rollNumber} ${p.email}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    return Container(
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
              Icon(LucideIcons.users, size: 17, color: tokens.accentText),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Manage CR & Users by Room',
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
            children: [
              ChoiceChip(
                label: Text('All Rooms (${app.participants.length})'),
                selected: widget.selectedRoomId == 'all',
                onSelected: (_) => widget.onSelectRoom('all'),
              ),
              ...app.rooms.map((r) {
                final count = app.participants
                    .where((p) => p.roomId == r.id)
                    .length;
                return ChoiceChip(
                  label: Text('${r.roomName} ($count)'),
                  selected: widget.selectedRoomId == r.id,
                  onSelected: (_) => widget.onSelectRoom(r.id),
                );
              }),
              ChoiceChip(
                label: const Text('Unassigned'),
                selected: widget.selectedRoomId == 'unassigned',
                onSelected: (_) => widget.onSelectRoom('unassigned'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              Chip(label: Text('Total: ${scoped.length}')),
              Chip(label: Text('CR: $crCount')),
              Chip(label: Text('Students: $studentCount')),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'Search name, roll, or email...',
              prefixIcon: const Icon(LucideIcons.search, size: 16),
              filled: true,
              fillColor: tokens.inputFill,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            children: [
              ChoiceChip(
                label: const Text('All Roles'),
                selected: _roleFilter == 'all',
                onSelected: (_) => setState(() => _roleFilter = 'all'),
              ),
              ChoiceChip(
                label: const Text('CR'),
                selected: _roleFilter == 'cr_faculty',
                onSelected: (_) => setState(() => _roleFilter = 'cr_faculty'),
              ),
              ChoiceChip(
                label: const Text('Students'),
                selected: _roleFilter == 'student',
                onSelected: (_) => setState(() => _roleFilter = 'student'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...filtered.map((p) {
            final isProtectedAdmin = p.role == UserRole.admin;
            final isEditing = _editingId == p.id;
            final isMoving = _movingId == p.id;
            final isConfirmDel = _confirmDeleteId == p.id;

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: tokens.inputFill,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: tokens.surfaceBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.fullName,
                              style: app.fontStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: tokens.inkPrimary,
                              ),
                            ),
                            Text(
                              '${p.rollNumber} • ${p.email}',
                              style: app.fontStyle(
                                fontSize: 11.5,
                                color: tokens.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.accentSoft,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          p.role.displayLabel.toUpperCase(),
                          style: app.fontStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: tokens.accentText,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (isProtectedAdmin)
                    Row(
                      children: [
                        Icon(
                          LucideIcons.shield,
                          size: 13,
                          color: tokens.inkMuted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Admin Protected',
                          style: app.fontStyle(
                            fontSize: 12,
                            color: tokens.inkMuted,
                          ),
                        ),
                      ],
                    )
                  else ...[
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () async {
                            final nextRole = p.role == UserRole.crFaculty
                                ? UserRole.student
                                : UserRole.crFaculty;
                            final err = await app.updateParticipantRole(
                              p.id,
                              nextRole,
                            );
                            widget.onFeedback(
                              isError: err != null,
                              text: err ?? 'Role updated to ${nextRole.displayLabel}',
                            );
                          },
                          icon: const Icon(LucideIcons.userCheck, size: 13),
                          label: Text(
                            p.role == UserRole.crFaculty
                                ? 'Set Student'
                                : 'Make CR',
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => setState(() {
                            _movingId = isMoving ? null : p.id;
                            _editingId = null;
                          }),
                          icon: const Icon(
                            LucideIcons.arrowRightLeft,
                            size: 13,
                          ),
                          label: Text(
                            p.roomId.isEmpty ? 'Assign Room' : 'Move Room',
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => isEditing
                              ? setState(() => _editingId = null)
                              : _startEdit(p),
                          icon: const Icon(LucideIcons.pencil, size: 13),
                          label: const Text('Edit'),
                        ),
                        if (!isConfirmDel)
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: tokens.urgentStatus.text,
                            ),
                            onPressed: () =>
                                setState(() => _confirmDeleteId = p.id),
                            icon: const Icon(LucideIcons.trash2, size: 13),
                            label: const Text('Delete'),
                          )
                        else ...[
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: tokens.urgentStatus.text,
                            ),
                            onPressed: () async {
                              final err = await app.removeParticipant(p.id);
                              setState(() => _confirmDeleteId = null);
                              widget.onFeedback(
                                isError: err != null,
                                text: err ?? 'User deleted',
                              );
                            },
                            child: const Text('Confirm Delete'),
                          ),
                          TextButton(
                            onPressed: () =>
                                setState(() => _confirmDeleteId = null),
                            child: const Text('Cancel'),
                          ),
                        ],
                      ],
                    ),
                    if (isMoving) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: app.rooms.map((r) {
                          return ActionChip(
                            label: Text(r.roomName),
                            onPressed: () async {
                              final err = await app.assignParticipantRoom(
                                p.id,
                                r.id,
                              );
                              setState(() => _movingId = null);
                              widget.onFeedback(
                                isError: err != null,
                                text: err ?? 'Assigned to ${r.roomName}',
                              );
                            },
                          );
                        }).toList(),
                      ),
                    ],
                    if (isEditing) ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(labelText: 'Full Name'),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _rollCtrl,
                        decoration: const InputDecoration(labelText: 'Reg No'),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _emailCtrl,
                        decoration: const InputDecoration(labelText: 'Email'),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _passCtrl,
                        decoration: const InputDecoration(
                          labelText: 'New Password (optional)',
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          FilledButton(
                            onPressed: () async {
                              final err = await app.updateParticipantDetails(
                                p.id,
                                fullName: _nameCtrl.text,
                                rollNumber: _rollCtrl.text,
                                email: _emailCtrl.text,
                                password: _passCtrl.text,
                                roomId: _editRoomId,
                                role: p.role,
                              );
                              if (err == null) {
                                setState(() => _editingId = null);
                              }
                              widget.onFeedback(
                                isError: err != null,
                                text: err ?? 'User details updated',
                              );
                            },
                            child: const Text('Save'),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: () => setState(() => _editingId = null),
                            child: const Text('Cancel'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
