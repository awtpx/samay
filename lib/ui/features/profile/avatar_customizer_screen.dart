import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/avatar_models.dart';
import '../../core/state/app_controller.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/atom_background.dart';
import '../../core/widgets/samay_avatar_widget.dart';

enum _CustomizerTab {
  gender('Gender', LucideIcons.userRound),
  skin('Skin', LucideIcons.sun),
  hair('Hair', LucideIcons.sparkles),
  shirt('T-Shirt', LucideIcons.shirt),
  face('Face', LucideIcons.smile),
  extras('Extras', LucideIcons.glasses);

  const _CustomizerTab(this.label, this.icon);
  final String label;
  final IconData icon;
}

class AvatarCustomizerScreen extends StatefulWidget {
  const AvatarCustomizerScreen({super.key});

  @override
  State<AvatarCustomizerScreen> createState() => _AvatarCustomizerScreenState();
}

class _AvatarCustomizerScreenState extends State<AvatarCustomizerScreen> {
  late AvatarConfig _initial;
  late AvatarConfig _draft;
  _CustomizerTab _tab = _CustomizerTab.gender;
  bool _saving = false;
  final math.Random _rng = math.Random();

  @override
  void initState() {
    super.initState();
    final app = context.read<AppController>();
    _initial = app.profile.avatar;
    _draft = _initial;
  }

  void _updateDraft(AvatarConfig next) {
    setState(() => _draft = next);
  }

  void _randomize() {
    final gender =
        AvatarGender.values[_rng.nextInt(AvatarGender.values.length)];
    final genderHairs = AvatarHairStyle.values
        .where((h) => h.suggestedGenders.contains(gender))
        .toList();
    final hair = genderHairs[_rng.nextInt(genderHairs.length)];
    final skin =
        AvatarConfig.skinPalette[_rng.nextInt(AvatarConfig.skinPalette.length)]
            .hex;
    final hairColor =
        AvatarConfig.hairPalette[_rng.nextInt(AvatarConfig.hairPalette.length)]
            .hex;
    final shirtStyle =
        AvatarShirtStyle.values[_rng.nextInt(AvatarShirtStyle.values.length)];
    final shirtColor =
        AvatarConfig
            .shirtPalette[_rng.nextInt(AvatarConfig.shirtPalette.length)]
            .hex;
    final eye =
        AvatarEyeStyle.values[_rng.nextInt(AvatarEyeStyle.values.length)];
    final mouth =
        AvatarMouthStyle.values[_rng.nextInt(AvatarMouthStyle.values.length)];
    final acc = _rng.nextInt(3) == 0
        ? AvatarAccessory.values[_rng.nextInt(AvatarAccessory.values.length)]
        : AvatarAccessory.none;
    final bg =
        AvatarConfig.bgPalette[_rng.nextInt(AvatarConfig.bgPalette.length)].hex;

    _updateDraft(
      AvatarConfig(
        gender: gender,
        skinColor: skin,
        hairStyle: hair,
        hairColor: hairColor,
        shirtStyle: shirtStyle,
        shirtColor: shirtColor,
        eyeStyle: eye,
        mouthStyle: mouth,
        accessory: acc,
        bgColor: bg,
      ),
    );
  }

