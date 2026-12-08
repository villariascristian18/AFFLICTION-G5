import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:subanen_translator/main.dart';
import 'package:subanen_translator/models/user_profile.dart';
import 'package:subanen_translator/services/firebase_service.dart';

void main() {
  Future<void> pumpAnimations(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 650));
  }

  Future<void> signInAsLearner(WidgetTester tester) async {
    await tester.enterText(find.byType(TextField).at(0), 'learner@subanen.app');
    await tester.enterText(find.byType(TextField).at(1), 'Password123');
    await tester.ensureVisible(find.text('Sign in'));
    await tester.tap(find.text('Sign in'));
    await pumpAnimations(tester);
  }

  testWidgets(
    'App opens to Get Started, blocks blank login, flows through Login & Sign Up, and navigates all 5 tabs',
    (WidgetTester tester) async {
      await tester.pumpWidget(const SubanenTranslatorApp());
      await pumpAnimations(tester);

      // 1. First-time launch shows Get Started (OnboardingScreen)
      expect(find.text('SubaLingua'), findsOneWidget);
      expect(find.text('Translation'), findsOneWidget);
      expect(find.text('Get Started'), findsOneWidget);

      // 2. Tap Get Started -> Login Screen (verify blank login does NOT enter dashboard)
      expect(find.text('Continue with Google'), findsOneWidget);
      await tester.tap(find.text('Get Started'));
      await pumpAnimations(tester);
      expect(find.text('Welcome back'), findsOneWidget);

      await tester.ensureVisible(find.text('Sign in'));
      await tester.tap(find.text('Sign in'));
      await pumpAnimations(tester);
      expect(
        find.text('Please enter a valid email and password.'),
        findsOneWidget,
      );
      expect(find.text('Welcome back'), findsOneWidget);

      // 3. Tap Create account -> Sign Up Screen
      await tester.ensureVisible(find.text('Create account'));
      await tester.tap(find.text('Create account'));
      await pumpAnimations(tester);
      expect(find.text('Create account'), findsOneWidget);
      expect(find.text('Sign up'), findsOneWidget);

      // Return to Login and sign in with valid credentials
      await tester.ensureVisible(find.text('Sign in').last);
      await tester.tap(find.text('Sign in').last);
      await pumpAnimations(tester);
      await signInAsLearner(tester);

      // 4. Verify Home and 5-tab navigation
      expect(find.text('SubaLingua'), findsOneWidget);
      expect(find.text('Write your translate here...'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.menu_book_rounded).last);
      await pumpAnimations(tester);
      expect(find.text('Subanen Dictionary'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.translate_rounded).last);
      await pumpAnimations(tester);
      expect(find.text('Voice Translator • Coming Soon'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.forum_rounded).last);
      await pumpAnimations(tester);
      expect(find.text('Community Hub'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.person_outline_rounded).last);
      await pumpAnimations(tester);
      expect(find.text('Saved Words'), findsOneWidget);

      // 5. Wait for toast auto-dismiss, then tap Sign out -> returns to SignInScreen with cleared back stack
      await tester.pump(const Duration(seconds: 3));
      await tester.ensureVisible(find.text('Sign out'));
      await tester.tap(find.text('Sign out'));
      await pumpAnimations(tester);
      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsNothing);
    },
  );

  testWidgets('Login and Create Account back arrows return to Get Started', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SubanenTranslatorApp());
    await pumpAnimations(tester);

    await tester.tap(find.text('Get Started'));
    await pumpAnimations(tester);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await pumpAnimations(tester);
    expect(find.text('Get Started'), findsOneWidget);

    await tester.tap(find.text('Get Started'));
    await pumpAnimations(tester);
    await tester.ensureVisible(find.text('Create account'));
    await tester.tap(find.text('Create account'));
    await pumpAnimations(tester);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await pumpAnimations(tester);

    expect(find.text('Get Started'), findsOneWidget);
  });

  testWidgets('Translate tab renders without overflow on 360px mobile width', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 620);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const SubanenTranslatorApp());
    await pumpAnimations(tester);

    await tester.tap(find.text('Get Started'));
    await pumpAnimations(tester);
    await signInAsLearner(tester);

    await tester.tap(find.byIcon(Icons.translate_rounded).last);
    await pumpAnimations(tester);
    expect(find.text('Ask AI'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Community Hub search and type filters narrow verified entries', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SubanenTranslatorApp());
    await pumpAnimations(tester);

    await tester.tap(find.text('Get Started'));
    await pumpAnimations(tester);
    await signInAsLearner(tester);
    await tester.tap(find.byIcon(Icons.forum_rounded).last);
    await pumpAnimations(tester);

    expect(find.text('Timuay'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField).last,
      'traditional tribal chieftain',
    );
    await pumpAnimations(tester);
    expect(find.text('Timuay'), findsOneWidget);
    expect(find.text('Pula'), findsNothing);

    await tester.enterText(find.byType(TextField).last, '');
    await tester.tap(find.text('Phrases'));
    await pumpAnimations(tester);
    expect(find.text('Salamat sog gomot'), findsOneWidget);
    expect(find.text('Timuay'), findsNothing);
  });

  testWidgets(
    'Admin account login opens Admin Console and AdminAddWordScreen',
    (WidgetTester tester) async {
      await tester.pumpWidget(const SubanenTranslatorApp());
      await pumpAnimations(tester);

      await tester.tap(find.text('Get Started'));
      await pumpAnimations(tester);

      await tester.enterText(find.byType(TextField).at(0), 'admin@subanen.app');
      await tester.enterText(find.byType(TextField).at(1), 'Admin@Subanen2026');
      await tester.ensureVisible(find.text('Sign in'));
      await tester.tap(find.text('Sign in'));
      await pumpAnimations(tester);

      expect(find.text('Admin Console'), findsOneWidget);
      expect(find.text('Add Word'), findsOneWidget);

      await tester.tap(find.text('Add Word'));
      await pumpAnimations(tester);
      expect(find.text('Admin: Add Verified Word'), findsOneWidget);
      expect(find.text('Publish Verified Word'), findsOneWidget);
    },
  );

  testWidgets('Default theme is Light and Settings toggles Dark mode cleanly', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SubanenTranslatorApp());
    await pumpAnimations(tester);

    await tester.tap(find.text('Get Started'));
    await pumpAnimations(tester);
    await signInAsLearner(tester);

    // Go to Profile -> Settings
    await tester.tap(find.byIcon(Icons.person_outline_rounded).last);
    await pumpAnimations(tester);
    await tester.pump(const Duration(seconds: 3));
    await tester.ensureVisible(find.text('Settings'));
    await tester.tap(find.text('Settings'));
    await pumpAnimations(tester);

    // Default is Light mode
    expect(find.text('Light glass theme active (default)'), findsOneWidget);

    // Toggle Dark mode on
    await tester.tap(find.text('Dark mode'));
    await pumpAnimations(tester);
    expect(find.text('Midnight navy glass theme active'), findsOneWidget);
  });

  testWidgets(
    'Restored Firebase session opens directly to dashboard without logout',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const SubanenTranslatorApp(
          initialSession: FirebaseAuthResult(
            uid: 'uid-123',
            name: 'Saved User',
            email: 'saved@subanen.app',
            role: UserRole.learner,
          ),
        ),
      );
      await pumpAnimations(tester);

      expect(find.text('SubaLingua'), findsOneWidget);
      expect(find.text('Write your translate here...'), findsOneWidget);
    },
  );
}
