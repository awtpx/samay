import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../utils/time_utils.dart';
import '../state/app_controller.dart';

class ClockTimePickerModal extends StatefulWidget {
  const ClockTimePickerModal({
    super.key,
    required this.title,
    this.subtitle,
    required this.valueHHMM,
    this.presets = const ['22:00', '23:00', '00:00', '06:00', '07:00'],
  });

  final String title;
  final String? subtitle;
  final String valueHHMM;
  final List<String> presets;

  static Future<String?> show(
    BuildContext context, {
    required String title,
    String? subtitle,
    required String valueHHMM,
    List<String> presets = const ['22:00', '23:00', '00:00', '06:00', '07:00'],
  }) {
    return showDialog<String>(
      context: context,
      barrierColor: const Color(0x940F172A),
      builder: (_) => ClockTimePickerModal(
        title: title,
        subtitle: subtitle,
        valueHHMM: valueHHMM,
        presets: presets,
      ),
    );
  }

  @override
  State<ClockTimePickerModal> createState() => _ClockTimePickerModalState();
}

class _ClockTimePickerModalState extends State<ClockTimePickerModal> {
  late int _hour;
  late int _minute;

  @override
  void initState() {
    super.initState();
    final parts = widget.valueHHMM.split(':');
    _hour = (int.tryParse(parts.firstOrNull ?? '') ?? 23).clamp(0, 23);
    _minute = (int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0).clamp(
      0,
      59,
    );
  }

  String get _currentHHMM =>
      '${_hour.toString().padLeft(2, '0')}:${_minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final isPm = _hour >= 12;

    return Dialog(
      backgroundColor: tokens.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: tokens.surfaceBorder),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: tokens.accentSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      LucideIcons.clock,
                      size: 18,
                      color: tokens.accentText,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          style: app.fontStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: tokens.inkPrimary,
                          ),
                        ),
                        if (widget.subtitle != null)
                          Text(
                            widget.subtitle!,
                            style: app.fontStyle(
                              fontSize: 12,
                              color: tokens.inkSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(
                      LucideIcons.x,
                      size: 18,
                      color: tokens.inkMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: tokens.inputFill,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: tokens.surfaceBorder),
                ),
                alignment: Alignment.center,
                child: Text(
                  formatHHMM12h(_currentHHMM),
                  style: app.fontStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: tokens.accentText,
                    tabularNums: true,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _TimeAdjustColumn(
                    label: 'Hour',
                    value: (_hour % 12 == 0 ? 12 : _hour % 12)
                        .toString()
                        .padLeft(2, '0'),
                    onPlus: () => setState(() => _hour = (_hour + 1) % 24),
                    onMinus: () =>
                        setState(() => _hour = (_hour - 1 + 24) % 24),
                  ),
                  const SizedBox(width: 14),
                  _TimeAdjustColumn(
                    label: 'Min',
                    value: _minute.toString().padLeft(2, '0'),
                    onPlus: () =>
                        setState(() => _minute = (_minute + 5) % 60),
                    onMinus: () =>
                        setState(() => _minute = (_minute - 5 + 60) % 60),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    children: [
                      _AmPmButton(
                        label: 'AM',
                        active: !isPm,
                        onTap: () => setState(() {
                          if (_hour >= 12) _hour -= 12;
                        }),
                      ),
                      const SizedBox(height: 6),
                      _AmPmButton(
                        label: 'PM',
                        active: isPm,
                        onTap: () => setState(() {
                          if (_hour < 12) _hour += 12;
                        }),
                      ),
                    ],
                  ),
                ],
              ),
              if (widget.presets.isNotEmpty) ...[
                const SizedBox(height: 14),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: widget.presets.map((p) {
                    final active = p == _currentHHMM;
                    return InkWell(
                      onTap: () {
                        final parts = p.split(':');
                        setState(() {
                          _hour = int.tryParse(parts[0]) ?? 0;
                          _minute = int.tryParse(parts[1]) ?? 0;
                        });
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: active ? tokens.accent : tokens.chipFill,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: active
                                ? tokens.accent
                                : tokens.chipBorder,
                          ),
                        ),
                        child: Text(
                          formatHHMM12h(p),
                          style: app.fontStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: active
                                ? tokens.accentInk
                                : tokens.inkSecondary,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      'Cancel',
                      style: app.fontStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: tokens.inkSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: tokens.accent,
                      foregroundColor: tokens.accentInk,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(_currentHHMM),
                    child: Text(
                      'Save Time',
                      style: app.fontStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: tokens.accentInk,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimeAdjustColumn extends StatelessWidget {
  const _TimeAdjustColumn({
    required this.label,
    required this.value,
    required this.onPlus,
    required this.onMinus,
  });

  final String label;
  final String value;
  final VoidCallback onPlus;
  final VoidCallback onMinus;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    return Column(
      children: [
        Text(
          label,
          style: app.fontStyle(fontSize: 11, color: tokens.inkMuted),
        ),
        const SizedBox(height: 4),
        IconButton.outlined(
          onPressed: onPlus,
          icon: const Icon(LucideIcons.plus, size: 15),
        ),
        Text(
          value,
          style: app.fontStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: tokens.inkPrimary,
            tabularNums: true,
          ),
        ),
        IconButton.outlined(
          onPressed: onMinus,
          icon: const Icon(LucideIcons.minus, size: 15),
        ),
      ],
    );
  }
}

class _AmPmButton extends StatelessWidget {
  const _AmPmButton({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active ? tokens.accent : tokens.chipFill,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active ? tokens.accent : tokens.chipBorder,
          ),
        ),
        child: Text(
          label,
          style: app.fontStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: active ? tokens.accentInk : tokens.inkSecondary,
          ),
        ),
      ),
    );
  }
}
