import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'models/user_profile.dart';
import 'models/managed_user_account.dart';
import 'services/firebase_service.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';
import 'screens/main_shell.dart';
import 'screens/auth/onboarding_screen.dart';
import 'screens/auth/sign_in_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/auth/forgot_password_screen.dart';
import 'screens/reviewer/reviewer_screen.dart';
import 'screens/admin/admin_overview_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await FirebaseService.initialize();
  FirebaseAuthResult? session;
  String? restrictionMessage;
  var accountDeleted = false;
  try {
    session = await FirebaseService.restoreCurrentSession();
  } on AccountRestrictionException catch (error) {
    restrictionMessage = error.message;
  } on DeletedAccountException {
    accountDeleted = true;
  } on FirebaseException catch (error) {
    await FirebaseService.signOut();
    restrictionMessage =
        'We could not verify this account’s access. Please sign in again. '
        '${error.message ?? error.code}';
  }
  runApp(
    SubanenTranslatorApp(
      initialSession: session,
      initialRestriction: restrictionMessage,
      initialAccountDeleted: accountDeleted,
    ),
  );
}

class SubanenTranslatorApp extends StatefulWidget {
  final FirebaseAuthResult? initialSession;
  final String? initialRestriction;
  final bool initialAccountDeleted;

  const SubanenTranslatorApp({
    super.key,
    this.initialSession,
    this.initialRestriction,
    this.initialAccountDeleted = false,
  });

  @override
  State<SubanenTranslatorApp> createState() => _SubanenTranslatorAppState();
}

class _SubanenTranslatorAppState extends State<SubanenTranslatorApp> {
  final AppState _appState = AppState();
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final ValueNotifier<String?> _restrictionReason = ValueNotifier(null);
  bool _isNavigatingToDeletedAccountRegistration = false;
  late bool _lastDarkMode;

  @override
  void initState() {
    super.initState();
    if (widget.initialRestriction != null) {
      _appState.showAccountRestriction(widget.initialRestriction!);
    }
    if (widget.initialSession != null) {
      _appState.applyRestoredSession(widget.initialSession!);
    }
    _lastDarkMode = _appState.isDarkMode;
    _restrictionReason.value = _appState.accountRestrictionReason;
    _appState.addListener(_onStateChanged);
  }

  void _onStateChanged() {
    if (!mounted) return;
    final darkMode = _appState.isDarkMode;
    if (darkMode != _lastDarkMode) {
      _lastDarkMode = darkMode;
      setState(() {});
    }

    final restriction = _appState.accountRestrictionReason;
    if (_restrictionReason.value != restriction) {
      _restrictionReason.value = restriction;
    }

    if (!_appState.accountDeletedNeedsRegistration ||
        _isNavigatingToDeletedAccountRegistration) {
      return;
    }

    _isNavigatingToDeletedAccountRegistration = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _appState.clearAccountDeletedNavigation();
      _navigatorKey.currentState?.pushNamedAndRemoveUntil(
        '/register',
        (route) => false,
      );
      _isNavigatingToDeletedAccountRegistration = false;
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  void dispose() {
    _appState.removeListener(_onStateChanged);
    _restrictionReason.dispose();
    _appState.dispose();
    super.dispose();
  }

  Map<String, WidgetBuilder> _buildRoutes() {
    return {
      '/': (context) => _RouteAccessGuard(
        appState: _appState,
        allowedRoles: UserRole.values,
        child: MainShell(appState: _appState),
      ),
      '/welcome': (context) => OnboardingScreen(appState: _appState),
      '/signin': (context) => SignInScreen(appState: _appState),
      '/register': (context) => RegisterScreen(appState: _appState),
      '/forgot': (context) => ForgotPasswordScreen(appState: _appState),
      '/reviewer': (context) => _RouteAccessGuard(
        appState: _appState,
        allowedRoles: const [UserRole.reviewer, UserRole.admin],
        child: ReviewerScreen(appState: _appState),
      ),
      '/admin': (context) => _RouteAccessGuard(
        appState: _appState,
        allowedRoles: const [UserRole.admin],
        child: AdminOverviewScreen(appState: _appState),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final routeMap = _buildRoutes();
    return MaterialApp(
      title: 'SubaLingua',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigatorKey,
      builder: (context, child) => ValueListenableBuilder<String?>(
        valueListenable: _restrictionReason,
        builder: (context, reason, _) => Stack(
          children: [
            child ?? const SizedBox.shrink(),
            if (reason != null)
              Positioned.fill(
                child: _AccountRestrictionOverlay(
                  reason: reason,
                  onDismiss: () {
                    _navigatorKey.currentState?.pushNamedAndRemoveUntil(
                      '/signin',
                      (route) => false,
                    );
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) _appState.clearAccountRestriction();
                    });
                  },
                ),
              ),
          ],
        ),
      ),
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: _appState.isDarkMode ? ThemeMode.dark : ThemeMode.light,
      initialRoute: widget.initialAccountDeleted
          ? '/register'
          : widget.initialSession != null
          ? (widget.initialSession!.role == UserRole.admin ? '/admin' : '/')
          : '/welcome',
      onGenerateInitialRoutes: (String initialRouteName) {
        final builder = routeMap[initialRouteName] ?? routeMap['/welcome']!;
        return [
          MaterialPageRoute<void>(
            settings: RouteSettings(name: initialRouteName),
            builder: builder,
          ),
        ];
      },
      routes: routeMap,
    );
  }
}

