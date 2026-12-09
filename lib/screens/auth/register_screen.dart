import 'package:flutter/material.dart';

import '../../services/security_utils.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/smooth_transitions.dart';
import '../learner/security_policy_screen.dart';

class RegisterScreen extends StatefulWidget {
  final AppState appState;

  const RegisterScreen({super.key, required this.appState});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _agree = false;
  bool _obscurePassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  bool get _isValid {
    final checks = SecurityUtils.checkPasswordRules(_passwordController.text);
    return _nameController.text.trim().isNotEmpty &&
        SecurityUtils.isValidEmail(_emailController.text) &&
        checks.allPassed &&
        _passwordController.text == _confirmPasswordController.text &&
        _agree;
  }

  Future<void> _createAccount() async {
    if (!_isValid || _isLoading) return;
    setState(() => _isLoading = true);
    final ok = await widget.appState.registerWithEmailPassword(
      name: _nameController.text.trim(),
      email: _emailController.text.trim(),
      password: _passwordController.text,
    );
    if (!mounted) return;
    setState(() => _isLoading = false);
    if (ok) {
      Navigator.pushNamedAndRemoveUntil(context, '/', (route) => false);
    }
  }

  Future<void> _handleGoogleSignIn() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    final role = await widget.appState.signInWithGoogle();
    if (!mounted) return;
    setState(() => _isLoading = false);
    if (role != null) {
      Navigator.pushNamedAndRemoveUntil(context, '/', (route) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: AppTheme.pastelPageBackground,
        child: SafeArea(
          child: Column(
            children: [
              // Top Bar on Luminous Blue Gradient
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
                child: Row(
                  children: [
                    if (Navigator.canPop(context))
                      InkWell(
                        onTap: () => Navigator.pop(context),
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppTheme.glassFill(context, opacity: 0.85),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppTheme.glassBorder(context),
                            ),
                          ),
                          child: Icon(
                            Icons.arrow_back,
                            color: AppTheme.textPrimary(context),
                            size: 20,
                          ),
                        ),
                      )
                    else
                      const SizedBox(width: 40),
                    Expanded(
                      child: Text(
                        'Create account',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppTheme.textPrimary(context),
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 40),
                  ],
                ),
              ),

              // Glassmorphic Rounded Card Form Body
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
                  child: FadeSlideIn(
                    duration: const Duration(milliseconds: 360),
                    offsetY: 18,
                    child: GlassCard(
                      padding: const EdgeInsets.all(22),
                      borderRadius: 28,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Full name *',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary(context),
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _nameController,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              hintText: 'Your name',
                              prefixIcon: Icon(
                                Icons.person_outline_rounded,
                                size: 19,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          Text(
                            'Email *',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary(context),
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              hintText: 'you@example.com',
                              prefixIcon: Icon(Icons.email_outlined, size: 19),
                            ),
                          ),
                          const SizedBox(height: 14),

                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Password *',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary(context),
                                ),
                              ),
                              TextButton(
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: const Size(44, 28),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: Text(
                                  _obscurePassword ? 'Show' : 'Hide',
                                  style: const TextStyle(
                                    color: AppColors.primaryPurple,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            autocorrect: false,
                            enableSuggestions: false,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              hintText: '8+ chars, upper, lower, digit & symbol',
                              prefixIcon: Icon(
                                Icons.lock_outline_rounded,
                                size: 19,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          _PasswordRuleRow(
                            checks: SecurityUtils.checkPasswordRules(
                              _passwordController.text,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Confirm password *',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary(context),
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _confirmPasswordController,
                            obscureText: _obscurePassword,
                            autocorrect: false,
                            enableSuggestions: false,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              hintText: 'Re-enter password',
                              prefixIcon: const Icon(
                                Icons.lock_reset_rounded,
                                size: 19,
                              ),
                              errorText:
                                  _confirmPasswordController.text.isNotEmpty &&
                                      _confirmPasswordController.text !=
                                          _passwordController.text
                                  ? 'Passwords do not match'
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Recreating a deleted profile? Use its existing password. If you have forgotten it, reset it from the sign-in screen first.',
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 12,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 14),

                          InkWell(
                            onTap: () => setState(() => _agree = !_agree),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Checkbox(
                                  value: _agree,
                                  onChanged: (v) =>
                                      setState(() => _agree = v ?? false),
                                  activeColor: AppColors.primaryPurple,
                                ),
                                const Expanded(
                                  child: Padding(
                                    padding: EdgeInsets.only(top: 10),
                                    child: Text(
                                      'I agree to the terms, security rules, and my contributions being stored and reviewed by Subanen speakers.',
                                      style: TextStyle(
                                        fontSize: 13,
                                        height: 1.4,
                                        color: AppColors.textBody,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        const SecurityPolicyScreen(),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.shield_outlined, size: 16),
                              label: const Text('Read Security & Privacy Rules'),
                            ),
                          ),
                          const SizedBox(height: 18),

                          SizedBox(
                            height: 52,
                            child: ElevatedButton(
                              onPressed: (_isValid && !_isLoading)
                                  ? _createAccount
                                  : null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryPurple,
                                disabledBackgroundColor: AppColors.borderLight,
                                foregroundColor: Colors.white,
                                disabledForegroundColor: AppColors.textMuted,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                elevation: 0,
                              ),
                              child: _isLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text(
                                      'Sign up',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 12),

                          SizedBox(
                            height: 52,
                            child: OutlinedButton(
                              onPressed: _isLoading
                                  ? null
                                  : _handleGoogleSignIn,
                              style: OutlinedButton.styleFrom(
                                backgroundColor: AppTheme.softSurface(context)
                                    .withValues(alpha: 0.85),
                                side: BorderSide(
                                  color: AppTheme.glassBorder(context),
                                  width: 1.3,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      color: AppTheme.glassFill(
                                        context,
                                        opacity: 0.95,
                                      ),
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
                                    child: const Text(
                                      'G',
                                      style: TextStyle(
                                        color: AppColors.primaryPurple,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Flexible(
                                    child: Text(
                                      'Continue with Google',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: AppTheme.textPrimary(context),
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text(
                                'Already have an account? ',
                                style: TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 14,
                                ),
                              ),
                              GestureDetector(
                                onTap: () {
                                  if (Navigator.canPop(context)) {
                                    Navigator.pop(context);
                                  } else {
                                    Navigator.pushReplacementNamed(
                                      context,
                                      '/signin',
                                    );
                                  }
                                },
                                child: const Text(
                                  'Sign in',
                                  style: TextStyle(
                                    color: AppColors.primaryPurple,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PasswordRuleRow extends StatelessWidget {
  final PasswordChecks checks;

  const _PasswordRuleRow({required this.checks});

  @override
  Widget build(BuildContext context) {
    Widget chip(String label, bool ok) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: ok
              ? AppColors.verifiedGreen.withValues(alpha: 0.14)
              : AppTheme.softSurface(context),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          '${ok ? "✓" : "•"} $label',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: ok
                ? AppColors.verifiedGreen
                : AppTheme.textMuted(context),
          ),
        ),
      );
    }

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        chip('8+ chars', checks.hasMinLength),
        chip('Uppercase', checks.hasUppercase),
        chip('Lowercase', checks.hasLowercase),
        chip('Number', checks.hasDigit),
        chip('Symbol', checks.hasSymbol),
      ],
    );
  }
}
