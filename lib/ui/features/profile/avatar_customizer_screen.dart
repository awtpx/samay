import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../domain/models/avatar_models.dart';
import '../../core/state/app_controller.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/atom_background.dart';
import '../../core/widgets/samay_avatar_widget.dart';

enum _CustomizerTab {
  gender('Gender', LucideIcons.userRound),
  skin('Skin', LucideIcons.sun),
  hair('Hair', LucideIcons.sparkles),
  face('Face', LucideIcons.smile),
  beard('Beard', LucideIcons.scissors),
  shirt('T-Shirt', LucideIcons.shirt),
  gear('Gear', LucideIcons.glasses),
  backdrop('Backdrop', LucideIcons.image);

  const _CustomizerTab(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Local dark OLED tokens used only when [AvatarCustomizerScreen] is embedded
/// inside the dark Stitch `/register` onboarding step.
const AppThemeTokens _avatarDarkTokens = AppThemeTokens(
  mode: AppThemeMode.light,
  canvas: Color(0xFF000000),
  surface: Color(0xFF0A0B0F),
  surfaceElevated: Color(0xFF111319),
  surfaceBorder: Color(0x1AFFFFFF),
  chipFill: Color(0xFF111319),
  chipBorder: Color(0x1AFFFFFF),
  inputFill: Color(0xFF111319),
  inkPrimary: Color(0xFFFFFFFF),
  inkBody: Color(0xFFF5F5F7),
  inkSecondary: Color(0xFFA1A1AA),
  inkMuted: Color(0xFF71717A),
  accent: Color(0xFFFFFFFF),
  accentInk: Color(0xFF000000),
  accentText: Color(0xFFFFFFFF),
  accentSoft: Color(0x1FFFFFFF),
  accentBorder: Color(0x40FFFFFF),
  heroBg: Color(0xFF111319),
  heroText: Color(0xFFFFFFFF),
  heroSubtext: Color(0xFFA1A1AA),
  heroBorder: Color(0x1AFFFFFF),
  heroChipBg: Color(0x1FFFFFFF),
  tabBarBg: Color(0xE00A0B0F),
  tabBarBorder: Color(0x14FFFFFF),
  overlayBackdrop: Color(0xB3000000),
  divider: Color(0x14FFFFFF),
  completedStatus: SemanticStatusToken(
    text: Color(0xFF6EE7B7),
    bg: Color(0x146EE7B7),
    border: Color(0x386EE7B7),
  ),
  dueSoonStatus: SemanticStatusToken(
    text: Color(0xFFFBBF24),
    bg: Color(0x14FBBF24),
    border: Color(0x38FBBF24),
  ),
  urgentStatus: SemanticStatusToken(
    text: Color(0xFFF87171),
    bg: Color(0x14F87171),
    border: Color(0x40F87171),
  ),
);

class _AvatarEditorTokens extends InheritedWidget {
  const _AvatarEditorTokens({required this.tokens, required super.child});

  final AppThemeTokens tokens;

  static AppThemeTokens of(BuildContext context, AppThemeTokens fallback) {
    return context
            .dependOnInheritedWidgetOfExactType<_AvatarEditorTokens>()
            ?.tokens ??
        fallback;
  }

  @override
  bool updateShouldNotify(_AvatarEditorTokens oldWidget) =>
      oldWidget.tokens != tokens;
}

class AvatarCustomizerScreen extends StatefulWidget {
  const AvatarCustomizerScreen({
    super.key,
    this.embedded = false,
    this.darkChrome = false,
    this.showInlineActions = true,
    this.initialConfig,
    this.displayName,
    this.confirmLabel,
    this.busy = false,
    this.onConfigChanged,
    this.onConfirm,
    this.onSkip,
  });

  /// When true, renders as a non-Scaffold, non-nested-scroll editor body
  /// suitable for embedding directly inside `/register` Step 3.
  final bool embedded;

  /// Applies local OLED dark styling (used in `/register` without altering
  /// Samay's global light-mode `app_tokens.dart`).
  final bool darkChrome;

  /// When false (used with a pinned footer inside `/register` Step 3), hides
  /// the duplicate bottom `Create Account` / `Skip` buttons below the options
  /// grid so the parent owns the always-visible bottom bar.
  final bool showInlineActions;

  /// Optional initial avatar config (defaults to `app.profile.avatar`).
  final AvatarConfig? initialConfig;

  /// Optional preview display name (used before the user profile exists).
  final String? displayName;

  /// Custom primary button label for embedded onboarding mode.
  final String? confirmLabel;

  /// Disables actions and displays a spinner on the primary button.
  final bool busy;

  /// Fired whenever the user updates their draft avatar (edits, undo, redo,
  /// randomize, preset, reset).
  final ValueChanged<AvatarConfig>? onConfigChanged;

  /// Called instead of saving immediately to Supabase when embedded.
  final ValueChanged<AvatarConfig>? onConfirm;

  /// Optional secondary skip action rendered below the confirm button.
  final VoidCallback? onSkip;

  @override
  State<AvatarCustomizerScreen> createState() => _AvatarCustomizerScreenState();
}

class _AvatarCustomizerScreenState extends State<AvatarCustomizerScreen> {
  static const int _maxHistory = 30;
  static const int _maxSavedSlots = 3;

  late AvatarConfig _initial;
  late AvatarConfig _draft;
  final List<AvatarConfig> _undoStack = [];
  final List<AvatarConfig> _redoStack = [];
  final Set<_CustomizerTab> _lockedTabs = {};

  _CustomizerTab _tab = _CustomizerTab.gender;
  bool _saving = false;
  bool _showSizeCheck = false;
  bool _darkStagePreview = false;
  bool _allowLeaveOnce = false;
  String? _hairSuggestionPrompt;

  List<AvatarConfig?> _savedSlots = List<AvatarConfig?>.filled(
    _maxSavedSlots,
    null,
  );
  final math.Random _rng = math.Random();

  @override
  void initState() {
    super.initState();
    final app = context.read<AppController>();
    _initial = widget.initialConfig ?? app.profile.avatar;
    _draft = _initial;
    if (widget.darkChrome || app.tokens.isDark) {
      _darkStagePreview = true;
    }
    if (!widget.embedded) {
      _loadSavedSlots(app.profile.id);
    }
  }

  AppThemeTokens _effectiveTokens(AppController app) =>
      widget.darkChrome ? _avatarDarkTokens : app.tokens;

  String _slotsPrefsKey(String userId) => 'samay_avatar_saved_looks_$userId';

  Future<void> _loadSavedSlots(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_slotsPrefsKey(userId));
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      final next = List<AvatarConfig?>.filled(_maxSavedSlots, null);
      for (var i = 0; i < _maxSavedSlots && i < decoded.length; i++) {
        if (decoded[i] is Map) {
          next[i] = AvatarConfig.fromJson(decoded[i]);
        }
      }
      if (mounted) {
        setState(() => _savedSlots = next);
      }
    } catch (_) {}
  }

  Future<void> _persistSavedSlots() async {
    try {
      final userId = context.read<AppController>().profile.id;
      final prefs = await SharedPreferences.getInstance();
      final encoded = _savedSlots.map((c) => c?.toJson()).toList();
      await prefs.setString(_slotsPrefsKey(userId), jsonEncode(encoded));
    } catch (_) {}
  }

  void _updateDraft(AvatarConfig next, {bool clearHairSuggestion = true}) {
    if (next == _draft) return;
    setState(() {
      _undoStack.add(_draft);
      if (_undoStack.length > _maxHistory) {
        _undoStack.removeAt(0);
      }
      _redoStack.clear();
      _draft = next;
      if (clearHairSuggestion) {
        _hairSuggestionPrompt = null;
      }
    });
    widget.onConfigChanged?.call(next);
  }

  void _undo() {
    if (_undoStack.isEmpty) return;
    setState(() {
      _redoStack.add(_draft);
      _draft = _undoStack.removeLast();
      _hairSuggestionPrompt = null;
    });
    widget.onConfigChanged?.call(_draft);
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    setState(() {
      _undoStack.add(_draft);
      _draft = _redoStack.removeLast();
      _hairSuggestionPrompt = null;
    });
    widget.onConfigChanged?.call(_draft);
  }

  void _toggleTabLock(_CustomizerTab tab) {
    setState(() {
      if (_lockedTabs.contains(tab)) {
        _lockedTabs.remove(tab);
      } else {
        _lockedTabs.add(tab);
      }
    });
  }

