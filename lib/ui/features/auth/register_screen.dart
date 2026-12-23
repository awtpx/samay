import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../data/services/supabase_client_service.dart';
import '../../../domain/models/academic_models.dart';
import '../../core/state/app_controller.dart';
import '../../core/widgets/motion_primitives.dart';
import '../../core/widgets/network_status_dot.dart';
import '../profile/avatar_customizer_screen.dart';
import 'samay_auth_theme.dart';

/// Pure validation helper for `/register` Step 2 student details.
/// Returns `null` when all fields are valid, or a user-facing error message.
String? validateRegistrationDetails({
  required String fullName,
  required String rollNumber,
  required String email,
  required String password,
}) {
  if (fullName.trim().isEmpty ||
      rollNumber.trim().isEmpty ||
      email.trim().isEmpty) {
    return 'Fill in your name, roll number, and email.';
  }
  final cleanEmail = email.trim();
  if (!cleanEmail.contains('@') ||
      !cleanEmail.contains('.') ||
      cleanEmail.startsWith('@') ||
      cleanEmail.endsWith('.') ||
      cleanEmail.contains(' ')) {
    return 'Enter a valid university email address.';
  }
  if (password.length < 6) {
    return 'Use a password of at least 6 characters.';
  }
  return null;
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _roomCodeCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _rollCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  int _step = 1; // 1 = Room Code, 2 = Student Details, 3 = Customize Avatar
  ClassRoom? _verifiedRoom;
  AvatarConfig? _starterAvatar;
  AvatarConfig? _avatarDraft;

  bool _verifying = false;
  bool _submitting = false;
  bool _obscurePassword = true;
  bool _roomCodeInvalid = false;
  String? _errorText;
  String? _successText;

  @override
  void dispose() {
    _roomCodeCtrl.dispose();
    _nameCtrl.dispose();
    _rollCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _ensureStarterAvatar() {
    if (_starterAvatar != null && _avatarDraft != null) return;
    final seedEmail = _emailCtrl.text.trim().toLowerCase();
    final seedRoll = _rollCtrl.text.trim().toUpperCase();
    final seed = seedEmail.isNotEmpty
        ? seedEmail
        : (seedRoll.isNotEmpty ? seedRoll : 'samay-new-student');
    final starter = AvatarConfig.demoForSeed(seed);
    _starterAvatar = starter;
    _avatarDraft = starter;
  }

  Future<void> _verifyCode(AppController app) async {
    final code = _roomCodeCtrl.text.trim().toUpperCase();
    if (code.isEmpty) {
      setState(() {
        _roomCodeInvalid = true;
        _errorText = 'Enter your class Secret Room Code.';
      });
      return;
    }
    setState(() {
      _verifying = true;
      _roomCodeInvalid = false;
      _errorText = null;
    });
    try {
      final room = await app.verifyRoomCode(code);
      if (!mounted) return;
      setState(() {
        _verifying = false;
        _verifiedRoom = room;
        _roomCodeInvalid = room == null;
        if (room == null) {
          _errorText = 'Invalid room code. Ask your Admin or CR.';
        }
      });
    } catch (e) {
      if (!mounted) return;
      if (isNetworkError(e)) {
        app.connectivity.checkNow();
      }
      setState(() {
        _verifying = false;
        _roomCodeInvalid = true;
        _errorText = extractErrorInfo(
          e,
          fallbackMessage: 'Could not verify room code. Please try again.',
        ).message;
      });
    }
  }

  void _advanceToStep2() {
    if (_verifiedRoom == null) {
      setState(() {
        _roomCodeInvalid = true;
        _errorText = 'Verify your class room code first.';
      });
      return;
    }
    setState(() {
      _errorText = null;
      _step = 2;
    });
  }

  void _advanceToStep3() {
    final validationErr = validateRegistrationDetails(
      fullName: _nameCtrl.text,
      rollNumber: _rollCtrl.text,
      email: _emailCtrl.text,
      password: _passwordCtrl.text,
    );
    if (validationErr != null) {
      setState(() => _errorText = validationErr);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _errorText = null;
      _ensureStarterAvatar();
      _step = 3;
    });
  }

  void _handleBack() {
    if (_submitting) return;
    if (_step == 3 && _successText == null) {
      setState(() {
        _errorText = null;
        _step = 2;
      });
      return;
    }
    if (_step == 2) {
      setState(() {
        _errorText = null;
        _step = 1;
      });
      return;
    }
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/login');
    }
  }

  Future<void> _submitRegister(
    AppController app, {
    required AvatarConfig chosenAvatar,
  }) async {
    final room = _verifiedRoom;
    if (room == null) {
      setState(() {
        _step = 1;
        _roomCodeInvalid = true;
        _errorText = 'Verify your class room code first.';
      });
      return;
    }

    final validationErr = validateRegistrationDetails(
      fullName: _nameCtrl.text,
      rollNumber: _rollCtrl.text,
      email: _emailCtrl.text,
      password: _passwordCtrl.text,
    );
    if (validationErr != null) {
      setState(() {
        _step = 2;
        _errorText = validationErr;
      });
      return;
    }

    final name = _nameCtrl.text.trim().toUpperCase();
    final roll = _rollCtrl.text.trim().toUpperCase();
    final email = _emailCtrl.text.trim().toLowerCase();
    final pass = _passwordCtrl.text;

    setState(() {
      _submitting = true;
      _errorText = null;
    });

    final res = await app.signUpWithEmail(
      email: email,
      password: pass,
      fullName: name,
      rollNumber: roll,
      roomCode: room.secretCode,
      initialAvatar: chosenAvatar,
    );
    if (!mounted) return;
    setState(() {
      _submitting = false;
      if (res.error != null) {
        _errorText = res.error;
        final lower = res.error!.toLowerCase();
        if (lower.contains('room code') || lower.contains('invalid room')) {
          _roomCodeInvalid = true;
          _step = 1;
        } else {
          // Keep user's edited avatar in memory and send them back to Step 2
          // so email/credential errors are immediately actionable.
          _step = 2;
        }
      } else if (res.needsEmailConfirm) {
        _successText = 'Account created! Confirm your email and sign in.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final isVerified = _verifiedRoom != null;

    return PopScope(
      canPop: _step == 1 && !_submitting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: SamayAuthScaffold(
        beamHeight: _step == 3 ? 104.0 : SamayAuthTokens.registerBeamHeight,
        compactBeam: true,
        enableSheetBlur: _step != 3,
        sheetTopPadding: _step == 3 ? 18 : 22,
        topBar: Row(
          children: [
            SamayAuthCircleIconButton(
              icon: LucideIcons.arrowLeft,
              semanticLabel: _step == 1 ? 'Back to Sign In' : 'Back',
              onTap: _handleBack,
            ),
            Expanded(
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xB30A0B0F),
                    borderRadius: BorderRadius.circular(
                      SamayAuthTokens.pillRadius,
                    ),
                    border: Border.all(color: SamayAuthTokens.inputBorder),
                  ),
                  child: Text(
                    'STEP $_step OF 3',
                    style: SamayAuthTokens.monoSm(
                      color: _step == 3 || isVerified
                          ? SamayAuthTokens.verified
                          : SamayAuthTokens.inkText,
                    ).copyWith(fontSize: 10.5, letterSpacing: 1.2),
                  ),
                ),
              ),
            ),
            const SizedBox(
              width: 38,
              child: Align(
                alignment: Alignment.centerRight,
                child: NetworkStatusDot(size: 8),
              ),
            ),
          ],
        ),
        body: MotionReveal(
          key: ValueKey('register_step_$_step'),
          duration: const Duration(milliseconds: 220),
          offsetY: 8,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 3-segment OLED progress bar.
              Row(
                children: [
                  for (var seg = 1; seg <= 3; seg++) ...[
                    Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                        height: 3,
                        decoration: BoxDecoration(
                          color: _step >= seg
                              ? SamayAuthTokens.inkPrimary
                              : SamayAuthTokens.inputBorder,
                          borderRadius: BorderRadius.circular(
                            SamayAuthTokens.pillRadius,
                          ),
                        ),
                      ),
                    ),
                    if (seg < 3) const SizedBox(width: 8),
                  ],
                ],
              ),
              const SizedBox(height: 18),
              Text(
                _step == 3 ? 'Customize your avatar' : 'Create your account',
                style: SamayAuthTokens.headlineMd(),
              ),
              const SizedBox(height: 4),
              Text(switch (_step) {
                1 => 'Verify your class room code to get started.',
                2 => 'Enter your student details to finish setup.',
                _ => 'Personalize how you appear in chat and your room.',
              }, style: SamayAuthTokens.bodySm()),
              const SizedBox(height: 18),
              if (_errorText != null) ...[
                SamayAuthBanner(text: _errorText!),
                const SizedBox(height: 14),
              ],
              if (_successText != null) ...[
                SamayAuthBanner(
                  text: _successText!,
                  isSuccess: true,
                  trailing: TextButton(
                    onPressed: () => context.go('/login'),
                    style: TextButton.styleFrom(
                      foregroundColor: SamayAuthTokens.verified,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'Go to Sign In →',
                      style: SamayAuthTokens.labelMd(
                        color: SamayAuthTokens.verified,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              if (_step == 1)
                _buildStep1(app, isVerified)
              else if (_step == 2)
                _buildStep2()
              else if (_successText == null)
                _buildStep3(app),
            ],
          ),
        ),
        footer: _step == 3
            ? const SizedBox.shrink()
            : Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                children: [
                  Text(
                    'Already have an account?',
                    style: SamayAuthTokens.bodySm(),
                  ),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () =>
                        context.canPop() ? context.pop() : context.go('/login'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 4,
                        horizontal: 2,
                      ),
                      child: Text(
                        'Sign in',
                        style: SamayAuthTokens.labelMd(
                          color: SamayAuthTokens.inkPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
        pinnedFooter: _buildPinnedFooter(app, isVerified),
      ),
    );
  }

  Widget? _buildPinnedFooter(AppController app, bool isVerified) {
    if (_step == 1 && isVerified) {
      return SamayAuthPrimaryButton(
        label: 'Continue',
        onPressed: _advanceToStep2,
      );
    }
    if (_step == 2) {
      return SamayAuthPrimaryButton(
        label: 'Next: Customize Avatar',
        onPressed: _advanceToStep3,
      );
    }
    if (_step == 3 && _successText == null) {
      final chosen = _avatarDraft ?? _starterAvatar ?? AvatarConfig.demoForSeed('samay');
      final starter = _starterAvatar ?? AvatarConfig.demoForSeed('samay');
      return Row(
        children: [
          SizedBox(
            height: 52,
            child: OutlinedButton(
              onPressed: _submitting
                  ? null
                  : () => _submitRegister(app, chosenAvatar: starter),
              style: OutlinedButton.styleFrom(
                foregroundColor: SamayAuthTokens.inkSecondary,
                side: const BorderSide(color: SamayAuthTokens.inputBorder),
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 20),
              ),
              child: Text(
                'Skip',
                style: SamayAuthTokens.labelMd(
                  color: SamayAuthTokens.inkSecondary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SamayAuthPrimaryButton(
              label: _submitting ? 'Creating Account...' : 'Create Account',
              loading: _submitting,
              onPressed: () => _submitRegister(app, chosenAvatar: chosen),
            ),
          ),
        ],
      );
    }
    return null;
  }

  Widget _buildStep1(AppController app, bool isVerified) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: SamayAuthTextField(
                label: 'Room Code',
                controller: _roomCodeCtrl,
                hintText: 'Enter room code',
                prefixIcon: LucideIcons.keyRound,
                mono: true,
                hasError: _roomCodeInvalid,
                isVerified: isVerified,
                enabled: !_verifying && !_submitting,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _verifyCode(app),
                onChanged: (val) {
                  final normalized = val.trim().toUpperCase();
                  if (_roomCodeInvalid ||
                      (_verifiedRoom != null &&
                          normalized !=
                              _verifiedRoom!.secretCode.toUpperCase())) {
                    setState(() {
                      _roomCodeInvalid = false;
                      if (_verifiedRoom != null &&
                          normalized !=
                              _verifiedRoom!.secretCode.toUpperCase()) {
                        _verifiedRoom = null;
                      }
                    });
                  }
                },
                suffix: isVerified
                    ? const Padding(
                        padding: EdgeInsets.only(right: 12),
                        child: Icon(
                          LucideIcons.circleCheck,
                          size: 16,
                          color: SamayAuthTokens.verified,
                        ),
                      )
                    : null,
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 48,
              child: MotionPressable(
                enabled: !_verifying && !_submitting,
                pressedScale: 0.96,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: isVerified
                        ? SamayAuthTokens.surfaceContainer
                        : SamayAuthTokens.primary,
                    foregroundColor: isVerified
                        ? SamayAuthTokens.verified
                        : SamayAuthTokens.onPrimary,
                    disabledBackgroundColor: SamayAuthTokens.primaryDisabled,
                    elevation: 0,
                    minimumSize: const Size(86, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    shape: const StadiumBorder(),
                    side: isVerified
                        ? const BorderSide(
                            color: SamayAuthTokens.verifiedBorder,
                          )
                        : BorderSide.none,
                  ),
                  onPressed: _verifying || _submitting
                      ? null
                      : () => _verifyCode(app),
                  child: _verifying
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: SamayAuthTokens.onPrimary,
                          ),
                        )
                      : Text(
                          isVerified ? 'Verified' : 'Verify',
                          style: SamayAuthTokens.labelMd(
                            color: isVerified
                                ? SamayAuthTokens.verified
                                : SamayAuthTokens.onPrimary,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
        if (_verifiedRoom != null) ...[
          const SizedBox(height: 14),
          _VerifiedRoomCard(room: _verifiedRoom!),
        ],
      ],
    );
  }

  Widget _buildStep2() {
    final room = _verifiedRoom;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (room != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: SamayAuthTokens.verifiedBg,
              borderRadius: BorderRadius.circular(SamayAuthTokens.cardRadius),
              border: Border.all(color: SamayAuthTokens.verifiedBorder),
            ),
            child: Row(
              children: [
                const Icon(
                  LucideIcons.circleCheck,
                  size: 14,
                  color: SamayAuthTokens.verified,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    [
                      room.roomName,
                      if (room.semesterBadge.trim().isNotEmpty)
                        room.semesterBadge.trim(),
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: SamayAuthTokens.labelSm(
                      color: SamayAuthTokens.verified,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () => setState(() {
                    _errorText = null;
                    _step = 1;
                  }),
                  child: Text(
                    'Change',
                    style: SamayAuthTokens.labelSm(
                      color: SamayAuthTokens.inkSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        SamayAuthTextField(
          label: 'Full Name',
          controller: _nameCtrl,
          hintText: 'Your full name',
          prefixIcon: LucideIcons.user,
          textCapitalization: TextCapitalization.characters,
          textInputAction: TextInputAction.next,
          enabled: !_submitting,
        ),
        const SizedBox(height: 14),
        SamayAuthTextField(
          label: 'Roll Number',
          controller: _rollCtrl,
          hintText: 'Enter your roll number',
          prefixIcon: LucideIcons.idCard,
          mono: true,
          textCapitalization: TextCapitalization.characters,
          textInputAction: TextInputAction.next,
          enabled: !_submitting,
        ),
        const SizedBox(height: 14),
        SamayAuthTextField(
          label: 'University Email',
          controller: _emailCtrl,
          hintText: 'you@university.edu',
          prefixIcon: LucideIcons.mail,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          enabled: !_submitting,
        ),
        const SizedBox(height: 14),
        SamayAuthTextField(
          label: 'Password (min 6)',
          controller: _passwordCtrl,
          hintText: 'Create a password',
          prefixIcon: LucideIcons.lock,
          obscureText: _obscurePassword,
          textInputAction: TextInputAction.done,
          enabled: !_submitting,
          onSubmitted: (_) => _advanceToStep3(),
          suffix: IconButton(
            tooltip: _obscurePassword ? 'Show password' : 'Hide password',
            onPressed: () =>
                setState(() => _obscurePassword = !_obscurePassword),
            icon: Icon(
              _obscurePassword ? LucideIcons.eye : LucideIcons.eyeOff,
              size: 16,
              color: SamayAuthTokens.inkSecondary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStep3(AppController app) {
    _ensureStarterAvatar();
    return AvatarCustomizerScreen(
      embedded: true,
      darkChrome: true,
      showInlineActions: false,
      initialConfig: _avatarDraft ?? _starterAvatar,
      displayName: _nameCtrl.text.trim().toUpperCase(),
      confirmLabel: _submitting ? 'Creating Account...' : 'Create Account',
      busy: _submitting,
      onConfigChanged: (cfg) => _avatarDraft = cfg,
      onConfirm: (cfg) {
        _avatarDraft = cfg;
        _submitRegister(app, chosenAvatar: cfg);
      },
    );
  }
}

/// Stitch mint-tinted verified room-code preview card displaying every
/// available field from `verify_room_code`.
class _VerifiedRoomCard extends StatelessWidget {
  const _VerifiedRoomCard({required this.room});

  final ClassRoom room;

  @override
  Widget build(BuildContext context) {
    final secSemParts = <String>[
      if (room.section.trim().isNotEmpty)
        'Section ${room.section.trim().toUpperCase()}',
      if (room.semesterBadge.trim().isNotEmpty) room.semesterBadge.trim(),
    ];

    final metaItems = <({String label, String value, bool mono})>[
      (label: 'Room', value: room.roomName, mono: false),
      if (room.university.trim().isNotEmpty)
        (label: 'University', value: room.university.trim(), mono: false),
      if (room.department.trim().isNotEmpty)
        (label: 'Department', value: room.department.trim(), mono: false),
      if (secSemParts.isNotEmpty)
        (
          label: 'Section / Semester',
          value: secSemParts.join(' · '),
          mono: true,
        ),
      if (room.classTeacher.trim().isNotEmpty)
        (label: 'Class Teacher', value: room.classTeacher.trim(), mono: false),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: SamayAuthTokens.verifiedBg,
        borderRadius: BorderRadius.circular(SamayAuthTokens.cardRadius),
        border: Border.all(color: SamayAuthTokens.verifiedBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                LucideIcons.circleCheck,
                size: 16,
                color: SamayAuthTokens.verified,
              ),
              const SizedBox(width: 8),
              Text(
                'Room verified',
                style: SamayAuthTokens.labelSm(color: SamayAuthTokens.verified),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Builder(
            builder: (context) {
              final maxCardInner = (MediaQuery.sizeOf(context).width.clamp(
                    280.0,
                    430.0,
                  ) -
                  68.0);
              final cellWidth = ((maxCardInner - 16) / 2).clamp(
                100.0,
                double.infinity,
              );
              return Wrap(
                spacing: 16,
                runSpacing: 8,
                children: [
                  for (final item in metaItems)
                    SizedBox(
                      width: metaItems.length == 1 ? maxCardInner : cellWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.label,
                            style: SamayAuthTokens.labelSm(
                              color: SamayAuthTokens.inkSecondary,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            item.value,
                            style: item.mono
                                ? SamayAuthTokens.monoSm(
                                    color: SamayAuthTokens.inkPrimary,
                                  )
                                : SamayAuthTokens.labelMd(
                                    color: SamayAuthTokens.inkPrimary,
                                  ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
