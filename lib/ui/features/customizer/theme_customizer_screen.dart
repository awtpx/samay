import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/state/app_controller.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/atom_background.dart';
import '../../core/widgets/samay_logo.dart';

class ThemeCustomizerScreen extends StatefulWidget {
  const ThemeCustomizerScreen({super.key});

  @override
  State<ThemeCustomizerScreen> createState() => _ThemeCustomizerScreenState();
}

class _ThemeCustomizerScreenState extends State<ThemeCustomizerScreen> {
  String _target = 'primary'; // 'primary' | 'background'
  late AppThemeMode _editingMode;
  late String _primaryHex;
  late String _bgHex;
  late ({double h, double s, double v}) _primaryHsv;
  late ({double h, double s, double v}) _bgHsv;
  final _hexCtrl = TextEditingController();

  static const List<String> _lightPrimaryPresets = [
    '#0070F3',
    '#141414',
    '#3291FF',
    '#276B45',
    '#B35339',
    '#7928CA',
    '#E11D48',
    '#F5A623',
  ];

  static const List<String> _darkPrimaryPresets = [
    '#FFFFFF',
    '#0070F3',
    '#9B8CFF',
    '#7AB8FF',
    '#6EE7B7',
    '#FBBF24',
    '#F87171',
    '#E11D48',
  ];

  static const List<String> _lightBgPresets = [
    '#FFFFFF',
    '#FAFAFA',
    '#F6F4EE',
    '#F1F5F9',
    '#EFF6FF',
  ];

  static const List<String> _darkBgPresets = [
    '#000000',
    '#0A0B0F',
    '#0D111A',
    '#111319',
    '#090D16',
  ];

  @override
  void initState() {
    super.initState();
    final app = context.read<AppController>();
    _editingMode = app.themeMode;
    _loadCurrentPalette(app, mode: _editingMode);
  }

  @override
  void dispose() {
    _hexCtrl.dispose();
    super.dispose();
  }

  void _loadCurrentPalette(
    AppController app, {
    AppThemeMode? mode,
    bool notify = false,
  }) {
    final targetMode = mode ?? _editingMode;
    final base = targetMode == AppThemeMode.dark
        ? darkThemeTokens
        : lightThemeTokens;
    final custom = app.customThemes[targetMode];
    final pHex =
        normalizeHexColor(custom?.primary) ?? colorToHex(base.accent);
    final bHex =
        normalizeHexColor(custom?.background) ?? colorToHex(base.canvas);
    void assign() {
      _editingMode = targetMode;
      _primaryHex = pHex;
      _bgHex = bHex;
      _primaryHsv = hexToHsv(pHex);
      _bgHsv = hexToHsv(bHex);
      _syncHexInput();
    }

    if (notify) {
      setState(assign);
    } else {
      assign();
    }
  }

  void _syncHexInput() {
    _hexCtrl.text = _target == 'primary' ? _primaryHex : _bgHex;
  }

  void _applyHex(String hex, {bool updateHsv = true}) {
    final norm = normalizeHexColor(hex);
    if (norm == null) return;
    setState(() {
      if (_target == 'primary') {
        _primaryHex = norm;
        if (updateHsv) _primaryHsv = hexToHsv(norm);
      } else {
        _bgHex = norm;
        if (updateHsv) _bgHsv = hexToHsv(norm);
      }
    });
  }

  void _onSatValChanged(double s, double v) {
    final current = _target == 'primary' ? _primaryHsv : _bgHsv;
    final nextHsv = (h: current.h, s: s.clamp(0.0, 1.0), v: v.clamp(0.0, 1.0));
    final nextHex = hsvToHex(nextHsv.h, nextHsv.s, nextHsv.v);
    setState(() {
      if (_target == 'primary') {
        _primaryHsv = nextHsv;
        _primaryHex = nextHex;
      } else {
        _bgHsv = nextHsv;
        _bgHex = nextHex;
      }
      _hexCtrl.text = nextHex;
    });
  }