  void _randomize() {
    final nextGender = _lockedTabs.contains(_CustomizerTab.gender)
        ? _draft.gender
        : AvatarGender.values[_rng.nextInt(AvatarGender.values.length)];
    final nextFaceShape = _lockedTabs.contains(_CustomizerTab.gender)
        ? _draft.faceShape
        : AvatarFaceShape.values[_rng.nextInt(AvatarFaceShape.values.length)];

    final nextSkin = _lockedTabs.contains(_CustomizerTab.skin)
        ? _draft.skinColor
        : AvatarConfig
              .skinPalette[_rng.nextInt(AvatarConfig.skinPalette.length)]
              .hex;
    final nextCheek = _lockedTabs.contains(_CustomizerTab.skin)
        ? _draft.cheekDetail
        : AvatarCheekDetail.values[_rng.nextInt(
            AvatarCheekDetail.values.length,
          )];

    final genderHairs = AvatarHairStyle.values
        .where(
          (h) => h.suggestedGenders.contains(nextGender) && !h.coversTopAndEars,
        )
        .toList();
    final nextHair = _lockedTabs.contains(_CustomizerTab.hair)
        ? _draft.hairStyle
        : genderHairs[_rng.nextInt(genderHairs.length)];
    final nextHairColor = _lockedTabs.contains(_CustomizerTab.hair)
        ? _draft.hairColor
        : AvatarConfig
              .hairPalette[_rng.nextInt(AvatarConfig.hairPalette.length)]
              .hex;
    final nextHairHighlight = _lockedTabs.contains(_CustomizerTab.hair)
        ? _draft.hairHighlightColor
        : (_rng.nextInt(4) == 0
              ? AvatarConfig
                    .hairPalette[_rng.nextInt(AvatarConfig.hairPalette.length)]
                    .hex
              : '');

    final nextEye = _lockedTabs.contains(_CustomizerTab.face)
        ? _draft.eyeStyle
        : AvatarEyeStyle.values[_rng.nextInt(AvatarEyeStyle.values.length)];
    final nextEyeColor = _lockedTabs.contains(_CustomizerTab.face)
        ? _draft.eyeColor
        : AvatarConfig
              .eyePalette[_rng.nextInt(AvatarConfig.eyePalette.length)]
              .hex;
    final nextBrow = _lockedTabs.contains(_CustomizerTab.face)
        ? _draft.eyebrowStyle
        : AvatarEyebrowStyle.values[_rng.nextInt(
            AvatarEyebrowStyle.values.length,
          )];
    final nextNose = _lockedTabs.contains(_CustomizerTab.face)
        ? _draft.noseStyle
        : AvatarNoseStyle.values[_rng.nextInt(AvatarNoseStyle.values.length)];
    final nextMouth = _lockedTabs.contains(_CustomizerTab.face)
        ? _draft.mouthStyle
        : AvatarMouthStyle.values[_rng.nextInt(AvatarMouthStyle.values.length)];

    final nextBeard = _lockedTabs.contains(_CustomizerTab.beard)
        ? _draft.facialHair
        : (nextGender == AvatarGender.female || _rng.nextInt(3) != 0
              ? AvatarFacialHair.none
              : AvatarFacialHair.values[1 +
                    _rng.nextInt(AvatarFacialHair.values.length - 1)]);
    final nextBeardColor = _lockedTabs.contains(_CustomizerTab.beard)
        ? _draft.facialHairColor
        : '';

    final nextShirtStyle = _lockedTabs.contains(_CustomizerTab.shirt)
        ? _draft.shirtStyle
        : AvatarShirtStyle.values[_rng.nextInt(AvatarShirtStyle.values.length)];
    final nextShirtColor = _lockedTabs.contains(_CustomizerTab.shirt)
        ? _draft.shirtColor
        : AvatarConfig
              .shirtPalette[_rng.nextInt(AvatarConfig.shirtPalette.length)]
              .hex;
    final nextShirtAccent = _lockedTabs.contains(_CustomizerTab.shirt)
        ? _draft.shirtAccentColor
        : (_rng.nextBool() ? '' : '#F8FAFC');

    final nextEyewear = _lockedTabs.contains(_CustomizerTab.gear)
        ? _draft.eyewear
        : (_rng.nextInt(3) == 0
              ? AvatarEyewear.values[1 +
                    _rng.nextInt(AvatarEyewear.values.length - 1)]
              : AvatarEyewear.none);
    final nextEyewearColor = _lockedTabs.contains(_CustomizerTab.gear)
        ? _draft.eyewearColor
        : AvatarConfig
              .eyewearPalette[_rng.nextInt(AvatarConfig.eyewearPalette.length)]
              .hex;
    final nextHeadwear = _lockedTabs.contains(_CustomizerTab.gear)
        ? _draft.headwear
        : (_rng.nextInt(4) == 0
              ? AvatarHeadwear.values[1 +
                    _rng.nextInt(AvatarHeadwear.values.length - 1)]
              : AvatarHeadwear.none);
    final nextHeadwearColor = _lockedTabs.contains(_CustomizerTab.gear)
        ? _draft.headwearColor
        : '';
    final nextEarwear = _lockedTabs.contains(_CustomizerTab.gear)
        ? _draft.earwear
        : (_rng.nextInt(4) == 0
              ? AvatarEarwear.values[1 +
                    _rng.nextInt(AvatarEarwear.values.length - 1)]
              : AvatarEarwear.none);

    final nextBgStyle = _lockedTabs.contains(_CustomizerTab.backdrop)
        ? _draft.bgStyle
        : AvatarBgStyle.values[_rng.nextInt(AvatarBgStyle.values.length)];
    final nextBgColor = _lockedTabs.contains(_CustomizerTab.backdrop)
        ? _draft.bgColor
        : AvatarConfig
              .bgPalette[_rng.nextInt(AvatarConfig.bgPalette.length)]
              .hex;

    _updateDraft(
      AvatarConfig(
        gender: nextGender,
        faceShape: nextFaceShape,
        skinColor: nextSkin,
        hairStyle: nextHair,
        hairColor: nextHairColor,
        hairHighlightColor: nextHairHighlight,
        shirtStyle: nextShirtStyle,
        shirtColor: nextShirtColor,
        shirtAccentColor: nextShirtAccent,
        eyeStyle: nextEye,
        eyeColor: nextEyeColor,
        eyebrowStyle: nextBrow,
        noseStyle: nextNose,
        mouthStyle: nextMouth,
        cheekDetail: nextCheek,
        facialHair: nextBeard,
        facialHairColor: nextBeardColor,
        eyewear: nextEyewear,
        eyewearColor: nextEyewearColor,
        headwear: nextHeadwear,
        headwearColor: nextHeadwearColor,
        earwear: nextEarwear,
        bgStyle: nextBgStyle,
        bgColor: nextBgColor,
      ),
    );
  }

  void _resetToDemo() {
    if (widget.embedded && widget.initialConfig != null) {
      _updateDraft(widget.initialConfig!);
      return;
    }
    final seed = context.read<AppController>().profile.id;
    _updateDraft(AvatarConfig.demoForSeed(seed));
  }

  Future<bool> _save({bool popOnSuccess = true}) async {
    if (_saving) return false;
    setState(() => _saving = true);
    final app = context.read<AppController>();
    final err = await app.updateAvatarConfig(_draft);
    if (!mounted) return false;
    setState(() => _saving = false);
    if (err != null) {
      if (err.contains('locally')) {
        app.showToast(err);
        if (popOnSuccess) {
          _allowLeaveOnce = true;
          context.pop();
        }
        return true;
      } else {
        app.showToast(err, isSuccess: false);
        return false;
      }
    }
    _initial = _draft;
    app.showToast('Avatar saved to your profile');
    if (popOnSuccess) {
      _allowLeaveOnce = true;
      context.pop();
    }
    return true;
  }

  Future<void> _handleBackRequest() async {
    if (_draft == _initial) {
      _allowLeaveOnce = true;
      if (mounted) context.pop();
      return;
    }
    final app = context.read<AppController>();
    final tokens = _effectiveTokens(app);
    final decision = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: tokens.surface,
        title: Text(
          'Save avatar changes?',
          style: app.fontStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: tokens.inkPrimary,
          ),
        ),
        content: Text(
          'You have unsaved avatar customizations.',
          style: app.fontStyle(fontSize: 13.5, color: tokens.inkSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('discard'),
            child: Text(
              'Discard',
              style: app.fontStyle(
                fontWeight: FontWeight.w600,
                color: tokens.inkSecondary,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('stay'),
            child: Text(
              'Keep Editing',
              style: app.fontStyle(
                fontWeight: FontWeight.w600,
                color: tokens.inkPrimary,
              ),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop('save'),
            style: FilledButton.styleFrom(backgroundColor: tokens.accent),
            child: Text(
              'Save & Exit',
              style: app.fontStyle(
                fontWeight: FontWeight.w700,
                color: tokens.accentInk,
              ),
            ),
          ),
        ],
      ),
    );

    if (!mounted) return;
    if (decision == 'discard') {
      _allowLeaveOnce = true;
      context.pop();
    } else if (decision == 'save') {
      await _save(popOnSuccess: true);
    }
  }

