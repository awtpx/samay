import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../data/services/supabase_client_service.dart';
import '../../../domain/models/academic_models.dart';
import '../../core/state/app_controller.dart';
import '../../core/widgets/auth_video_background.dart';
import '../../core/widgets/motion_primitives.dart';
import '../../core/widgets/network_status_dot.dart';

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

  ClassRoom? _verifiedRoom;
  bool _verifying = false;
  bool _submitting = false;
  bool _obscurePassword = true;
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

  Future<void> _verifyCode(AppController app) async {
    final code = _roomCodeCtrl.text.trim().toUpperCase();
    if (code.isEmpty) {
      setState(() => _errorText = 'Enter your class Secret Room Code.');
      return;
    }
    setState(() {
      _verifying = true;
      _errorText = null;
    });
    try {
      final room = await app.verifyRoomCode(code);
      if (!mounted) return;
      setState(() {
        _verifying = false;
        _verifiedRoom = room;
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
        _errorText = extractErrorInfo(
          e,
          fallbackMessage: 'Could not verify room code. Please try again.',
        ).message;
      });
    }
  }

  Future<void> _submitRegister(AppController app) async {
    final room = _verifiedRoom;
    if (room == null) return;
    final name = _nameCtrl.text.trim().toUpperCase();
    final roll = _rollCtrl.text.trim().toUpperCase();
    final email = _emailCtrl.text.trim().toLowerCase();
    final pass = _passwordCtrl.text;

    if (name.isEmpty || roll.isEmpty || email.isEmpty || pass.length < 6) {
      setState(
        () => _errorText =
            'Fill all fields and use a password of at least 6 characters.',
      );
      return;
    }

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
    );
    if (!mounted) return;
    setState(() {
      _submitting = false;
      if (res.error != null) {
        _errorText = res.error;
      } else if (res.needsEmailConfirm) {
        _successText = 'Account created! Confirm your email and sign in.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;

    return Scaffold(
      backgroundColor: tokens.canvas,
      body: Stack(
        children: [
          const AuthVideoBackground(),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          InkWell(
                            onTap: () => context.canPop()
                                ? context.pop()
                                : context.go('/login'),
                            borderRadius: BorderRadius.circular(9999),
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: tokens.surface,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: tokens.surfaceBorder,
                                ),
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
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: tokens.surface.withValues(alpha: 0.9),
                                  borderRadius: BorderRadius.circular(9999),
                                  border: Border.all(
                                    color: tokens.surfaceBorder,
                                  ),
                                ),
                                child: Text(
                                  _verifiedRoom == null
                                      ? 'STEP 1 OF 2'
                                      : 'STEP 2 OF 2',
                                  style: app.fontStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: tokens.inkPrimary,
                                    letterSpacing: 1.4,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(
                            width: 40,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: NetworkStatusDot(size: 9),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      // 2-step progress indicator from Image 3
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 3,
                              decoration: BoxDecoration(
                                color: tokens.inkPrimary,
                                borderRadius: BorderRadius.circular(9999),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Container(
                              height: 3,
                              decoration: BoxDecoration(
                                color: _verifiedRoom != null
                                    ? tokens.inkPrimary
                                    : tokens.surfaceBorder,
                                borderRadius: BorderRadius.circular(9999),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Join your class room',
                        style: app.fontStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          color: tokens.inkPrimary,
                          letterSpacing: -0.45,
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (_errorText != null) ...[
                        Container(
                          padding: const EdgeInsets.all(11),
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
                        const SizedBox(height: 12),
                      ],
                      if (_successText != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: tokens.completedStatus.bg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: tokens.completedStatus.border,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _successText!,
                                style: app.fontStyle(
                                  fontSize: 13,
                                  color: tokens.completedStatus.text,
                                ),
                              ),
                              const SizedBox(height: 6),
                              TextButton(
                                onPressed: () => context.go('/login'),
                                child: const Text('Go to Sign In →'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      // Step 1: Room Code
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: tokens.surface,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: tokens.surfaceBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              '1. Room Code',
                              style: app.fontStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: tokens.inkPrimary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _roomCodeCtrl,
                                    textCapitalization:
                                        TextCapitalization.characters,
                                    decoration: InputDecoration(
                                      labelText: 'RoomCode',
                                      hintText: 'RoomCode',
                                      prefixIcon: Icon(
                                        LucideIcons.keyRound,
                                        size: 16,
                                        color: tokens.inkMuted,
                                      ),
                                      filled: true,
                                      fillColor: tokens.inputFill,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(16),
                                        borderSide: BorderSide(
                                          color: tokens.surfaceBorder,
                                        ),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(16),
                                        borderSide: BorderSide(
                                          color: tokens.surfaceBorder,
                                        ),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(16),
                                        borderSide: BorderSide(
                                          color: tokens.inkPrimary,
                                          width: 1.2,
                                        ),
                                      ),
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 14,
                                          ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: tokens.accent,
                                    foregroundColor: tokens.accentInk,
                                    minimumSize: const Size(98, 54),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 22,
                                      vertical: 16,
                                    ),
                                  ),
                                  onPressed: _verifying
                                      ? null
                                      : () => _verifyCode(app),
                                  child: Text(
                                    _verifying ? '...' : 'Verify',
                                  ),
                                ),
                              ],
                            ),
                            if (_verifiedRoom != null) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: tokens.completedStatus.bg,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: tokens.completedStatus.border,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      [
                                        _verifiedRoom!.roomName,
                                        if (_verifiedRoom!.semesterBadge.isNotEmpty)
                                          _verifiedRoom!.semesterBadge,
                                      ].join(' • '),
                                      style: app.fontStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: tokens.completedStatus.text,
                                      ),
                                    ),
                                    if (_verifiedRoom!.institutionLine.isNotEmpty)
                                      Text(
                                        _verifiedRoom!.institutionLine,
                                        style: app.fontStyle(
                                          fontSize: 11,
                                          color: tokens.completedStatus.text,
                                        ),
                                      ),
                                    if (_verifiedRoom!.classTeacher.isNotEmpty)
                                      Text(
                                        'Class Teacher: ${_verifiedRoom!.classTeacher}',
                                        style: app.fontStyle(
                                          fontSize: 11,
                                          color: tokens.completedStatus.text,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Step 2: Student Details
                      IgnorePointer(
                        ignoring: _verifiedRoom == null,
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 280),
                          curve: samayMotionCurve,
                          opacity: _verifiedRoom == null ? 0.5 : 1.0,
                          child: Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: tokens.surface,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: tokens.surfaceBorder),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  '2. Student Details',
                                  style: app.fontStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: tokens.inkPrimary,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                TextField(
                                  controller: _nameCtrl,
                                  textCapitalization:
                                      TextCapitalization.characters,
                                  decoration: _deco(app, 'Full Name'),
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: _rollCtrl,
                                  textCapitalization:
                                      TextCapitalization.characters,
                                  decoration: _deco(app, 'Roll Number'),
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: _emailCtrl,
                                  keyboardType: TextInputType.emailAddress,
                                  decoration: _deco(app, 'University Email'),
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: _passwordCtrl,
                                  obscureText: _obscurePassword,
                                  decoration: _deco(app, 'Password (min 6)').copyWith(
                                    suffixIcon: IconButton(
                                      onPressed: () => setState(
                                        () => _obscurePassword =
                                            !_obscurePassword,
                                      ),
                                      icon: Icon(
                                        _obscurePassword
                                            ? LucideIcons.eye
                                            : LucideIcons.eyeOff,
                                        size: 16,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 20),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: tokens.accent,
                                    foregroundColor: tokens.accentInk,
                                    minimumSize: const Size.fromHeight(62),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 28,
                                      vertical: 22,
                                    ),
                                    shape: const StadiumBorder(),
                                  ),
                                  onPressed: _submitting
                                      ? null
                                      : () => _submitRegister(app),
                                  child: Text(
                                    _submitting
                                        ? 'Creating Account...'
                                        : 'Create Account',
                                    style: app.fontStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w600,
                                      color: tokens.accentInk,
                                    ),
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
              ),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _deco(AppController app, String label) {
    final tokens = app.tokens;
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: tokens.inputFill,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: tokens.surfaceBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: tokens.surfaceBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: tokens.inkPrimary, width: 1.2),
      ),
    );
  }
}
