import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/state/app_controller.dart';
import '../../core/widgets/motion_primitives.dart';
import '../../core/widgets/network_status_dot.dart';
import 'samay_auth_theme.dart';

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

  static const String _emailHint = 'you@university.edu';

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

  void _enterForgotMode() {
    setState(() {
      _forgotMode = true;
      _errorText = null;
      _resetSuccessText = null;
      _resetEmailCtrl.text = _emailCtrl.text.trim();
    });
  }

  void _exitForgotMode() {
    setState(() {
      _forgotMode = false;
      _errorText = null;
      _resetSuccessText = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();

    return SamayAuthScaffold(
      beamHeight: SamayAuthTokens.loginBeamHeight,
      compactBeam: false,
      sheetTopPadding: 28,
      topBar: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: const Color(0x990A0B0F),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: SamayAuthTokens.inputBorder),
            ),
            child: Image.asset(
              'assets/images/samay-logo.png',
              fit: BoxFit.contain,
              color: SamayAuthTokens.inkPrimary,
              colorBlendMode: BlendMode.srcIn,
              filterQuality: FilterQuality.high,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'Samay',
            style: SamayAuthTokens.labelLg(color: SamayAuthTokens.inkText),
          ),
          const Spacer(),
          const NetworkStatusDot(size: 8),
        ],
      ),
      body: MotionReveal(
        duration: const Duration(milliseconds: 240),
        offsetY: 8,
        child: _forgotMode ? _buildForgotBody(app) : _buildSignInBody(app),
      ),
      footer: _buildFooter(),
    );
  }

  Widget _buildSignInBody(AppController app) {
    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Welcome back', style: SamayAuthTokens.headlineLg()),
          const SizedBox(height: 6),
          Text(
            'Sign in to sync your deadlines, timetable, and attendance.',
            style: SamayAuthTokens.bodySm(),
          ),
          const SizedBox(height: 24),
          if (_errorText != null) ...[
            SamayAuthBanner(text: _errorText!),
            const SizedBox(height: 14),
          ],
          SamayAuthTextField(
            label: 'University Email',
            controller: _emailCtrl,
            hintText: _emailHint,
            prefixIcon: LucideIcons.mail,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            enabled: !_loading,
          ),
          const SizedBox(height: 14),
          SamayAuthTextField(
            label: 'Password',
            controller: _passwordCtrl,
            hintText: 'Enter your password',
            prefixIcon: LucideIcons.lock,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            enabled: !_loading,
            onSubmitted: (_) => _handleSignIn(app),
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
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: InkWell(
              onTap: _loading ? null : _enterForgotMode,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Text(
                  'Forgot password?',
                  style: SamayAuthTokens.labelSm(
                    color: SamayAuthTokens.inkSecondary,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SamayAuthPrimaryButton(
            label: 'Sign In',
            loading: _loading,
            onPressed: () => _handleSignIn(app),
          ),
        ],
      ),
    );
  }

  Widget _buildForgotBody(AppController app) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Reset password', style: SamayAuthTokens.headlineLg()),
        const SizedBox(height: 6),
        Text('We will email a recovery link', style: SamayAuthTokens.bodySm()),
        const SizedBox(height: 24),
        if (_errorText != null) ...[
          SamayAuthBanner(text: _errorText!),
          const SizedBox(height: 14),
        ],
        if (_resetSuccessText != null) ...[
          SamayAuthBanner(text: _resetSuccessText!, isSuccess: true),
          const SizedBox(height: 14),
        ],
        SamayAuthTextField(
          label: 'University Email',
          controller: _resetEmailCtrl,
          hintText: _emailHint,
          prefixIcon: LucideIcons.mail,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.email],
          enabled: !_loading,
          onSubmitted: (_) => _handleForgot(app),
        ),
        const SizedBox(height: 20),
        SamayAuthPrimaryButton(
          label: _loading ? 'Sending...' : 'Send Reset Link',
          loading: _loading,
          onPressed: () => _handleForgot(app),
        ),
        const SizedBox(height: 10),
        Center(
          child: TextButton(
            onPressed: _loading ? null : _exitForgotMode,
            style: TextButton.styleFrom(
              foregroundColor: SamayAuthTokens.inkSecondary,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
            child: Text(
              'Back to Sign In',
              style: SamayAuthTokens.labelMd(
                color: SamayAuthTokens.inkSecondary,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFooter() {
    if (_forgotMode) {
      return const SizedBox.shrink();
    }
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      children: [
        Text('New to Samay?', style: SamayAuthTokens.bodySm()),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => context.push('/register'),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Text(
              'Create account',
              style: SamayAuthTokens.labelMd(color: SamayAuthTokens.inkPrimary),
            ),
          ),
        ),
      ],
    );
  }
}
