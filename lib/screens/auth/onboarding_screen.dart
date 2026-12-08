import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/smooth_transitions.dart';
import '../../widgets/subalingua_logo.dart';

class OnboardingScreen extends StatelessWidget {
  final AppState? appState;

  const OnboardingScreen({super.key, this.appState});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: AppTheme.pageBackground(context),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - 40,
                  ),
                  child: FadeSlideIn(
                    duration: const Duration(milliseconds: 380),
                    offsetY: 20,
                    child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        children: [
                          const SizedBox(height: 6),
                          // Hero Headline matching Left Screen
                          Text(
                            'SubaLingua',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimary(context),
                              height: 1.2,
                            ),
                          ),
                          Text(
                            'Translation',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 36,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimary(context),
                              letterSpacing: -0.5,
                              height: 1.1,
                            ),
                          ),
                          Text(
                            'Now',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimary(context),
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Floating tilted pills: Speak, Translate, Connect
                          FloatingPulse(
                            floatDistance: 5,
                            scaleAmount: 0.02,
                            duration: const Duration(milliseconds: 2800),
                            child: SizedBox(
                              height: 82,
                              child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Positioned(
                                  left: 14,
                                  top: 6,
                                  child: Transform.rotate(
                                    angle: -10 * math.pi / 180,
                                    child: const _FrostedChip(label: 'Speak'),
                                  ),
                                ),
                                Positioned(
                                  bottom: 2,
                                  child: Transform.rotate(
                                    angle: 3 * math.pi / 180,
                                    child: const _FrostedChip(label: 'Translate'),
                                  ),
                                ),
                                Positioned(
                                  right: 14,
                                  top: 8,
                                  child: Transform.rotate(
                                    angle: 9 * math.pi / 180,
                                    child: const _FrostedChip(label: 'Connect'),
                                  ),
                                ),
                              ],
                            ),
                            ),
                          ),
                        ],
                      ),

                      Column(
                        children: [
                          // Glowing Center Emblem with Language Badges
                          FloatingPulse(
                            floatDistance: 8,
                            scaleAmount: 0.04,
                            child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: 196,
                                height: 196,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      Colors.white.withValues(alpha: 0.48),
                                      Colors.white.withValues(alpha: 0.14),
                                      Colors.white.withValues(alpha: 0.0),
                                    ],
                                    stops: const [0.3, 0.72, 1.0],
                                  ),
                                ),
                              ),
                              Container(
                                width: 162,
                                height: 162,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white.withValues(alpha: 0.25),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.65),
                                    width: 2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.white.withValues(alpha: 0.25),
                                      blurRadius: 30,
                                      spreadRadius: 6,
                                    ),
                                  ],
                                ),
                                child: const Padding(
                                  padding: EdgeInsets.all(16),
                                  child: SubaLinguaLogo(
                                    size: 126,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'SIL Central Subanen Dictionary • 5,598 words',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: AppTheme.textMuted(context),
                            ),
                          ),
                        ],
                      ),

                      Column(
                        children: [
                          // Bottom "Get Started" Pill CTA -> Login Screen
                          SizedBox(
                            width: double.infinity,
                            height: 54,
                            child: ElevatedButton(
                              onPressed: () {
                                Navigator.pushReplacementNamed(context, '/signin');
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryPurple,
                                foregroundColor: Colors.white,
                                elevation: 8,
                                shadowColor:
                                    AppColors.neonCyan.withValues(alpha: 0.35),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              child: const Text(
                                'Get Started',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          if (appState != null) ...[
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: OutlinedButton(
                                onPressed: () async {
                                  final role = await appState!.signInWithGoogle();
                                  if (role != null && context.mounted) {
                                    Navigator.pushNamedAndRemoveUntil(
                                      context,
                                      '/',
                                      (route) => false,
                                    );
                                  }
                                },
                                style: OutlinedButton.styleFrom(
                                  backgroundColor:
                                      AppTheme.glassFill(context, opacity: 0.85),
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
                                    const CircleAvatar(
                                      radius: 11,
                                      backgroundColor: AppColors.softLavenderSurface,
                                      child: Text(
                                        'G',
                                        style: TextStyle(
                                          color: AppColors.primaryPurple,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        'Continue with Google',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: AppTheme.textPrimary(context),
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'New here? ',
                                style: TextStyle(
                                  color: AppTheme.textMuted(context),
                                  fontSize: 14,
                                ),
                              ),
                              GestureDetector(
                                onTap: () {
                                  Navigator.pushReplacementNamed(context, '/register');
                                },
                                child: Text(
                                  'Sign up',
                                  style: TextStyle(
                                    color: AppTheme.textPrimary(context),
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    decoration: TextDecoration.underline,
                                    decorationColor: AppTheme.textPrimary(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _FrostedChip extends StatelessWidget {
  final String label;

  const _FrostedChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.glassFill(context, opacity: 0.80),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: AppTheme.glassBorder(context),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2D3E9E).withValues(alpha: 0.10),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Text(
        label,
        style: TextStyle(
          color: AppTheme.textPrimary(context),
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
