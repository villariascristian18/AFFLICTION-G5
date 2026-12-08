import 'package:flutter/material.dart';
import 'models/user_profile.dart';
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
  final session = await FirebaseService.restoreCurrentSession();
  runApp(SubanenTranslatorApp(initialSession: session));
}

class SubanenTranslatorApp extends StatefulWidget {
  final FirebaseAuthResult? initialSession;

  const SubanenTranslatorApp({super.key, this.initialSession});

  @override
  State<SubanenTranslatorApp> createState() => _SubanenTranslatorAppState();
}

class _SubanenTranslatorAppState extends State<SubanenTranslatorApp> {
  final AppState _appState = AppState();

  @override
  void initState() {
    super.initState();
    if (widget.initialSession != null) {
      _appState.applyRestoredSession(widget.initialSession!);
    }
    _appState.addListener(_onStateChanged);
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _appState.removeListener(_onStateChanged);
    _appState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SubaLingua',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: _appState.isDarkMode ? ThemeMode.dark : ThemeMode.light,
      initialRoute: widget.initialSession != null
          ? (widget.initialSession!.role == UserRole.admin ? '/admin' : '/')
          : '/welcome',
      routes: {
        '/': (context) => MainShell(appState: _appState),
        '/welcome': (context) => OnboardingScreen(appState: _appState),
        '/signin': (context) => SignInScreen(appState: _appState),
        '/register': (context) => RegisterScreen(appState: _appState),
        '/forgot': (context) => ForgotPasswordScreen(appState: _appState),
        '/reviewer': (context) => ReviewerScreen(appState: _appState),
        '/admin': (context) => AdminOverviewScreen(appState: _appState),
      },
    );
  }
}