  Future<void> _openCustomColorPicker({
    required String title,
    required String currentHex,
    required ValueChanged<String> onSelected,
  }) async {
    final initial = parseAvatarHex(currentHex, const Color(0xFF0070F3));
    var hsv = HSVColor.fromColor(initial);
    final hexCtrl = TextEditingController(text: colorToHex(initial));
    final app = context.read<AppController>();
    final tokens = _effectiveTokens(app);

    final chosenHex = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: tokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final currentColor = hsv.toColor();
          final currentHexStr = colorToHex(currentColor);
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              20 + MediaQuery.of(ctx).viewInsets.bottom,
            ),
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
                        color: currentColor,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: tokens.surfaceBorder,
                          width: 1.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        title,
                        style: app.fontStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: tokens.inkPrimary,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        final accent = tokens.accent;
                        setModalState(() {
                          hsv = HSVColor.fromColor(accent);
                          hexCtrl.text = colorToHex(accent);
                        });
                      },
                      child: Text(
                        'Theme Accent',
                        style: app.fontStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: tokens.accentText,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Hue',
                  style: app.fontStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: tokens.inkSecondary,
                  ),
                ),
                SliderTheme(
                  data: SliderTheme.of(ctx).copyWith(
                    trackHeight: 8,
                    activeTrackColor: currentColor,
                    thumbColor: currentColor,
                  ),
                  child: Slider(
                    value: hsv.hue,
                    min: 0,
                    max: 360,
                    onChanged: (v) {
                      setModalState(() {
                        hsv = hsv.withHue(v);
                        hexCtrl.text = colorToHex(hsv.toColor());
                      });
                    },
                  ),
                ),
                Text(
                  'Saturation',
                  style: app.fontStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: tokens.inkSecondary,
                  ),
                ),
                Slider(
                  value: hsv.saturation,
                  min: 0,
                  max: 1,
                  activeColor: currentColor,
                  onChanged: (v) {
                    setModalState(() {
                      hsv = hsv.withSaturation(v);
                      hexCtrl.text = colorToHex(hsv.toColor());
                    });
                  },
                ),
                Text(
                  'Brightness',
                  style: app.fontStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: tokens.inkSecondary,
                  ),
                ),
                Slider(
                  value: hsv.value,
                  min: 0.08,
                  max: 1,
                  activeColor: currentColor,
                  onChanged: (v) {
                    setModalState(() {
                      hsv = hsv.withValue(v);
                      hexCtrl.text = colorToHex(hsv.toColor());
                    });
                  },
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: hexCtrl,
                        style: app.fontStyle(
                          mono: true,
                          fontSize: 13.5,
                          color: tokens.inkPrimary,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Hex Color',
                          hintText: '#0070F3',
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onChanged: (val) {
                          final clean = val.trim();
                          if (RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(clean)) {
                            final parsed = parseAvatarHex(clean, currentColor);
                            setModalState(
                              () => hsv = HSVColor.fromColor(parsed),
                            );
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton(
                      onPressed: () => Navigator.of(ctx).pop(currentHexStr),
                      style: FilledButton.styleFrom(
                        backgroundColor: tokens.accent,
                        foregroundColor: tokens.accentInk,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        'Apply Color',
                        style: app.fontStyle(
                          fontWeight: FontWeight.w700,
                          color: tokens.accentInk,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
    hexCtrl.dispose();
    if (chosenHex != null && mounted) {
      onSelected(chosenHex);
    }
  }

  Future<void> _openPresetsAndLooksSheet() async {
    final app = context.read<AppController>();
    final tokens = _effectiveTokens(app);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: tokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => _AvatarEditorTokens(
        tokens: tokens,
        child: StatefulBuilder(
          builder: (ctx, setSheetState) => DraggableScrollableSheet(
            initialChildSize: 0.72,
            maxChildSize: 0.9,
            minChildSize: 0.45,
            expand: false,
            builder: (_, scrollCtrl) => ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
              children: [
                Row(
                  children: [
                    Icon(
                      LucideIcons.sparkles,
                      size: 18,
                      color: tokens.accentText,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Campus Looks & Saved Slots',
                        style: app.fontStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          color: tokens.inkPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: Icon(
                        LucideIcons.x,
                        size: 18,
                        color: tokens.inkSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  widget.embedded
                      ? 'Apply a curated campus archetype to start from.'
                      : 'Save up to $_maxSavedSlots favorite looks locally or apply a curated campus archetype.',
                  style: app.fontStyle(
                    fontSize: 12.5,
                    color: tokens.inkSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                if (!widget.embedded) ...[
                  Text(
                    'My Saved Looks',
                    style: app.fontStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: tokens.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: List.generate(_maxSavedSlots, (slotIdx) {
                      final saved = _savedSlots[slotIdx];
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: slotIdx == _maxSavedSlots - 1 ? 0 : 8,
                          ),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: tokens.surfaceElevated,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: tokens.surfaceBorder),
                            ),
                            child: Column(
                              children: [
                                if (saved != null)
                                  SamayAvatarWidget(
                                    config: saved,
                                    size: 54,
                                    borderRadius: 16,
                                    onTap: () {
                                      _updateDraft(saved);
                                      Navigator.of(ctx).pop();
                                    },
                                  )
                                else
                                  Container(
                                    width: 54,
                                    height: 54,
                                    decoration: BoxDecoration(
                                      color: tokens.surface,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: tokens.surfaceBorder,
                                      ),
                                    ),
                                    child: Icon(
                                      LucideIcons.bookmarkPlus,
                                      size: 20,
                                      color: tokens.inkMuted,
                                    ),
                                  ),
                                const SizedBox(height: 6),
                                Text(
                                  'Slot ${slotIdx + 1}',
                                  style: app.fontStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: tokens.inkPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    InkWell(
                                      onTap: () {
                                        setState(
                                          () => _savedSlots[slotIdx] = _draft,
                                        );
                                        setSheetState(() {});
                                        _persistSavedSlots();
                                        app.showToast(
                                          'Saved look to Slot ${slotIdx + 1}',
                                        );
                                      },
                                      child: Text(
                                        saved == null
                                            ? 'Save Here'
                                            : 'Overwrite',
                                        style: app.fontStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: tokens.accentText,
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
                    }),
                  ),
                  const SizedBox(height: 18),
                ],
                Text(
                  'Curated Campus Presets',
                  style: app.fontStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: tokens.inkPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 1.9,
                  ),
                  itemCount: AvatarConfig.presets.length,
                  itemBuilder: (_, idx) {
                    final preset = AvatarConfig.presets[idx];
                    return InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () {
                        _updateDraft(preset.config);
                        Navigator.of(ctx).pop();
                      },
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: tokens.surfaceElevated,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: tokens.surfaceBorder),
                        ),
                        child: Row(
                          children: [
                            SamayAvatarWidget(
                              config: preset.config,
                              size: 46,
                              borderRadius: 14,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    preset.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: app.fontStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: tokens.inkPrimary,
                                    ),
                                  ),
                                  Text(
                                    preset.subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: app.fontStyle(
                                      fontSize: 10.5,
                                      color: tokens.inkSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewStage(
    AppController app,
    AppThemeTokens tokens, {
    required Color stageBg,
    required Color stageInk,
    required Color stageSub,
    required String previewName,
    required double avatarSize,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: stageBg,
        borderRadius: BorderRadius.circular(widget.darkChrome ? 18 : 24),
        border: Border.all(
          color: widget.darkChrome
              ? tokens.surfaceBorder
              : (_darkStagePreview
                    ? const Color(0xFF334155)
                    : tokens.surfaceBorder),
        ),
      ),
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                _StageMiniPill(
                  app: app,
                  icon: LucideIcons.bookmark,
                  label: 'Looks',
                  dark: _darkStagePreview,
                  onTap: _openPresetsAndLooksSheet,
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _StageMiniPill(
                      app: app,
                      icon: _showSizeCheck
                          ? LucideIcons.maximize2
                          : LucideIcons.messageCircle,
                      label: _showSizeCheck ? 'Studio' : 'Chat Size',
                      dark: _darkStagePreview,
                      onTap: () =>
                          setState(() => _showSizeCheck = !_showSizeCheck),
                    ),
                    _StageMiniPill(
                      app: app,
                      icon: _darkStagePreview
                          ? LucideIcons.sun
                          : LucideIcons.moon,
                      label: _darkStagePreview ? 'Light' : 'Dark',
                      dark: _darkStagePreview,
                      onTap: () => setState(
                        () => _darkStagePreview = !_darkStagePreview,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (!_showSizeCheck)
            SamayAvatarWidget(
              config: _draft,
              size: avatarSize,
              borderRadius: avatarSize * 0.30,
              borderColor: tokens.accentBorder,
              borderWidth: 2,
              interactive: true,
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                SamayAvatarWidget(
                  config: _draft,
                  size: 100,
                  borderRadius: 30,
                  borderColor: tokens.accentBorder,
                  borderWidth: 1.8,
                  interactive: true,
                ),
                const SizedBox(width: 14),
                Column(
                  children: [
                    SamayAvatarWidget(
                      config: _draft,
                      size: 46,
                      borderRadius: 15,
                      showOnlineDot: true,
                      isOnline: true,
                      onlineDotBgColor: stageBg,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '46px Member',
                      style: app.fontStyle(fontSize: 10, color: stageSub),
                    ),
                  ],
                ),
                const SizedBox(width: 12),
                Column(
                  children: [
                    SamayAvatarWidget(config: _draft, size: 28, isCircle: true),
                    const SizedBox(height: 4),
                    Text(
                      '28px Chat',
                      style: app.fontStyle(fontSize: 10, color: stageSub),
                    ),
                  ],
                ),
              ],
            ),
          const SizedBox(height: 8),
          if (previewName.isNotEmpty)
            Text(
              previewName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: app.fontStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: stageInk,
              ),
            ),
          Text(
            '${_draft.gender.displayLabel} • ${_draft.hairStyle.displayLabel} • ${_draft.shirtStyle.displayLabel}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: app.fontStyle(fontSize: 11.5, color: stageSub),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryTabChips(AppController app, AppThemeTokens tokens) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      alignment: WrapAlignment.center,
      children: _CustomizerTab.values.map((t) {
        final selected = _tab == t;
        final locked = _lockedTabs.contains(t);
        return GestureDetector(
          onTap: () => setState(() => _tab = t),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? tokens.accent : tokens.surfaceElevated,
              borderRadius: BorderRadius.circular(9999),
              border: Border.all(
                color: selected
                    ? tokens.accent
                    : (locked ? tokens.accentBorder : tokens.surfaceBorder),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  t.icon,
                  size: 13,
                  color: selected ? tokens.accentInk : tokens.inkSecondary,
                ),
                const SizedBox(width: 4.5),
                Text(
                  t.label,
                  style: app.fontStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? tokens.accentInk : tokens.inkBody,
                  ),
                ),
                if (locked) ...[
                  const SizedBox(width: 3),
                  Icon(
                    LucideIcons.lock,
                    size: 10.5,
                    color: selected ? tokens.accentInk : tokens.accentText,
                  ),
                ],
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildRandomPill(AppController app, AppThemeTokens tokens) {
    return InkWell(
      onTap: widget.busy ? null : _randomize,
      borderRadius: BorderRadius.circular(9999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: tokens.accentSoft,
          borderRadius: BorderRadius.circular(9999),
          border: Border.all(color: tokens.accentBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.shuffle, size: 13.5, color: tokens.accentText),
            const SizedBox(width: 5),
            Text(
              'Random',
              style: app.fontStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: tokens.accentText,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = _effectiveTokens(app);
    final hasChanges = _draft != _initial;
    final stageBg = _darkStagePreview
        ? (widget.darkChrome
              ? const Color(0xFF111319)
              : const Color(0xFF0F172A))
        : (widget.darkChrome ? const Color(0xFFF4F4F5) : tokens.surface);
    final stageInk = _darkStagePreview
        ? Colors.white
        : (widget.darkChrome ? const Color(0xFF141414) : tokens.inkPrimary);
    final stageSub = _darkStagePreview
        ? const Color(0xFF94A3B8)
        : (widget.darkChrome ? const Color(0xFF52525B) : tokens.inkSecondary);
    final previewName = (widget.displayName?.trim().isNotEmpty ?? false)
        ? widget.displayName!.trim()
        : app.profile.fullName;

    if (widget.embedded) {
      final isBusy = widget.busy || _saving;
      final screenH = MediaQuery.sizeOf(context).height;
      final avatarPreviewSize = screenH < 700
          ? 84.0
          : (screenH < 800 ? 96.0 : 108.0);
      return _AvatarEditorTokens(
        tokens: tokens,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Your Avatar',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: app.fontStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: tokens.inkSecondary,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Reset to starter',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  onPressed: isBusy ? null : _resetToDemo,
                  icon: Icon(
                    LucideIcons.rotateCcw,
                    size: 15,
                    color: tokens.inkSecondary,
                  ),
                ),
                IconButton(
                  tooltip: 'Undo',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  onPressed: _undoStack.isEmpty || isBusy ? null : _undo,
                  icon: Icon(
                    LucideIcons.undo2,
                    size: 16,
                    color: _undoStack.isEmpty
                        ? tokens.inkMuted
                        : tokens.inkPrimary,
                  ),
                ),
                IconButton(
                  tooltip: 'Redo',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  onPressed: _redoStack.isEmpty || isBusy ? null : _redo,
                  icon: Icon(
                    LucideIcons.redo2,
                    size: 16,
                    color: _redoStack.isEmpty
                        ? tokens.inkMuted
                        : tokens.inkPrimary,
                  ),
                ),
                const SizedBox(width: 4),
                _buildRandomPill(app, tokens),
              ],
            ),
            const SizedBox(height: 6),
            RepaintBoundary(
              child: _buildPreviewStage(
                app,
                tokens,
                stageBg: stageBg,
                stageInk: stageInk,
                stageSub: stageSub,
                previewName: previewName,
                avatarSize: avatarPreviewSize,
              ),
            ),
            const SizedBox(height: 10),
            _buildCategoryTabChips(app, tokens),
            const SizedBox(height: 10),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 140),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: KeyedSubtree(
                key: ValueKey(_tab),
                child: _buildCategoryControls(app, tokens),
              ),
            ),
            if (widget.showInlineActions) ...[
              const SizedBox(height: 18),
              Row(
                children: [
                  Tooltip(
                    message: 'Reset to starter avatar',
                    child: SizedBox(
                      width: 48,
                      height: 52,
                      child: OutlinedButton(
                        onPressed: isBusy ? null : _resetToDemo,
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          side: BorderSide(color: tokens.surfaceBorder),
                          shape: const StadiumBorder(),
                        ),
                        child: Icon(
                          LucideIcons.rotateCcw,
                          size: 16,
                          color: tokens.inkSecondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 52,
                      child: FilledButton(
                        onPressed: isBusy
                            ? null
                            : () => widget.onConfirm != null
                                  ? widget.onConfirm!(_draft)
                                  : _save(),
                        style: FilledButton.styleFrom(
                          backgroundColor: tokens.accent,
                          foregroundColor: tokens.accentInk,
                          disabledBackgroundColor: tokens.accent.withValues(
                            alpha: 0.4,
                          ),
                          elevation: 0,
                          shape: const StadiumBorder(),
                        ),
                        child: isBusy
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: tokens.accentInk,
                                ),
                              )
                            : Text(
                                widget.confirmLabel ?? 'Create Account',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: app.fontStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: tokens.accentInk,
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
              if (widget.onSkip != null) ...[
                const SizedBox(height: 6),
                Center(
                  child: TextButton(
                    onPressed: isBusy ? null : widget.onSkip,
                    style: TextButton.styleFrom(
                      foregroundColor: tokens.inkSecondary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                    ),
                    child: Text(
                      'Skip for now',
                      style: app.fontStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: tokens.inkSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      );
    }

    return PopScope(
      canPop: _allowLeaveOnce || !hasChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_allowLeaveOnce && hasChanges) {
          _handleBackRequest();
        }
      },
      child: _AvatarEditorTokens(
        tokens: tokens,
        child: Scaffold(
          backgroundColor: tokens.canvas,
          body: Stack(
            children: [
              const AtomBackground(),
              SafeArea(
                child: Column(
                  children: [
                    // Top Bar with Undo / Redo / Randomize
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 12, 4),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: _handleBackRequest,
                            icon: Icon(
                              LucideIcons.arrowLeft,
                              color: tokens.inkPrimary,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              'Customize Avatar',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: app.fontStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: tokens.inkPrimary,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Undo',
                            onPressed: _undoStack.isEmpty ? null : _undo,
                            icon: Icon(
                              LucideIcons.undo2,
                              size: 18,
                              color: _undoStack.isEmpty
                                  ? tokens.inkMuted
                                  : tokens.inkPrimary,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Redo',
                            onPressed: _redoStack.isEmpty ? null : _redo,
                            icon: Icon(
                              LucideIcons.redo2,
                              size: 18,
                              color: _redoStack.isEmpty
                                  ? tokens.inkMuted
                                  : tokens.inkPrimary,
                            ),
                          ),
                          _buildRandomPill(app, tokens),
                        ],
                      ),
                    ),

                    // Interactive Live Preview Stage
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: _buildPreviewStage(
                        app,
                        tokens,
                        stageBg: stageBg,
                        stageInk: stageInk,
                        stageSub: stageSub,
                        previewName: previewName,
                        avatarSize: 132,
                      ),
                    ),

                    // Wrapped Category Tabs (8 crystal-clear tabs, zero hidden horizontal scroll)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: _buildCategoryTabChips(app, tokens),
                    ),

                    // Active Controls Panel
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                        child: _buildCategoryControls(app, tokens),
                      ),
                    ),

                    // Bottom Save Bar
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                      decoration: BoxDecoration(
                        color: tokens.surface,
                        border: Border(
                          top: BorderSide(color: tokens.surfaceBorder),
                        ),
                      ),
                      child: Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: _saving ? null : _resetToDemo,
                            icon: Icon(
                              LucideIcons.rotateCcw,
                              size: 14.5,
                              color: tokens.inkSecondary,
                            ),
                            label: Text(
                              'Demo Reset',
                              style: app.fontStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: tokens.inkSecondary,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 13,
                              ),
                              side: BorderSide(color: tokens.surfaceBorder),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _saving ? null : () => _save(),
                              icon: _saving
                                  ? SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: tokens.accentInk,
                                      ),
                                    )
                                  : const Icon(LucideIcons.check, size: 17),
                              label: Text(
                                _saving
                                    ? 'Saving...'
                                    : (hasChanges ? 'Save Avatar' : 'Done'),
                                style: app.fontStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: tokens.accentInk,
                                ),
                              ),
                              style: FilledButton.styleFrom(
                                backgroundColor: tokens.accent,
                                foregroundColor: tokens.accentInk,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _lockTrailing(
    AppController app,
    AppThemeTokens tokens,
    _CustomizerTab tab,
  ) {
    final locked = _lockedTabs.contains(tab);
    return InkWell(
      onTap: () => _toggleTabLock(tab),
      borderRadius: BorderRadius.circular(9999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: locked ? tokens.accentSoft : tokens.surfaceElevated,
          borderRadius: BorderRadius.circular(9999),
          border: Border.all(
            color: locked ? tokens.accentBorder : tokens.surfaceBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              locked ? LucideIcons.lock : LucideIcons.lockOpen,
              size: 11.5,
              color: locked ? tokens.accentText : tokens.inkMuted,
            ),
            const SizedBox(width: 4),
            Text(
              locked ? 'Locked' : 'Lock',
              style: app.fontStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: locked ? tokens.accentText : tokens.inkSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryControls(AppController app, AppThemeTokens tokens) {
    switch (_tab) {
      case _CustomizerTab.gender:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionCard(
              app: app,
              title: 'Choose Gender Presentation',
              subtitle:
                  'Adjusts jawline & brows without overwriting your hairstyle.',
              trailing: _lockTrailing(app, tokens, _CustomizerTab.gender),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: AvatarGender.values.map((g) {
                      final selected = _draft.gender == g;
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: g == AvatarGender.values.last ? 0 : 8,
                          ),
                          child: _VisualOptionTile(
                            app: app,
                            label: g.displayLabel,
                            selected: selected,
                            preview: _draft.copyWith(gender: g),
                            onTap: () {
                              final needsSuggestion = !_draft
                                  .hairStyle
                                  .suggestedGenders
                                  .contains(g);
                              _updateDraft(
                                _draft.copyWith(gender: g),
                                clearHairSuggestion: !needsSuggestion,
                              );
                              if (needsSuggestion) {
                                setState(() {
                                  _hairSuggestionPrompt =
                                      'Want a classic ${g.displayLabel.toLowerCase()} hairstyle too?';
                                });
                              }
                            },
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  if (_hairSuggestionPrompt != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.accentSoft,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: tokens.accentBorder),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _hairSuggestionPrompt!,
                              style: app.fontStyle(
                                fontSize: 12,
                                color: tokens.accentText,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              final suggested = AvatarHairStyle.values
                                  .firstWhere(
                                    (h) =>
                                        h.suggestedGenders.contains(
                                          _draft.gender,
                                        ) &&
                                        !h.coversTopAndEars,
                                    orElse: () => _draft.hairStyle,
                                  );
                              _updateDraft(
                                _draft.copyWith(hairStyle: suggested),
                              );
                            },
                            child: Text(
                              'Apply Style',
                              style: app.fontStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: tokens.accentText,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            _SectionCard(
              app: app,
              title: 'Face Shape',
              child: _VisualGrid<AvatarFaceShape>(
                app: app,
                items: AvatarFaceShape.values,
                selectedItem: _draft.faceShape,
                labelOf: (s) => s.displayLabel,
                previewOf: (s) => _draft.copyWith(faceShape: s),
                focusRegion: AvatarFocusRegion.face,
                crossAxisCount: 4,
                onSelect: (s) => _updateDraft(_draft.copyWith(faceShape: s)),
              ),
            ),
          ],
        );

      case _CustomizerTab.skin:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionCard(
              app: app,
              title: 'Skin Tone',
              subtitle: 'Pick a natural tone or tap Custom for any shade.',
              trailing: _lockTrailing(app, tokens, _CustomizerTab.skin),
              child: Wrap(
                spacing: 10,
                runSpacing: 12,
                children: [
                  ...AvatarConfig.skinPalette.map((opt) {
                    final selected =
                        _draft.skinColor.toUpperCase() == opt.hex.toUpperCase();
                    return _ColorSwatchTile(
                      app: app,
                      hex: opt.hex,
                      label: opt.label,
                      selected: selected,
                      onTap: () =>
                          _updateDraft(_draft.copyWith(skinColor: opt.hex)),
                    );
                  }),
                  _CustomColorTile(
                    app: app,
                    currentHex: _draft.skinColor,
                    isCustomActive: !AvatarConfig.skinPalette.any(
                      (o) =>
                          o.hex.toUpperCase() == _draft.skinColor.toUpperCase(),
                    ),
                    onTap: () => _openCustomColorPicker(
                      title: 'Custom Skin Tone',
                      currentHex: _draft.skinColor,
                      onSelected: (hex) =>
                          _updateDraft(_draft.copyWith(skinColor: hex)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _SectionCard(
              app: app,
              title: 'Cheek & Skin Detail',
              child: _VisualGrid<AvatarCheekDetail>(
                app: app,
                items: AvatarCheekDetail.values,
                selectedItem: _draft.cheekDetail,
                labelOf: (c) => c.displayLabel,
                previewOf: (c) => _draft.copyWith(cheekDetail: c),
                focusRegion: AvatarFocusRegion.face,
                crossAxisCount: 3,
                onSelect: (c) => _updateDraft(_draft.copyWith(cheekDetail: c)),
              ),
            ),
          ],
        );

      case _CustomizerTab.hair:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionCard(
              app: app,
              title: 'Hair Style',
              subtitle: 'Includes inclusive wraps, fades, waves & campus cuts.',
              trailing: _lockTrailing(app, tokens, _CustomizerTab.hair),
              child: _VisualGrid<AvatarHairStyle>(
                app: app,
                items: AvatarHairStyle.values,
                selectedItem: _draft.hairStyle,
                labelOf: (h) => h.displayLabel,
                previewOf: (h) => _draft.copyWith(hairStyle: h),
                crossAxisCount: 3,
                onSelect: (h) => _updateDraft(_draft.copyWith(hairStyle: h)),
              ),
            ),
            const SizedBox(height: 12),
            _SectionCard(
              app: app,
              title: 'Hair Color',
              child: Wrap(
                spacing: 10,
                runSpacing: 12,
                children: [
                  ...AvatarConfig.hairPalette.map((opt) {
                    final selected =
                        _draft.hairColor.toUpperCase() == opt.hex.toUpperCase();
                    return _ColorSwatchTile(
                      app: app,
                      hex: opt.hex,
                      label: opt.label,
                      selected: selected,
                      onTap: () =>
                          _updateDraft(_draft.copyWith(hairColor: opt.hex)),
                    );
                  }),
                  _CustomColorTile(
                    app: app,
                    currentHex: _draft.hairColor,
                    isCustomActive: !AvatarConfig.hairPalette.any(
                      (o) =>
                          o.hex.toUpperCase() == _draft.hairColor.toUpperCase(),
                    ),
                    onTap: () => _openCustomColorPicker(
                      title: 'Custom Hair Color',
                      currentHex: _draft.hairColor,
                      onSelected: (hex) =>
                          _updateDraft(_draft.copyWith(hairColor: hex)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _SectionCard(
              app: app,
              title: 'Highlight Streaks (Optional)',
              trailing: _draft.hairHighlightColor.isNotEmpty
                  ? TextButton(
                      onPressed: () =>
                          _updateDraft(_draft.copyWith(hairHighlightColor: '')),
                      child: Text(
                        'Clear',
                        style: app.fontStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: tokens.accentText,
                        ),
                      ),
                    )
                  : null,
              child: Wrap(
                spacing: 10,
                runSpacing: 12,
                children: [
                  ...AvatarConfig.hairPalette.skip(4).map((opt) {
                    final selected =
                        _draft.hairHighlightColor.toUpperCase() ==
                        opt.hex.toUpperCase();
                    return _ColorSwatchTile(
                      app: app,
                      hex: opt.hex,
                      label: opt.label,
                      selected: selected,
                      onTap: () => _updateDraft(
                        _draft.copyWith(hairHighlightColor: opt.hex),
                      ),
                    );
                  }),
                  _CustomColorTile(
                    app: app,
                    currentHex: _draft.hairHighlightColor.isEmpty
                        ? _draft.hairColor
                        : _draft.hairHighlightColor,
                    isCustomActive:
                        _draft.hairHighlightColor.isNotEmpty &&
                        !AvatarConfig.hairPalette
                            .skip(4)
                            .any(
                              (o) =>
                                  o.hex.toUpperCase() ==
                                  _draft.hairHighlightColor.toUpperCase(),
                            ),
                    onTap: () => _openCustomColorPicker(
                      title: 'Custom Highlight Color',
                      currentHex: _draft.hairHighlightColor.isEmpty
                          ? _draft.hairColor
                          : _draft.hairHighlightColor,
                      onSelected: (hex) => _updateDraft(
                        _draft.copyWith(hairHighlightColor: hex),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

      case _CustomizerTab.face:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionCard(
              app: app,
              title: 'Eyes',
              trailing: _lockTrailing(app, tokens, _CustomizerTab.face),
              child: _VisualGrid<AvatarEyeStyle>(
                app: app,
                items: AvatarEyeStyle.values,
                selectedItem: _draft.eyeStyle,
                labelOf: (e) => e.displayLabel,
                previewOf: (e) => _draft.copyWith(eyeStyle: e),
                focusRegion: AvatarFocusRegion.face,
                crossAxisCount: 3,
                onSelect: (e) => _updateDraft(_draft.copyWith(eyeStyle: e)),
              ),
            ),
            const SizedBox(height: 12),
            _SectionCard(
              app: app,
              title: 'Eye Color',
              child: Wrap(
                spacing: 10,
                runSpacing: 12,
                children: [
                  ...AvatarConfig.eyePalette.map((opt) {
                    final selected =
                        _draft.eyeColor.toUpperCase() == opt.hex.toUpperCase();
                    return _ColorSwatchTile(
                      app: app,
                      hex: opt.hex,
                      label: opt.label,
                      selected: selected,
                      onTap: () =>
                          _updateDraft(_draft.copyWith(eyeColor: opt.hex)),
                    );
                  }),
                  _CustomColorTile(
                    app: app,
                    currentHex: _draft.eyeColor,
                    isCustomActive: !AvatarConfig.eyePalette.any(
                      (o) =>
                          o.hex.toUpperCase() == _draft.eyeColor.toUpperCase(),
                    ),
                    onTap: () => _openCustomColorPicker(
                      title: 'Custom Eye Color',
                      currentHex: _draft.eyeColor,
                      onSelected: (hex) =>
                          _updateDraft(_draft.copyWith(eyeColor: hex)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _SectionCard(
              app: app,
              title: 'Eyebrows',
              child: _VisualGrid<AvatarEyebrowStyle>(
                app: app,
                items: AvatarEyebrowStyle.values,
                selectedItem: _draft.eyebrowStyle,
                labelOf: (b) => b.displayLabel,
                previewOf: (b) => _draft.copyWith(eyebrowStyle: b),
                focusRegion: AvatarFocusRegion.face,
                crossAxisCount: 3,
                onSelect: (b) => _updateDraft(_draft.copyWith(eyebrowStyle: b)),
              ),
            ),
            const SizedBox(height: 12),
            _SectionCard(
              app: app,
              title: 'Nose',
              child: _VisualGrid<AvatarNoseStyle>(
                app: app,
                items: AvatarNoseStyle.values,
                selectedItem: _draft.noseStyle,
                labelOf: (n) => n.displayLabel,
                previewOf: (n) => _draft.copyWith(noseStyle: n),
                focusRegion: AvatarFocusRegion.face,
                crossAxisCount: 4,
                onSelect: (n) => _updateDraft(_draft.copyWith(noseStyle: n)),
              ),
            ),
            const SizedBox(height: 12),
            _SectionCard(
              app: app,
              title: 'Expression / Mouth',
              child: _VisualGrid<AvatarMouthStyle>(
                app: app,
                items: AvatarMouthStyle.values,
                selectedItem: _draft.mouthStyle,
                labelOf: (m) => m.displayLabel,
                previewOf: (m) => _draft.copyWith(mouthStyle: m),
                focusRegion: AvatarFocusRegion.face,
                crossAxisCount: 4,
                onSelect: (m) => _updateDraft(_draft.copyWith(mouthStyle: m)),
              ),
            ),
          ],
        );

      case _CustomizerTab.beard:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionCard(
              app: app,
              title: 'Facial Hair',
              trailing: _lockTrailing(app, tokens, _CustomizerTab.beard),
              child: _VisualGrid<AvatarFacialHair>(
                app: app,
                items: AvatarFacialHair.values,
                selectedItem: _draft.facialHair,
                labelOf: (f) => f.displayLabel,
                previewOf: (f) => _draft.copyWith(facialHair: f),
                focusRegion: AvatarFocusRegion.beard,
                crossAxisCount: 3,
                onSelect: (f) => _updateDraft(_draft.copyWith(facialHair: f)),
              ),
            ),
            const SizedBox(height: 12),
            _SectionCard(
              app: app,
              title: 'Beard Color',
              trailing: _draft.facialHairColor.isNotEmpty
                  ? TextButton(
                      onPressed: () =>
                          _updateDraft(_draft.copyWith(facialHairColor: '')),
                      child: Text(
                        'Match Hair',
                        style: app.fontStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: tokens.accentText,
                        ),
                      ),
                    )
                  : null,
              child: Wrap(
                spacing: 10,
                runSpacing: 12,
                children: [
                  ...AvatarConfig.hairPalette.take(7).map((opt) {
                    final activeHex = _draft.facialHairColor.isEmpty
                        ? _draft.hairColor
                        : _draft.facialHairColor;
                    final selected =
                        activeHex.toUpperCase() == opt.hex.toUpperCase();
                    return _ColorSwatchTile(
                      app: app,
                      hex: opt.hex,
                      label: opt.label,
                      selected: selected,
                      onTap: () => _updateDraft(
                        _draft.copyWith(facialHairColor: opt.hex),
                      ),
                    );
                  }),
                  _CustomColorTile(
                    app: app,
                    currentHex: _draft.facialHairColor.isEmpty
                        ? _draft.hairColor
                        : _draft.facialHairColor,
                    isCustomActive:
                        _draft.facialHairColor.isNotEmpty &&
                        !AvatarConfig.hairPalette
                            .take(7)
                            .any(
                              (o) =>
                                  o.hex.toUpperCase() ==
                                  _draft.facialHairColor.toUpperCase(),
                            ),
                    onTap: () => _openCustomColorPicker(
                      title: 'Custom Beard Color',
                      currentHex: _draft.facialHairColor.isEmpty
                          ? _draft.hairColor
                          : _draft.facialHairColor,
                      onSelected: (hex) =>
                          _updateDraft(_draft.copyWith(facialHairColor: hex)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

      case _CustomizerTab.shirt:
        final accentHex = colorToHex(tokens.accent);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionCard(
              app: app,
              title: 'T-Shirt / Outfit Style',
              trailing: _lockTrailing(app, tokens, _CustomizerTab.shirt),
              child: _VisualGrid<AvatarShirtStyle>(
                app: app,
                items: AvatarShirtStyle.values,
                selectedItem: _draft.shirtStyle,
                labelOf: (s) => s.displayLabel,
                previewOf: (s) => _draft.copyWith(shirtStyle: s),
                focusRegion: AvatarFocusRegion.outfit,
                crossAxisCount: 3,
                onSelect: (s) => _updateDraft(_draft.copyWith(shirtStyle: s)),
              ),
            ),
            const SizedBox(height: 12),
            _SectionCard(
              app: app,
              title: 'T-Shirt Color',
              trailing: TextButton(
                onPressed: () =>
                    _updateDraft(_draft.copyWith(shirtColor: accentHex)),
                child: Text(
                  'Match Theme',
                  style: app.fontStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: tokens.accentText,
                  ),
                ),
              ),
              child: Wrap(
                spacing: 10,
                runSpacing: 12,
                children: [
                  ...AvatarConfig.shirtPalette.map((opt) {
                    final selected =
                        _draft.shirtColor.toUpperCase() ==
                        opt.hex.toUpperCase();
                    return _ColorSwatchTile(
                      app: app,
                      hex: opt.hex,
                      label: opt.label,
                      selected: selected,
                      onTap: () =>
                          _updateDraft(_draft.copyWith(shirtColor: opt.hex)),
                    );
                  }),
                  _CustomColorTile(
                    app: app,
                    currentHex: _draft.shirtColor,
                    isCustomActive: !AvatarConfig.shirtPalette.any(
                      (o) =>
                          o.hex.toUpperCase() ==
                          _draft.shirtColor.toUpperCase(),
                    ),
                    onTap: () => _openCustomColorPicker(
                      title: 'Custom Outfit Color',
                      currentHex: _draft.shirtColor,
                      onSelected: (hex) =>
                          _updateDraft(_draft.copyWith(shirtColor: hex)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _SectionCard(
              app: app,
              title: 'Accent / Collar Trim Color',
              trailing: _draft.shirtAccentColor.isNotEmpty
                  ? TextButton(
                      onPressed: () =>
                          _updateDraft(_draft.copyWith(shirtAccentColor: '')),
                      child: Text(
                        'Auto Contrast',
                        style: app.fontStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: tokens.accentText,
                        ),
                      ),
                    )
                  : null,
              child: Wrap(
                spacing: 10,
                runSpacing: 12,
                children: [
                  ...AvatarConfig.eyewearPalette.map((opt) {
                    final selected =
                        _draft.shirtAccentColor.toUpperCase() ==
                        opt.hex.toUpperCase();
                    return _ColorSwatchTile(
                      app: app,
                      hex: opt.hex,
                      label: opt.label,
                      selected: selected,
                      onTap: () => _updateDraft(
                        _draft.copyWith(shirtAccentColor: opt.hex),
                      ),
                    );
                  }),
                  _CustomColorTile(
                    app: app,
                    currentHex: _draft.shirtAccentColor.isEmpty
                        ? '#F8FAFC'
                        : _draft.shirtAccentColor,
                    isCustomActive:
                        _draft.shirtAccentColor.isNotEmpty &&
                        !AvatarConfig.eyewearPalette.any(
                          (o) =>
                              o.hex.toUpperCase() ==
                              _draft.shirtAccentColor.toUpperCase(),
                        ),
                    onTap: () => _openCustomColorPicker(
                      title: 'Custom Trim Color',
                      currentHex: _draft.shirtAccentColor.isEmpty
                          ? '#F8FAFC'
                          : _draft.shirtAccentColor,
                      onSelected: (hex) =>
                          _updateDraft(_draft.copyWith(shirtAccentColor: hex)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

      case _CustomizerTab.gear:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionCard(
              app: app,
              title: 'Eyewear (Stackable!)',
              subtitle: 'Mix glasses with hats and headphones freely.',
              trailing: _lockTrailing(app, tokens, _CustomizerTab.gear),
              child: _VisualGrid<AvatarEyewear>(
                app: app,
                items: AvatarEyewear.values,
                selectedItem: _draft.eyewear,
                labelOf: (e) => e.displayLabel,
                previewOf: (e) => _draft.copyWith(eyewear: e),
                focusRegion: AvatarFocusRegion.face,
                crossAxisCount: 3,
                onSelect: (e) => _updateDraft(_draft.copyWith(eyewear: e)),
              ),
            ),
            if (_draft.eyewear != AvatarEyewear.none) ...[
              const SizedBox(height: 12),
              _SectionCard(
                app: app,
                title: 'Eyewear Frame Color',
                child: Wrap(
                  spacing: 10,
                  runSpacing: 12,
                  children: [
                    ...AvatarConfig.eyewearPalette.map((opt) {
                      final selected =
                          _draft.eyewearColor.toUpperCase() ==
                          opt.hex.toUpperCase();
                      return _ColorSwatchTile(
                        app: app,
                        hex: opt.hex,
                        label: opt.label,
                        selected: selected,
                        onTap: () => _updateDraft(
                          _draft.copyWith(eyewearColor: opt.hex),
                        ),
                      );
                    }),
                    _CustomColorTile(
                      app: app,
                      currentHex: _draft.eyewearColor,
                      isCustomActive: !AvatarConfig.eyewearPalette.any(
                        (o) =>
                            o.hex.toUpperCase() ==
                            _draft.eyewearColor.toUpperCase(),
                      ),
                      onTap: () => _openCustomColorPicker(
                        title: 'Custom Frame Color',
                        currentHex: _draft.eyewearColor,
                        onSelected: (hex) =>
                            _updateDraft(_draft.copyWith(eyewearColor: hex)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            _SectionCard(
              app: app,
              title: 'Headwear',
              child: _VisualGrid<AvatarHeadwear>(
                app: app,
                items: AvatarHeadwear.values,
                selectedItem: _draft.headwear,
                labelOf: (h) => h.displayLabel,
                previewOf: (h) => _draft.copyWith(headwear: h),
                crossAxisCount: 3,
                onSelect: (h) => _updateDraft(_draft.copyWith(headwear: h)),
              ),
            ),
            if (_draft.headwear != AvatarHeadwear.none) ...[
              const SizedBox(height: 12),
              _SectionCard(
                app: app,
                title: 'Headwear Color',
                trailing: _draft.headwearColor.isNotEmpty
                    ? TextButton(
                        onPressed: () =>
                            _updateDraft(_draft.copyWith(headwearColor: '')),
                        child: Text(
                          'Match Outfit',
                          style: app.fontStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: tokens.accentText,
                          ),
                        ),
                      )
                    : null,
                child: Wrap(
                  spacing: 10,
                  runSpacing: 12,
                  children: [
                    ...AvatarConfig.shirtPalette.take(8).map((opt) {
                      final active = _draft.headwearColor.isEmpty
                          ? _draft.shirtColor
                          : _draft.headwearColor;
                      final selected =
                          active.toUpperCase() == opt.hex.toUpperCase();
                      return _ColorSwatchTile(
                        app: app,
                        hex: opt.hex,
                        label: opt.label,
                        selected: selected,
                        onTap: () => _updateDraft(
                          _draft.copyWith(headwearColor: opt.hex),
                        ),
                      );
                    }),
                    _CustomColorTile(
                      app: app,
                      currentHex: _draft.headwearColor.isEmpty
                          ? _draft.shirtColor
                          : _draft.headwearColor,
                      isCustomActive:
                          _draft.headwearColor.isNotEmpty &&
                          !AvatarConfig.shirtPalette
                              .take(8)
                              .any(
                                (o) =>
                                    o.hex.toUpperCase() ==
                                    _draft.headwearColor.toUpperCase(),
                              ),
                      onTap: () => _openCustomColorPicker(
                        title: 'Custom Headwear Color',
                        currentHex: _draft.headwearColor.isEmpty
                            ? _draft.shirtColor
                            : _draft.headwearColor,
                        onSelected: (hex) =>
                            _updateDraft(_draft.copyWith(headwearColor: hex)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            _SectionCard(
              app: app,
              title: 'Headphones & Jewelry',
              child: _VisualGrid<AvatarEarwear>(
                app: app,
                items: AvatarEarwear.values,
                selectedItem: _draft.earwear,
                labelOf: (e) => e.displayLabel,
                previewOf: (e) => _draft.copyWith(earwear: e),
                crossAxisCount: 3,
                onSelect: (e) => _updateDraft(_draft.copyWith(earwear: e)),
              ),
            ),
          ],
        );

      case _CustomizerTab.backdrop:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionCard(
              app: app,
              title: 'Backdrop Style',
              trailing: _lockTrailing(app, tokens, _CustomizerTab.backdrop),
              child: _VisualGrid<AvatarBgStyle>(
                app: app,
                items: AvatarBgStyle.values,
                selectedItem: _draft.bgStyle,
                labelOf: (b) => b.displayLabel,
                previewOf: (b) => _draft.copyWith(bgStyle: b),
                crossAxisCount: 3,
                onSelect: (b) => _updateDraft(_draft.copyWith(bgStyle: b)),
              ),
            ),
            const SizedBox(height: 12),
            _SectionCard(
              app: app,
              title: 'Backdrop Primary Color',
              child: Wrap(
                spacing: 10,
                runSpacing: 12,
                children: [
                  ...AvatarConfig.bgPalette.map((opt) {
                    final selected =
                        _draft.bgColor.toUpperCase() == opt.hex.toUpperCase();
                    return _ColorSwatchTile(
                      app: app,
                      hex: opt.hex,
                      label: opt.label,
                      selected: selected,
                      onTap: () =>
                          _updateDraft(_draft.copyWith(bgColor: opt.hex)),
                    );
                  }),
                  _CustomColorTile(
                    app: app,
                    currentHex: _draft.bgColor,
                    isCustomActive: !AvatarConfig.bgPalette.any(
                      (o) =>
                          o.hex.toUpperCase() == _draft.bgColor.toUpperCase(),
                    ),
                    onTap: () => _openCustomColorPicker(
                      title: 'Custom Backdrop Color',
                      currentHex: _draft.bgColor,
                      onSelected: (hex) =>
                          _updateDraft(_draft.copyWith(bgColor: hex)),
                    ),
                  ),
                ],
              ),
            ),
            if (_draft.bgStyle != AvatarBgStyle.softGlow) ...[
              const SizedBox(height: 12),
              _SectionCard(
                app: app,
                title: 'Pattern / Gradient Secondary Color',
                trailing: _draft.bgSecondaryColor.isNotEmpty
                    ? TextButton(
                        onPressed: () =>
                            _updateDraft(_draft.copyWith(bgSecondaryColor: '')),
                        child: Text(
                          'Auto Tint',
                          style: app.fontStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: tokens.accentText,
                          ),
                        ),
                      )
                    : null,
                child: Wrap(
                  spacing: 10,
                  runSpacing: 12,
                  children: [
                    ...AvatarConfig.bgPalette.map((opt) {
                      final selected =
                          _draft.bgSecondaryColor.toUpperCase() ==
                          opt.hex.toUpperCase();
                      return _ColorSwatchTile(
                        app: app,
                        hex: opt.hex,
                        label: opt.label,
                        selected: selected,
                        onTap: () => _updateDraft(
                          _draft.copyWith(bgSecondaryColor: opt.hex),
                        ),
                      );
                    }),
                    _CustomColorTile(
                      app: app,
                      currentHex: _draft.bgSecondaryColor.isEmpty
                          ? _draft.bgColor
                          : _draft.bgSecondaryColor,
                      isCustomActive:
                          _draft.bgSecondaryColor.isNotEmpty &&
                          !AvatarConfig.bgPalette.any(
                            (o) =>
                                o.hex.toUpperCase() ==
                                _draft.bgSecondaryColor.toUpperCase(),
                          ),
                      onTap: () => _openCustomColorPicker(
                        title: 'Custom Secondary Backdrop',
                        currentHex: _draft.bgSecondaryColor.isEmpty
                            ? _draft.bgColor
                            : _draft.bgSecondaryColor,
                        onSelected: (hex) => _updateDraft(
                          _draft.copyWith(bgSecondaryColor: hex),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
    }
  }
}

class _StageMiniPill extends StatelessWidget {
  const _StageMiniPill({
    required this.app,
    required this.icon,
    required this.label,
    required this.dark,
    required this.onTap,
  });

  final AppController app;
  final IconData icon;
  final String label;
  final bool dark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = _AvatarEditorTokens.of(context, app.tokens);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF1E293B) : tokens.surfaceElevated,
          borderRadius: BorderRadius.circular(9999),
          border: Border.all(
            color: dark ? const Color(0xFF334155) : tokens.surfaceBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 12,
              color: dark ? const Color(0xFFE2E8F0) : tokens.inkSecondary,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: app.fontStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: dark ? const Color(0xFFE2E8F0) : tokens.inkPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VisualGrid<T> extends StatelessWidget {
  const _VisualGrid({
    required this.app,
    required this.items,
    required this.selectedItem,
    required this.labelOf,
    required this.previewOf,
    required this.onSelect,
    this.crossAxisCount = 3,
    this.focusRegion = AvatarFocusRegion.full,
  });

  final AppController app;
  final List<T> items;
  final T selectedItem;
  final String Function(T item) labelOf;
  final AvatarConfig Function(T item) previewOf;
  final ValueChanged<T> onSelect;
  final int crossAxisCount;
  final AvatarFocusRegion focusRegion;

  @override
  Widget build(BuildContext context) {
    final availWidth = (MediaQuery.sizeOf(context).width - 70).clamp(
      200.0,
      430.0,
    );
    final effectiveCols = availWidth < 300
        ? (crossAxisCount > 3 ? 3 : crossAxisCount)
        : crossAxisCount;
    final aspect = effectiveCols >= 4 ? 0.84 : 0.94;
    return GridView.builder(
      shrinkWrap: true,
      addRepaintBoundaries: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: effectiveCols,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: aspect,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return _VisualOptionTile(
          app: app,
          label: labelOf(item),
          selected: item == selectedItem,
          preview: previewOf(item),
          focusRegion: focusRegion,
          onTap: () => onSelect(item),
        );
      },
    );
  }
}

class _VisualOptionTile extends StatelessWidget {
  const _VisualOptionTile({
    required this.app,
    required this.label,
    required this.selected,
    required this.preview,
    required this.onTap,
    this.focusRegion = AvatarFocusRegion.full,
  });

  final AppController app;
  final String label;
  final bool selected;
  final AvatarConfig preview;
  final VoidCallback onTap;
  final AvatarFocusRegion focusRegion;

  @override
  Widget build(BuildContext context) {
    final tokens = _AvatarEditorTokens.of(context, app.tokens);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? tokens.accentSoft : tokens.surfaceElevated,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? tokens.accent : tokens.surfaceBorder,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            RepaintBoundary(
              child: SamayAvatarWidget(
                config: preview,
                size: 46,
                borderRadius: 14,
                focusRegion: focusRegion,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: app.fontStyle(
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected ? tokens.accentText : tokens.inkPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.app,
    required this.title,
    this.subtitle,
    this.trailing,
    required this.child,
  });

  final AppController app;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = _AvatarEditorTokens.of(context, app.tokens);
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: tokens.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: app.fontStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: tokens.inkPrimary,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 3),
            Text(
              subtitle!,
              style: app.fontStyle(fontSize: 11.5, color: tokens.inkSecondary),
            ),
          ],
          const SizedBox(height: 11),
          child,
        ],
      ),
    );
  }
}

class _ColorSwatchTile extends StatelessWidget {
  const _ColorSwatchTile({
    required this.app,
    required this.hex,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final AppController app;
  final String hex;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = _AvatarEditorTokens.of(context, app.tokens);
    final color = parseAvatarHex(hex, tokens.accent);
    final isLight = color.computeLuminance() > 0.6;

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 60,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? tokens.accent : tokens.surfaceBorder,
                  width: selected ? 3 : 1.2,
                ),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: tokens.accent.withValues(alpha: 0.28),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              alignment: Alignment.center,
              child: selected
                  ? Icon(
                      LucideIcons.check,
                      size: 17,
                      color: isLight ? const Color(0xFF0F172A) : Colors.white,
                    )
                  : null,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: app.fontStyle(
                fontSize: 10,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? tokens.accentText : tokens.inkSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomColorTile extends StatelessWidget {
  const _CustomColorTile({
    required this.app,
    required this.currentHex,
    required this.isCustomActive,
    required this.onTap,
  });

  final AppController app;
  final String currentHex;
  final bool isCustomActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = _AvatarEditorTokens.of(context, app.tokens);
    final currentColor = parseAvatarHex(currentHex, tokens.accent);
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 60,
        child: Column(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: isCustomActive
                    ? null
                    : const SweepGradient(
                        colors: [
                          Color(0xFFEF4444),
                          Color(0xFFF59E0B),
                          Color(0xFF10B981),
                          Color(0xFF3B82F6),
                          Color(0xFF8B5CF6),
                          Color(0xFFEF4444),
                        ],
                      ),
                color: isCustomActive ? currentColor : null,
                border: Border.all(
                  color: isCustomActive ? tokens.accent : tokens.surfaceBorder,
                  width: isCustomActive ? 3 : 1.2,
                ),
              ),
              alignment: Alignment.center,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: tokens.surface.withValues(alpha: 0.88),
                ),
                alignment: Alignment.center,
                child: Icon(
                  LucideIcons.pipette,
                  size: 13,
                  color: tokens.inkPrimary,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Custom',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: app.fontStyle(
                fontSize: 10,
                fontWeight: isCustomActive ? FontWeight.w700 : FontWeight.w500,
                color: isCustomActive ? tokens.accentText : tokens.inkSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
