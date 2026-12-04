import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../utils/time_utils.dart';
import '../state/app_controller.dart';

class DueDateTimePicker extends StatefulWidget {
  const DueDateTimePicker({
    super.key,
    required this.valueMs,
    required this.onChangeMs,
    this.label,
  });

  final int valueMs;
  final ValueChanged<int> onChangeMs;
  final String? label;

  @override
  State<DueDateTimePicker> createState() => _DueDateTimePickerState();
}

class _DueDateTimePickerState extends State<DueDateTimePicker> {
  late DateTime _viewMonth;
  late int _nowMs;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    final selected = DateTime.fromMillisecondsSinceEpoch(widget.valueMs);
    _viewMonth = DateTime(selected.year, selected.month, 1);
    _nowMs = DateTime.now().millisecondsSinceEpoch;
    _ticker = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) {
        setState(() => _nowMs = DateTime.now().millisecondsSinceEpoch);
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _updateSelected(DateTime next) {
    widget.onChangeMs(next.millisecondsSinceEpoch);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final selected = DateTime.fromMillisecondsSinceEpoch(widget.valueMs);
    final isPast = widget.valueMs <= _nowMs;
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);

    final daysInMonth = DateTime(_viewMonth.year, _viewMonth.month + 1, 0).day;
    final firstWeekday = _viewMonth.weekday % 7; // Sunday = 0

    final isPm = selected.hour >= 12;
    final hour12 = selected.hour % 12 == 0 ? 12 : selected.hour % 12;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tokens.inputFill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isPast ? tokens.urgentStatus.border : tokens.surfaceBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.label != null) ...[
            Text(
              widget.label!,
              style: app.fontStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: tokens.inkSecondary,
              ),
            ),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              Icon(
                LucideIcons.calendarDays,
                size: 16,
                color: tokens.accentText,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  DateFormat('EEE, d MMM yyyy • h:mm a').format(selected),
                  style: app.fontStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: tokens.inkPrimary,
                    tabularNums: true,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isPast ? tokens.urgentStatus.bg : tokens.accentSoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  formatRemainingDetailed(widget.valueMs, _nowMs),
                  style: app.fontStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isPast
                        ? tokens.urgentStatus.text
                        : tokens.accentText,
                    tabularNums: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Month Nav
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() {
                  _viewMonth = DateTime(
                    _viewMonth.year,
                    _viewMonth.month - 1,
                    1,
                  );
                }),
                icon: Icon(
                  LucideIcons.chevronLeft,
                  size: 18,
                  color: tokens.inkSecondary,
                ),
              ),
              Text(
                DateFormat('MMMM yyyy').format(_viewMonth),
                style: app.fontStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: tokens.inkPrimary,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() {
                  _viewMonth = DateTime(
                    _viewMonth.year,
                    _viewMonth.month + 1,
                    1,
                  );
                }),
                icon: Icon(
                  LucideIcons.chevronRight,
                  size: 18,
                  color: tokens.inkSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: const ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa']
                .map(
                  (d) => Expanded(
                    child: Center(
                      child: Text(
                        d,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF888888),
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 6),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              childAspectRatio: 1.15,
            ),
            itemCount: firstWeekday + daysInMonth,
            itemBuilder: (_, index) {
              if (index < firstWeekday) return const SizedBox.shrink();
              final dayNum = index - firstWeekday + 1;
              final cellDate = DateTime(
                _viewMonth.year,
                _viewMonth.month,
                dayNum,
              );
              final disabled = cellDate.isBefore(todayDate);
              final isToday = cellDate == todayDate;
              final isSelected =
                  selected.year == cellDate.year &&
                  selected.month == cellDate.month &&
                  selected.day == cellDate.day;

              return InkWell(
                onTap: disabled
                    ? null
                    : () => _updateSelected(
                        DateTime(
                          cellDate.year,
                          cellDate.month,
                          cellDate.day,
                          selected.hour,
                          selected.minute,
                        ),
                      ),
                borderRadius: BorderRadius.circular(8),
                child: Opacity(
                  opacity: disabled ? 0.28 : 1.0,
                  child: Container(
                    decoration: BoxDecoration(
                      color: isSelected
                          ? tokens.accent
                          : isToday
                          ? tokens.accentSoft
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      border: isToday && !isSelected
                          ? Border.all(color: tokens.accentBorder)
                          : null,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '$dayNum',
                      style: app.fontStyle(
                        fontSize: 12.5,
                        fontWeight: isSelected || isToday
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: isSelected
                            ? tokens.accentInk
                            : tokens.inkPrimary,
                        tabularNums: true,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: tokens.surfaceBorder),
          const SizedBox(height: 10),
          // Time Controls
          Row(
            children: [
              Icon(LucideIcons.clock, size: 15, color: tokens.accentText),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Time',
                  style: app.fontStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: tokens.inkSecondary,
                  ),
                ),
              ),
              _StepperBox(
                label: hour12.toString().padLeft(2, '0'),
                onMinus: () {
                  final nextHour = (selected.hour - 1 + 24) % 24;
                  _updateSelected(
                    DateTime(
                      selected.year,
                      selected.month,
                      selected.day,
                      nextHour,
                      selected.minute,
                    ),
                  );
                },
                onPlus: () {
                  final nextHour = (selected.hour + 1) % 24;
                  _updateSelected(
                    DateTime(
                      selected.year,
                      selected.month,
                      selected.day,
                      nextHour,
                      selected.minute,
                    ),
                  );
                },
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  ':',
                  style: app.fontStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: tokens.inkPrimary,
                  ),
                ),
              ),
              _StepperBox(
                label: selected.minute.toString().padLeft(2, '0'),
                onMinus: () {
                  final nextMin = (selected.minute - 5 + 60) % 60;
                  _updateSelected(
                    DateTime(
                      selected.year,
                      selected.month,
                      selected.day,
                      selected.hour,
                      nextMin,
                    ),
                  );
                },
                onPlus: () {
                  final nextMin = (selected.minute + 5) % 60;
                  _updateSelected(
                    DateTime(
                      selected.year,
                      selected.month,
                      selected.day,
                      selected.hour,
                      nextMin,
                    ),
                  );
                },
              ),
              const SizedBox(width: 6),
              InkWell(
                onTap: () {
                  final toggledHour = isPm
                      ? selected.hour - 12
                      : selected.hour + 12;
                  _updateSelected(
                    DateTime(
                      selected.year,
                      selected.month,
                      selected.day,
                      toggledHour,
                      selected.minute,
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.accentSoft,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: tokens.accentBorder),
                  ),
                  child: Text(
                    isPm ? 'PM' : 'AM',
                    style: app.fontStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: tokens.accentText,
                    ),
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
              (label: '9:00 AM', h: 9, m: 0),
              (label: '1:00 PM', h: 13, m: 0),
              (label: '5:00 PM', h: 17, m: 0),
              (label: '11:59 PM', h: 23, m: 59),
            ].map((p) {
              final active = selected.hour == p.h && selected.minute == p.m;
              return InkWell(
                onTap: () => _updateSelected(
                  DateTime(
                    selected.year,
                    selected.month,
                    selected.day,
                    p.h,
                    p.m,
                  ),
                ),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: active ? tokens.accent : tokens.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: active ? tokens.accent : tokens.surfaceBorder,
                    ),
                  ),
                  child: Text(
                    p.label,
                    style: app.fontStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: active ? tokens.accentInk : tokens.inkSecondary,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _StepperBox extends StatelessWidget {
  const _StepperBox({
    required this.label,
    required this.onMinus,
    required this.onPlus,
  });

  final String label;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    return Container(
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: tokens.surfaceBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: onMinus,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Icon(
                LucideIcons.minus,
                size: 13,
                color: tokens.inkSecondary,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              label,
              style: app.fontStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: tokens.inkPrimary,
                tabularNums: true,
              ),
            ),
          ),
          InkWell(
            onTap: onPlus,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Icon(
                LucideIcons.plus,
                size: 13,
                color: tokens.inkSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