  void _resetToDemo() {
    final seed = context.read<AppController>().profile.id;
    _updateDraft(AvatarConfig.demoForSeed(seed));
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final app = context.read<AppController>();
    final err = await app.updateAvatarConfig(_draft);
    if (!mounted) return;
    setState(() => _saving = false);
    if (err != null) {
      if (err.contains('locally')) {
        app.showToast(err);
        context.pop();
      } else {
        app.showToast(err, isSuccess: false);
      }
      return;
    }
    app.showToast('Avatar saved to your profile');
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final hasChanges = _draft != _initial;

    return Scaffold(
      backgroundColor: tokens.canvas,
      body: Stack(
        children: [
          const AtomBackground(),
          SafeArea(
            child: Column(
              children: [
                // Top Bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => context.pop(),
                        icon: Icon(
                          LucideIcons.arrowLeft,
                          color: tokens.inkPrimary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'Customize Avatar',
                          style: app.fontStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: tokens.inkPrimary,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: _randomize,
                        borderRadius: BorderRadius.circular(9999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: tokens.accentSoft,
                            borderRadius: BorderRadius.circular(9999),
                            border: Border.all(color: tokens.accentBorder),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                LucideIcons.shuffle,
                                size: 14,
                                color: tokens.accentText,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Random',
                                style: app.fontStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: tokens.accentText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Live Preview Stage
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.surface,
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: tokens.surfaceBorder),
                    ),
                    child: Column(
                      children: [
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: SamayAvatarWidget(
                            key: ValueKey(_draft.hashCode),
                            config: _draft,
                            size: 138,
                            borderRadius: 42,
                            borderColor: tokens.accentBorder,
                            borderWidth: 2,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          app.profile.fullName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: app.fontStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: tokens.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${_draft.gender.displayLabel} • ${_draft.hairStyle.displayLabel} • ${_draft.shirtStyle.displayLabel}',
                          style: app.fontStyle(
                            fontSize: 12,
                            color: tokens.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Category Tabs (wrapped cleanly so all options stay visible without hidden horizontal scroll)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    alignment: WrapAlignment.center,
                    children: _CustomizerTab.values.map((t) {
                      final selected = _tab == t;
                      return GestureDetector(
                        onTap: () => setState(() => _tab = t),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: selected ? tokens.accent : tokens.surface,
                            borderRadius: BorderRadius.circular(9999),
                            border: Border.all(
                              color: selected
                                  ? tokens.accent
                                  : tokens.surfaceBorder,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                t.icon,
                                size: 13.5,
                                color: selected
                                    ? tokens.accentInk
                                    : tokens.inkSecondary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                t.label,
                                style: app.fontStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: selected
                                      ? tokens.accentInk
                                      : tokens.inkBody,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),

                // Active Controls Panel
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                    child: _buildCategoryControls(app, tokens),
                  ),
                ),

                // Bottom Save Bar
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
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
                          size: 15,
                          color: tokens.inkSecondary,
                        ),
                        label: Text(
                          'Demo Reset',
                          style: app.fontStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: tokens.inkSecondary,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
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
                          onPressed: _saving ? null : _save,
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
                            padding: const EdgeInsets.symmetric(vertical: 14),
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
    );
  }

  Widget _buildCategoryControls(AppController app, AppThemeTokens tokens) {
    switch (_tab) {
      case _CustomizerTab.gender:
        return _SectionCard(
          app: app,
          title: 'Choose Gender Presentation',
          subtitle:
              'Adjusts facial framing & brows. You can still mix any hairstyle or outfit freely.',
          child: Row(
            children: AvatarGender.values.map((g) {
              final selected = _draft.gender == g;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: g == AvatarGender.values.last ? 0 : 8,
                  ),
                  child: GestureDetector(
                    onTap: () {
                      // Suggest a matching default hair only if current hair isn't suggested for the new gender
                      var nextHair = _draft.hairStyle;
                      if (!nextHair.suggestedGenders.contains(g)) {
                        nextHair = AvatarHairStyle.values.firstWhere(
                          (h) => h.suggestedGenders.contains(g),
                          orElse: () => nextHair,
                        );
                      }
                      _updateDraft(
                        _draft.copyWith(gender: g, hairStyle: nextHair),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                        horizontal: 8,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? tokens.accentSoft
                            : tokens.surfaceElevated,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: selected
                              ? tokens.accent
                              : tokens.surfaceBorder,
                          width: selected ? 1.8 : 1,
                        ),
                      ),
                      child: Column(
                        children: [
                          SamayAvatarWidget(
                            config: _draft.copyWith(gender: g),
                            size: 54,
                            borderRadius: 16,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            g.displayLabel,
                            style: app.fontStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: selected
                                  ? tokens.accentText
                                  : tokens.inkPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        );

      case _CustomizerTab.skin:
        return _SectionCard(
          app: app,
          title: 'Skin Tone',
          subtitle: 'Pick your natural skin shade.',
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            children: AvatarConfig.skinPalette.map((opt) {
              final selected =
                  _draft.skinColor.toUpperCase() == opt.hex.toUpperCase();
              return _ColorSwatchTile(
                app: app,
                hex: opt.hex,
                label: opt.label,
                selected: selected,
                onTap: () => _updateDraft(_draft.copyWith(skinColor: opt.hex)),
              );
            }).toList(),
          ),
        );

      case _CustomizerTab.hair:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionCard(
              app: app,
              title: 'Hair Style',
              subtitle: 'All styles are unlocked regardless of gender preset.',
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.92,
                ),
                itemCount: AvatarHairStyle.values.length,
                itemBuilder: (context, index) {
                  final style = AvatarHairStyle.values[index];
                  final selected = _draft.hairStyle == style;
                  return GestureDetector(
                    onTap: () =>
                        _updateDraft(_draft.copyWith(hairStyle: style)),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: selected
                            ? tokens.accentSoft
                            : tokens.surfaceElevated,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: selected
                              ? tokens.accent
                              : tokens.surfaceBorder,
                          width: selected ? 1.8 : 1,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SamayAvatarWidget(
                            config: _draft.copyWith(hairStyle: style),
                            size: 46,
                            borderRadius: 14,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            style.displayLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: app.fontStyle(
                              fontSize: 11,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: selected
                                  ? tokens.accentText
                                  : tokens.inkPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            _SectionCard(
              app: app,
              title: 'Hair Color',
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                children: AvatarConfig.hairPalette.map((opt) {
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
                }).toList(),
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
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: AvatarShirtStyle.values.map((style) {
                  final selected = _draft.shirtStyle == style;
                  return ChoiceChip(
                    label: Text(
                      style.displayLabel,
                      style: app.fontStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: selected ? tokens.accentInk : tokens.inkPrimary,
                      ),
                    ),
                    selected: selected,
                    selectedColor: tokens.accent,
                    backgroundColor: tokens.surfaceElevated,
                    onSelected: (_) =>
                        _updateDraft(_draft.copyWith(shirtStyle: style)),
                  );
                }).toList(),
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
                spacing: 12,
                runSpacing: 12,
                children: AvatarConfig.shirtPalette.map((opt) {
                  final selected =
                      _draft.shirtColor.toUpperCase() == opt.hex.toUpperCase();
                  return _ColorSwatchTile(
                    app: app,
                    hex: opt.hex,
                    label: opt.label,
                    selected: selected,
                    onTap: () =>
                        _updateDraft(_draft.copyWith(shirtColor: opt.hex)),
                  );
                }).toList(),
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
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: AvatarEyeStyle.values.map((e) {
                  final selected = _draft.eyeStyle == e;
                  return ChoiceChip(
                    label: Text(
                      e.displayLabel,
                      style: app.fontStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: selected ? tokens.accentInk : tokens.inkPrimary,
                      ),
                    ),
                    selected: selected,
                    selectedColor: tokens.accent,
                    backgroundColor: tokens.surfaceElevated,
                    onSelected: (_) =>
                        _updateDraft(_draft.copyWith(eyeStyle: e)),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),
            _SectionCard(
              app: app,
              title: 'Expression / Mouth',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: AvatarMouthStyle.values.map((m) {
                  final selected = _draft.mouthStyle == m;
                  return ChoiceChip(
                    label: Text(
                      m.displayLabel,
                      style: app.fontStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: selected ? tokens.accentInk : tokens.inkPrimary,
                      ),
                    ),
                    selected: selected,
                    selectedColor: tokens.accent,
                    backgroundColor: tokens.surfaceElevated,
                    onSelected: (_) =>
                        _updateDraft(_draft.copyWith(mouthStyle: m)),
                  );
                }).toList(),
              ),
            ),
          ],
        );

      case _CustomizerTab.extras:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionCard(
              app: app,
              title: 'Accessories',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: AvatarAccessory.values.map((acc) {
                  final selected = _draft.accessory == acc;
                  return ChoiceChip(
                    label: Text(
                      acc.displayLabel,
                      style: app.fontStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: selected ? tokens.accentInk : tokens.inkPrimary,
                      ),
                    ),
                    selected: selected,
                    selectedColor: tokens.accent,
                    backgroundColor: tokens.surfaceElevated,
                    onSelected: (_) =>
                        _updateDraft(_draft.copyWith(accessory: acc)),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),
            _SectionCard(
              app: app,
              title: 'Backdrop Tint',
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                children: AvatarConfig.bgPalette.map((opt) {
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
                }).toList(),
              ),
            ),
          ],
        );
    }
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
    final tokens = app.tokens;
    return Container(
      padding: const EdgeInsets.all(16),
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
              style: app.fontStyle(fontSize: 12, color: tokens.inkSecondary),
            ),
          ],
          const SizedBox(height: 12),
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
    final tokens = app.tokens;
    final color = parseAvatarHex(hex, tokens.accent);
    final isLight = color.computeLuminance() > 0.6;

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 64,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 44,
              height: 44,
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
                      size: 18,
                      color: isLight ? const Color(0xFF0F172A) : Colors.white,
                    )
                  : null,
            ),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: app.fontStyle(
                fontSize: 10.5,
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
