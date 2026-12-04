import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/state/app_controller.dart';
import '../../core/widgets/auth_video_background.dart';
import '../../core/widgets/motion_primitives.dart';
import '../../core/widgets/network_status_dot.dart';
import '../../core/widgets/samay_logo.dart';
import '../../core/widgets/study_illustrations.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _resetEmailCtrl = TextEditingController();

  bool _obscurePassword = true;
  bool _forgotMode = false;
  bool _loading = false;
  String? _errorText;
  String? _resetSuccessText;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _resetEmailCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSignIn(AppController app) async {
    final email = _emailCtrl.text.trim();
    final pass = _passwordCtrl.text;
    if (email.isEmpty || pass.isEmpty) {
      setState(() => _errorText = 'Enter your email and password.');
      return;
    }
    setState(() {
      _loading = true;
      _errorText = null;
    });
    final err = await app.signInWithEmail(email, pass);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _errorText = err;
    });
  }

  Future<void> _handleForgot(AppController app) async {
    final email = _resetEmailCtrl.text.trim();
    if (email.isEmpty) {
      setState(() => _errorText = 'Enter your university email address.');
      return;
    }
    setState(() {
      _loading = true;
      _errorText = null;
      _resetSuccessText = null;
    });
    final err = await app.resetPasswordForEmail(email);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (err != null) {
        _errorText = err;
      } else {
        _resetSuccessText =
            'Password reset link sent to $email. Check your inbox.';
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
                      // Top Bar
                      Row(
                        children: [
                          const NetworkStatusDot(size: 9),
                          const SizedBox(width: 8),
                          const SamayLogo(size: 30),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: tokens.chipFill,
                              borderRadius: BorderRadius.circular(9999),
                              border: Border.all(color: tokens.chipBorder),
                            ),
                            child: Text(
                              'SAMAY',
                              style: app.fontStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: tokens.inkPrimary,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      // Header Row
                      MotionReveal(
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _forgotMode
                                        ? 'Reset password'
                                        : 'Welcome back',
                                    style: app.fontStyle(
                                      fontSize: 30,
                                      fontWeight: FontWeight.w700,
                                      color: tokens.inkPrimary,
                                      letterSpacing: -0.4,
                                      height: 1.15,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    _forgotMode
                                        ? 'We will email a recovery link'
                                        : 'Deadlines, attendance & class notes in one place',
                                    style: app.fontStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: tokens.inkBody,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            const CartoonStudyOwl(size: 64),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      // Card
                      MotionReveal(
                        delay: const Duration(milliseconds: 60),
                        child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: tokens.surface,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: tokens.surfaceBorder),
                          ),
                        child: _forgotMode
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (_errorText != null) ...[
                                    _ErrorBanner(
                                      text: _errorText!,
                                      app: app,
                                    ),
                                    const SizedBox(height: 12),
                                  ],
                                  if (_resetSuccessText != null) ...[
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: tokens.completedStatus.bg,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: tokens.completedStatus.border,
                                        ),
                                      ),
                                      child: Text(
                                        _resetSuccessText!,
                                        style: app.fontStyle(
                                          fontSize: 12.5,
                                          color: tokens.completedStatus.text,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                  ],
                                  Text(
                                    'University Email',
                                    style: app.fontStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: tokens.inkSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: _resetEmailCtrl,
                                    keyboardType: TextInputType.emailAddress,
                                    style: app.fontStyle(
                                      fontSize: 14,
                                      color: tokens.inkPrimary,
                                    ),
                                    decoration: _inputDeco(
                                      app,
                                      'you@univ.edu',
                                      LucideIcons.mail,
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
                                    onPressed: _loading
                                        ? null
                                        : () => _handleForgot(app),
                                    child: Text(
                                      _loading
                                          ? 'Sending...'
                                          : 'Send Reset Link',
                                      style: app.fontStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w600,
                                        color: tokens.accentInk,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  TextButton(
                                    onPressed: () => setState(() {
                                      _forgotMode = false;
                                      _errorText = null;
                                      _resetSuccessText = null;
                                    }),
                                    child: const Text('Back to Sign In'),
                                  ),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (_errorText != null) ...[
                                    _ErrorBanner(
                                      text: _errorText!,
                                      app: app,
                                    ),
                                    const SizedBox(height: 12),
                                  ],
                                  Text(
                                    'University Email',
                                    style: app.fontStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: tokens.inkSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: _emailCtrl,
                                    keyboardType: TextInputType.emailAddress,
                                    textInputAction: TextInputAction.next,
                                    style: app.fontStyle(
                                      fontSize: 14,
                                      color: tokens.inkPrimary,
                                    ),
                                    decoration: _inputDeco(
                                      app,
                                      'aarav.23cse@univ.edu',
                                      LucideIcons.mail,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Row(
                                    children: [
                                      Text(
                                        'Password',
                                        style: app.fontStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: tokens.inkSecondary,
                                        ),
                                      ),
                                      const Spacer(),
                                      GestureDetector(
                                        onTap: () => setState(() {
                                          _forgotMode = true;
                                          _errorText = null;
                                          _resetEmailCtrl.text =
                                              _emailCtrl.text;
                                        }),
                                        child: Text(
                                          'Forgot password?',
                                          style: app.fontStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: tokens.accentText,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: _passwordCtrl,
                                    obscureText: _obscurePassword,
                                    onSubmitted: (_) => _handleSignIn(app),
                                    style: app.fontStyle(
                                      fontSize: 14,
                                      color: tokens.inkPrimary,
                                    ),
                                    decoration: _inputDeco(
                                      app,
                                      '••••••••',
                                      LucideIcons.lock,
                                      suffix: IconButton(
                                        onPressed: () => setState(
                                          () => _obscurePassword =
                                              !_obscurePassword,
                                        ),
                                        icon: Icon(
                                          _obscurePassword
                                              ? LucideIcons.eye
                                              : LucideIcons.eyeOff,
                                          size: 16,
                                          color: tokens.inkMuted,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 22),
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
                                    onPressed: _loading
                                        ? null
                                        : () => _handleSignIn(app),
                                    child: _loading
                                        ? SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: tokens.accentInk,
                                            ),
                                          )
                                        : Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Text(
                                                'Sign In',
                                                style: app.fontStyle(
                                                  fontSize: 15.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: tokens.accentInk,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Icon(
                                                LucideIcons.arrowRight,
                                                size: 16,
                                                color: tokens.accentInk,
                                              ),
                                            ],
                                          ),
                                  ),
                                  const SizedBox(height: 12),
                                  OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: tokens.chipFill,
                                      minimumSize: const Size.fromHeight(50),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 16,
                                        horizontal: 20,
                                      ),
                                      side: BorderSide(
                                        color: tokens.surfaceBorder,
                                      ),
                                      shape: const StadiumBorder(),
                                    ),
                                    onPressed: () => context.push('/register'),
                                    child: Text(
                                      'New student? Register with Secret Room Code',
                                      textAlign: TextAlign.center,
                                      style: app.fontStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: tokens.inkPrimary,
                                      ),
                                    ),
                                  ),
                                ],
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

  InputDecoration _inputDeco(
    AppController app,
    String hint,
    IconData icon, {
    Widget? suffix,
  }) {
    final tokens = app.tokens;
    return InputDecoration(
      hintText: hint,
      hintStyle: app.fontStyle(fontSize: 14, color: tokens.inkMuted),
      prefixIcon: Icon(icon, size: 16, color: tokens.inkMuted),
      suffixIcon: suffix,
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.text, required this.app});
  final String text;
  final AppController app;

  @override
  Widget build(BuildContext context) {
    final tokens = app.tokens;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: tokens.urgentStatus.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.urgentStatus.border),
      ),
      child: Text(
        text,
        style: app.fontStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          color: tokens.urgentStatus.text,
        ),
      ),
    );
  }
}