  void _onHueChanged(double h) {
    final current = _target == 'primary' ? _primaryHsv : _bgHsv;
    var nextS = current.s;
    var nextV = current.v;

    // Ensure dragging Hue on monochrome defaults (#141414 / #FFFFFF / #000000)
    // immediately produces a visible chromatic shift instead of staying grey.
    if (_target == 'primary') {
      if (nextS < 0.15) nextS = 0.78;
      if (nextV < 0.22) nextV = 0.88;
    } else if (_editingMode == AppThemeMode.dark) {
      if (nextS < 0.12) nextS = 0.35;
      if (nextV < 0.06 || nextV > 0.30) nextV = 0.12;
    } else {
      if (nextS < 0.08) nextS = 0.14;
      if (nextV < 0.82) nextV = 0.96;
    }

    final nextHsv = (h: h.clamp(0.0, 360.0), s: nextS, v: nextV);
    final nextHex = hsvToHex(nextHsv.h, nextHsv.s, nextHsv.v);
    setState(() {
      if (_target == 'primary') {
        _primaryHsv = nextHsv;
        _primaryHex = nextHex;
      } else {
        _bgHsv = nextHsv;
        _bgHex = nextHex;
      }
      _hexCtrl.text = nextHex;
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final editingMode = _editingMode;
    final editingDark = editingMode == AppThemeMode.dark;

    final previewTokens = buildThemeTokens(
      editingMode,
      CustomThemePalette(primary: _primaryHex, background: _bgHex),
    );
    final activeHex = _target == 'primary' ? _primaryHex : _bgHex;
    final hsv = _target == 'primary' ? _primaryHsv : _bgHsv;

    return Scaffold(
      backgroundColor: tokens.canvas,
      body: Stack(
        children: [
          const AtomBackground(),
          SafeArea(
            child: Column(
              children: [
                _TopHeader(
                  title: 'Theme & Colors',
                  onBack: () {
                    final router = GoRouter.maybeOf(context);
                    if (router != null) {
                      router.canPop() ? router.pop() : router.go('/');
                    } else {
                      Navigator.maybeOf(context)?.maybePop();
                    }
                  },
                  app: app,
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(18),
                    children: [
                      // Dark / Light Mode Segmented Toggle
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: tokens.surfaceElevated,
                          borderRadius: BorderRadius.circular(9999),
                          border: Border.all(color: tokens.surfaceBorder),
                        ),
                        child: Row(
                          children: [
                            for (final mode in const [
                              AppThemeMode.dark,
                              AppThemeMode.light,
                            ])
                              Expanded(
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(9999),
                                  onTap: () => _loadCurrentPalette(
                                    app,
                                    mode: mode,
                                    notify: true,
                                  ),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: editingMode == mode
                                          ? tokens.accent
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(9999),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          mode == AppThemeMode.dark
                                              ? LucideIcons.moon
                                              : LucideIcons.sun,
                                          size: 14,
                                          color: editingMode == mode
                                              ? tokens.accentInk
                                              : tokens.inkSecondary,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          mode == AppThemeMode.dark
                                              ? 'OLED Dark'
                                              : 'Light',
                                          style: app.fontStyle(
                                            fontSize: 12.5,
                                            fontWeight: editingMode == mode
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: editingMode == mode
                                                ? tokens.accentInk
                                                : tokens.inkSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      // Live Interactive Preview
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: previewTokens.canvas,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: previewTokens.surfaceBorder,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                SamayLogo(
                                  size: 26,
                                  overrideTokens: previewTokens,
                                  overrideMode: editingMode,
                                  hasCustomColor: true,
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: previewTokens.accentSoft,
                                    borderRadius: BorderRadius.circular(9999),
                                  ),
                                  child: Text(
                                    'LIVE PREVIEW',
                                    style: app.fontStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: previewTokens.accentText,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: previewTokens.chipFill,
                                    borderRadius: BorderRadius.circular(9999),
                                    border: Border.all(
                                      color: previewTokens.chipBorder,
                                    ),
                                  ),
                                  child: Text(
                                    'Student',
                                    style: app.fontStyle(
                                      fontSize: 11,
                                      color: previewTokens.inkSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(15),
                              decoration: BoxDecoration(
                                color: previewTokens.heroBg,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: previewTokens.heroBorder,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          "TODAY'S FOCUS • CS301",
                                          style: app.fontStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: previewTokens.heroSubtext,
                                            letterSpacing: 0.9,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Network Lab Submission',
                                          style: app.fontStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w700,
                                            color: previewTokens.heroText,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: previewTokens.accent,
                                      borderRadius: BorderRadius.circular(9999),
                                    ),
                                    child: Text(
                                      'Done',
                                      style: app.fontStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: previewTokens.accentInk,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: previewTokens.surface,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: previewTokens.surfaceBorder,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Sample Task Card',
                                      style: app.fontStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: previewTokens.inkPrimary,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    'Action',
                                    style: app.fontStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: previewTokens.accentText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Target selector pills
                      Row(
                        children: [
                          Expanded(
                            child: _TargetPillButton(
                              label: 'Primary Color',
                              hex: _primaryHex,
                              selected: _target == 'primary',
                              onTap: () {
                                setState(() {
                                  _target = 'primary';
                                  _syncHexInput();
                                });
                              },
                              app: app,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _TargetPillButton(
                              label: 'Background',
                              hex: _bgHex,
                              selected: _target == 'background',
                              onTap: () {
                                setState(() {
                                  _target = 'background';
                                  _syncHexInput();
                                });
                              },
                              app: app,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      // 2D Saturation-Brightness Picker
                      _SatValPicker(
                        hue: hsv.h,
                        saturation: hsv.s,
                        value: hsv.v,
                        onChange: _onSatValChanged,
                      ),
                      const SizedBox(height: 12),
                      // Hue Slider
                      _HueSlider(
                        hue: hsv.h,
                        onChange: _onHueChanged,
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _hexCtrl,
                        textCapitalization: TextCapitalization.characters,
                        onChanged: (v) => _applyHex(v, updateHsv: true),
                        decoration: InputDecoration(
                          labelText: 'Hex Color Code',
                          prefixIcon: Padding(
                            padding: const EdgeInsets.all(11),
                            child: Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                color: parseHexColor(activeHex),
                                shape: BoxShape.circle,
                                border: Border.all(color: tokens.surfaceBorder),
                              ),
                            ),
                          ),
                          filled: true,
                          fillColor: tokens.surface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(color: tokens.surfaceBorder),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(color: tokens.surfaceBorder),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: (_target == 'primary'
                                ? (editingDark
                                    ? _darkPrimaryPresets
                                    : _lightPrimaryPresets)
                                : (editingDark
                                    ? _darkBgPresets
                                    : _lightBgPresets))
                            .map((hex) {
                              final c = parseHexColor(hex);
                              final selected =
                                  normalizeHexColor(hex) ==
                                  normalizeHexColor(activeHex);
                              return GestureDetector(
                                onTap: () {
                                  _applyHex(hex, updateHsv: true);
                                  _hexCtrl.text = hex;
                                },
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: c,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: selected
                                          ? tokens.inkPrimary
                                          : tokens.surfaceBorder,
                                      width: selected ? 2.5 : 1,
                                    ),
                                  ),
                                ),
                              );
                            })
                            .toList(),
                      ),
                      const SizedBox(height: 22),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(54),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 16,
                                ),
                                shape: const StadiumBorder(),
                              ),
                              onPressed: () async {
                                await app.resetCustomTheme(editingMode);
                                _loadCurrentPalette(app, notify: true);
                                app.showToast('Theme reset to default');
                              },
                              child: const Text('Reset'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: previewTokens.accent,
                                foregroundColor: previewTokens.accentInk,
                                minimumSize: const Size.fromHeight(54),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 22,
                                  vertical: 16,
                                ),
                                shape: const StadiumBorder(),
                              ),
                              onPressed: () async {
                                await app.setThemeMode(editingMode);
                                await app.saveCustomTheme(
                                  editingMode,
                                  CustomThemePalette(
                                    primary: _primaryHex,
                                    background: _bgHex,
                                  ),
                                );
                                app.showToast('Theme saved & applied');
                                if (context.mounted) {
                                  final router = GoRouter.maybeOf(context);
                                  if (router != null) {
                                    router.canPop()
                                        ? router.pop()
                                        : router.go('/');
                                  } else {
                                    Navigator.maybeOf(context)?.maybePop();
                                  }
                                }
                              },
                              child: const Text('Save & Apply'),
                            ),
                          ),
                        ],
                      ),
                    ],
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

class _TargetPillButton extends StatelessWidget {
  const _TargetPillButton({
    required this.label,
    required this.hex,
    required this.selected,
    required this.onTap,
    required this.app,
  });

  final String label;
  final String hex;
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? tokens.accent : tokens.surface,
          borderRadius: BorderRadius.circular(9999),
          border: Border.all(
            color: selected ? tokens.accent : tokens.surfaceBorder,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: parseHexColor(hex),
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? tokens.accentInk : tokens.surfaceBorder,
                ),
              ),
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: app.fontStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected ? tokens.accentInk : tokens.inkPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopHeader extends StatelessWidget {
  const _TopHeader({
    required this.title,
    required this.onBack,
    required this.app,
  });

  final String title;
  final VoidCallback onBack;
  final AppController app;

  @override
  Widget build(BuildContext context) {
    final tokens = app.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
      child: Row(
        children: [
          InkWell(
            onTap: onBack,
            borderRadius: BorderRadius.circular(9999),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: tokens.surface,
                shape: BoxShape.circle,
                border: Border.all(color: tokens.surfaceBorder),
              ),
              alignment: Alignment.center,
              child: Icon(
                LucideIcons.arrowLeft,
                size: 18,
                color: tokens.inkPrimary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: app.fontStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: tokens.inkPrimary,
              ),
            ),
          ),
          const SizedBox(width: 40),
        ],
      ),
    );
  }
}

class _SatValPicker extends StatelessWidget {
  const _SatValPicker({
    required this.hue,
    required this.saturation,
    required this.value,
    required this.onChange,
  });

  final double hue;
  final double saturation;
  final double value;
  final void Function(double s, double v) onChange;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) {
        final width = constraints.maxWidth;
        const height = 160.0;
        final hueColor = HSVColor.fromAHSV(1, hue, 1, 1).toColor();

        void handle(Offset localPos) {
          final s = (localPos.dx / width).clamp(0.0, 1.0);
          final v = (1.0 - localPos.dy / height).clamp(0.0, 1.0);
          onChange(s, v);
        }

        return GestureDetector(
          onPanDown: (d) => handle(d.localPosition),
          onPanUpdate: (d) => handle(d.localPosition),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              width: width,
              height: height,
              child: Stack(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [Colors.white, hueColor]),
                    ),
                  ),
                  Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Colors.black],
                      ),
                    ),
                  ),
                  Positioned(
                    left: (saturation * width - 10).clamp(0, width - 20),
                    top: ((1 - value) * height - 10).clamp(0, height - 20),
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2.5),
                        boxShadow: const [
                          BoxShadow(color: Colors.black38, blurRadius: 4),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HueSlider extends StatelessWidget {
  const _HueSlider({required this.hue, required this.onChange});

  final double hue;
  final ValueChanged<double> onChange;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) {
        final width = constraints.maxWidth;
        const height = 28.0;
        void handle(Offset localPos) {
          final next = ((localPos.dx / width).clamp(0.0, 1.0)) * 360.0;
          onChange(next);
        }

        return GestureDetector(
          onPanDown: (d) => handle(d.localPosition),
          onPanUpdate: (d) => handle(d.localPosition),
          child: SizedBox(
            width: width,
            height: height,
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                Container(
                  height: 16,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(9999),
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFFFF0000),
                        Color(0xFFFFFF00),
                        Color(0xFF00FF00),
                        Color(0xFF00FFFF),
                        Color(0xFF0000FF),
                        Color(0xFFFF00FF),
                        Color(0xFFFF0000),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: ((hue / 360.0) * width - 11).clamp(0, width - 22),
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: HSVColor.fromAHSV(1, hue, 1, 1).toColor(),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2.5),
                      boxShadow: const [
                        BoxShadow(color: Colors.black38, blurRadius: 4),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
