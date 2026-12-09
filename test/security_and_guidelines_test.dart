import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:subanen_translator/main.dart';
import 'package:subanen_translator/models/user_profile.dart';
import 'package:subanen_translator/screens/learner/reports_screen.dart';
import 'package:subanen_translator/screens/learner/security_policy_screen.dart';
import 'package:subanen_translator/screens/learner/security_report_screen.dart';
import 'package:subanen_translator/services/ai_api_key_storage.dart';
import 'package:subanen_translator/services/firebase_service.dart';
import 'package:subanen_translator/services/security_utils.dart';
import 'package:subanen_translator/state/app_state.dart';

class _MemoryAiApiKeyStorage implements AiApiKeyStorage {
  final Map<String, String> _values = {};

  @override
  Future<String?> readForUser(String email) async => _values[email];

  @override
  Future<void> writeForUser(String email, String value) async {
    _values[email] = value;
  }

  @override
  Future<void> deleteForUser(String email) async {
    _values.remove(email);
  }
}

void main() {
  test('Password strength checks enforce uppercase, lowercase, digit, symbol, length', () {
    expect(SecurityUtils.validatePasswordStrength('short1!'), isNotNull);
    expect(SecurityUtils.validatePasswordStrength('alllowercase1!'), isNotNull);
    expect(SecurityUtils.validatePasswordStrength('ALLUPPERCASE1!'), isNotNull);
    expect(SecurityUtils.validatePasswordStrength('NoDigitsHere!'), isNotNull);
    expect(SecurityUtils.validatePasswordStrength('NoSymbol1234'), isNotNull);
    expect(SecurityUtils.validatePasswordStrength('ValidPass123!'), isNull);
  });

  test('Safe error message hides internal exception details', () {
    final safe = SecurityUtils.safeErrorMessage(
      Exception('SecretToken=abc123 internal stack'),
    );
    expect(safe, isNot(contains('SecretToken')));
    expect(
      SecurityUtils.safeErrorMessage(
        FirebaseAuthException(code: 'wrong-password'),
      ),
      contains('incorrect'),
    );
  });

  test('Login rate limiter locks after 5 consecutive failures', () {
    final limiter = LoginRateLimiter();
    for (var i = 0; i < 4; i++) {
      expect(limiter.recordFailure(), isFalse);
      expect(limiter.isLocked, isFalse);
    }
    expect(limiter.recordFailure(), isTrue);
    expect(limiter.isLocked, isTrue);
    expect(limiter.remainingSeconds, greaterThan(0));
    limiter.reset();
    expect(limiter.isLocked, isFalse);
  });

  test('signOut wipes user history, searches, notifications, and saved flags', () async {
    final appState = AppState(
      aiApiKeyStorage: _MemoryAiApiKeyStorage(),
      communityEntrySaver: (_, {Uint8List? audioBytes}) async {},
    );
    appState.signIn(email: 'user@example.com', name: 'Test User');
    await appState.addTranslationHistory(
      sourceText: 'Hello',
      translatedText: 'Gompia',
      direction: 'English → Subanen',
    );
    appState.addRecentSearch('Hello');
    appState.addNotification(title: 'Note', body: 'Body');
    expect(appState.translationHistory, isNotEmpty);
    expect(appState.recentSearches, isNotEmpty);
    expect(appState.notifications, isNotEmpty);

    await appState.signOut();

    expect(appState.isSignedIn, isFalse);
    expect(appState.translationHistory, isEmpty);
    expect(appState.recentSearches, isEmpty);
    expect(appState.notifications, isEmpty);
    expect(appState.savedLexiconEntries, isEmpty);
    appState.dispose();
  });

  test('Contributor can edit and delete own pending submission', () async {
    final appState = AppState(
      aiApiKeyStorage: _MemoryAiApiKeyStorage(),
      communityEntrySaver: (_, {Uint8List? audioBytes}) async {},
    );
    appState.signIn(email: 'contrib@example.com', name: 'Contrib');
    final created = await appState.submitContribution(
      subanen: 'Tubig',
      filipino: 'Tubig',
      english: 'Fresh water',
      consentGiven: true,
    );
    expect(created, isTrue);
    final entry = appState.pendingReviewQueue.first;

    final updated = await appState.updateOwnContribution(
      entryId: entry.id,
      subanen: 'Tubig linaw',
      filipino: 'Malinaw na tubig',
      english: 'Clear water',
    );
    expect(updated, isTrue);
    expect(appState.pendingReviewQueue.first.subanen, 'Tubig linaw');

    final deleted = await appState.deleteOwnContribution(entry.id);
    expect(deleted, isTrue);
    expect(appState.pendingReviewQueue, isEmpty);
    appState.dispose();
  });

  test('Personal backup exports and restores history and saved words', () async {
    final appState = AppState(
      aiApiKeyStorage: _MemoryAiApiKeyStorage(),
      communityEntrySaver: (_, {Uint8List? audioBytes}) async {},
    );
    await appState.addTranslationHistory(
      sourceText: 'Good day',
      translatedText: 'Gompia gendaw',
      direction: 'English → Subanen',
    );
    final exported = appState.exportPersonalBackupJson();
    final decoded = jsonDecode(exported) as Map<String, dynamic>;
    expect(decoded['app'], 'SubaLingua');

    await appState.clearTranslationHistory();
    expect(appState.translationHistory, isEmpty);

    final restored = await appState.restorePersonalBackupJson(exported);
    expect(restored, isTrue);
    expect(appState.translationHistory.length, 1);
    expect(appState.translationHistory.first.sourceText, 'Good day');
    appState.dispose();
  });

  testWidgets('Route guard blocks learner from /admin route', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const SubanenTranslatorApp(
        initialSession: FirebaseAuthResult(
          uid: 'learner-1',
          name: 'Learner',
          email: 'learner@subanen.app',
          role: UserRole.learner,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 650));

    final navState = tester.state<NavigatorState>(find.byType(Navigator));
    navState.pushNamed('/admin');
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 650));

    expect(find.text('Admin Console'), findsNothing);
    expect(find.text('SubaLingua'), findsOneWidget);
  });

  testWidgets('Security policy, security report, and summary reports render cleanly', (
    WidgetTester tester,
  ) async {
    final appState = AppState(aiApiKeyStorage: _MemoryAiApiKeyStorage());
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Column(
              children: [
                ElevatedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SecurityPolicyScreen(),
                    ),
                  ),
                  child: const Text('Policy'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SecurityReportScreen(appState: appState),
                    ),
                  ),
                  child: const Text('Incident'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ReportsScreen(appState: appState),
                    ),
                  ),
                  child: const Text('Reports'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Policy'));
    await tester.pumpAndSettle();
    expect(find.text('Security & Privacy Rules'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Incident'));
    await tester.pumpAndSettle();
    expect(find.text('Report Security Incident'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Reports'));
    await tester.pumpAndSettle();
    expect(find.text('Summary Reports'), findsOneWidget);
    expect(tester.takeException(), isNull);
    appState.dispose();
  });
}