class _RouteAccessGuard extends StatefulWidget {
  final AppState appState;
  final List<UserRole> allowedRoles;
  final Widget child;

  const _RouteAccessGuard({
    required this.appState,
    required this.allowedRoles,
    required this.child,
  });

  @override
  State<_RouteAccessGuard> createState() => _RouteAccessGuardState();
}

class _RouteAccessGuardState extends State<_RouteAccessGuard> {
  bool _redirectScheduled = false;

  @override
  void initState() {
    super.initState();
    widget.appState.addListener(_checkAccess);
  }

  @override
  void dispose() {
    widget.appState.removeListener(_checkAccess);
    super.dispose();
  }

  void _checkAccess() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = widget.appState.isSignedIn;
    final role = widget.appState.currentUser.role;
    final authorized = signedIn && widget.allowedRoles.contains(role);

    if (!authorized && !_redirectScheduled) {
      _redirectScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final targetRoute = signedIn ? '/' : '/signin';
        widget.appState.showToast(
          signedIn
              ? 'Access restricted for your account role.'
              : 'Sign in to access this screen.',
        );
        Navigator.pushNamedAndRemoveUntil(
          context,
          targetRoute,
          (route) => false,
        );
      });
    }

    if (!authorized) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return widget.child;
  }
}

class _AccountRestrictionOverlay extends StatelessWidget {
  final String reason;
  final VoidCallback onDismiss;

  const _AccountRestrictionOverlay({
    required this.reason,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: false,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ModalBarrier(dismissible: false, color: Color(0xB8001512)),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: AppColors.alertRed.withValues(alpha: 0.18),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.2),
                          blurRadius: 32,
                          offset: const Offset(0, 16),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 58,
                            height: 58,
                            decoration: BoxDecoration(
                              color: AppColors.alertRed.withValues(alpha: 0.1),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.lock_rounded,
                              color: AppColors.alertRed,
                              size: 27,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'ACCOUNT NOTICE',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: AppColors.alertRed,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.4,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          'Account access restricted',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.alertRed.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppColors.alertRed.withValues(alpha: 0.12),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'REASON',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: AppColors.alertRed,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                reason,
                                textAlign: TextAlign.start,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontSize: 14,
                                  height: 1.45,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        FilledButton(
                          onPressed: onDismiss,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.darkForest,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: const Text('Return to sign in'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
