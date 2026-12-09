import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:subanen_translator/main.dart';
import 'package:subanen_translator/models/lexicon_entry.dart';
import 'package:subanen_translator/models/managed_user_account.dart';
import 'package:subanen_translator/state/app_state.dart';
import 'package:subanen_translator/models/user_profile.dart';
import 'package:subanen_translator/services/firebase_service.dart';
import 'package:subanen_translator/services/ai_api_key_storage.dart';
import 'package:subanen_translator/services/audio_recording_utils.dart';
import 'package:subanen_translator/widgets/ai_api_key_dialog.dart';
import 'package:subanen_translator/screens/contribute/contribute_screen.dart';
import 'package:subanen_translator/screens/admin/admin_overview_screen.dart';
import 'package:subanen_translator/screens/auth/forgot_password_screen.dart';
import 'package:subanen_translator/screens/learner/community_hub_screen.dart';
import 'package:subanen_translator/screens/learner/home_screen.dart';
import 'package:subanen_translator/screens/main_shell.dart';
import 'package:subanen_translator/screens/reviewer/reviewer_screen.dart';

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

class _FailingAiApiKeyStorage implements AiApiKeyStorage {
  @override
  Future<String?> readForUser(String email) async {
    throw const AiApiKeyStorageException('Could not load the saved key.');
  }

  @override
  Future<void> writeForUser(String email, String value) async {}

  @override
  Future<void> deleteForUser(String email) async {}
}

void main() {
  testWidgets('Reviewer verification details fit on a narrow screen', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final appState = AppState(
      communityEntrySaver: (entry, {audioBytes}) async {},
    );
    appState.signIn(
      email: 'contributor@example.com',
      name: 'A Very Long Community Contributor Name',
    );
    appState.setRole(UserRole.admin);
    await appState.submitContribution(
      subanen: 'Mologon',
      filipino: 'Mahirap',
      english: 'Difficult',
      consentGiven: true,
    );

    await tester.pumpWidget(
      MaterialApp(home: ReviewerScreen(appState: appState)),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    appState.dispose();
  });

  testWidgets('Forgot password does not show success without Firebase', (
    WidgetTester tester,
  ) async {
    final appState = AppState(aiApiKeyStorage: _MemoryAiApiKeyStorage());
    await tester.pumpWidget(
      MaterialApp(home: ForgotPasswordScreen(appState: appState)),
    );

    await tester.enterText(find.byType(TextField), 'user@example.com');
    await tester.tap(find.text('Send reset link'));
    await tester.pumpAndSettle();

    expect(find.text('Check your email'), findsNothing);
    expect(
      appState.toastStack.first,
      'Password reset is unavailable without a Firebase connection.',
    );
    expect(tester.takeException(), isNull);
    appState.dispose();
  });

  testWidgets('Saving a Gemini API key closes the dialog cleanly', (
    WidgetTester tester,
  ) async {
    final appState = AppState(aiApiKeyStorage: _MemoryAiApiKeyStorage());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showAiApiKeyDialog(context, appState),
              child: const Text('Open key dialog'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open key dialog'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'user-owned-key');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(appState.aiApiKey, 'user-owned-key');
    await appState.signOut();
    appState.signIn(email: 'another@example.com');
    await appState.loadAiApiKey();
    expect(appState.aiApiKey, isEmpty);
    await appState.signOut();
    appState.signIn(email: 'you@example.com');
    await appState.loadAiApiKey();
    expect(appState.aiApiKey, 'user-owned-key');
    expect(tester.takeException(), isNull);
    appState.dispose();
  });

  testWidgets('Does not prompt to replace a key when Firestore read fails', (
    WidgetTester tester,
  ) async {
    final appState = AppState(aiApiKeyStorage: _FailingAiApiKeyStorage());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                await showAiApiKeyDialog(context, appState);
              },
              child: const Text('Open key dialog'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open key dialog'));
    await tester.pumpAndSettle();

    expect(find.text('Your Gemini API key'), findsNothing);
    expect(appState.toastStack.first, 'Could not load the saved key.');
    expect(tester.takeException(), isNull);
    appState.dispose();
  });

  testWidgets('Home Ask Gemini opens the shared AI translation flow', (
    WidgetTester tester,
  ) async {
    final appState = AppState(aiApiKeyStorage: _MemoryAiApiKeyStorage());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeScreen(appState: appState, onNavigateTab: (_) {}),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    await tester.enterText(find.byType(TextField).first, 'unknown phrase');
    await tester.pump(const Duration(milliseconds: 500));
    final askAiTile = find.textContaining('Ask Gemini AI about');
    await tester.ensureVisible(askAiTile);
    await tester.tap(askAiTile);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Your Gemini API key'), findsOneWidget);
    expect(tester.takeException(), isNull);
    appState.dispose();
  });

  test(
    'Translation correction creates a proposal, not a community post',
    () async {
      var correctionSaves = 0;
      var communitySaves = 0;
      final appState = AppState(
        aiApiKeyStorage: _MemoryAiApiKeyStorage(),
        communityEntrySaver: (_, {Uint8List? audioBytes}) async {
          communitySaves++;
        },
        translationCorrectionSaver:
            ({
              required LexiconEntry entry,
              required String proposedFilipino,
              required String proposedEnglish,
              required String submittedBy,
              required String notes,
            }) async {
              correctionSaves++;
            },
      );
      final entry = LexiconEntry(
        id: 'existing-word',
        subanen: 'Existing',
        phonetic: '',
        filipino: 'Old Filipino',
        english: 'Old English',
        ownerUid: null,
      );

      final submitted = await appState.suggestTranslationCorrection(
        entry: entry,
        filipino: 'Correct Filipino',
        english: 'Correct English',
        notes: 'Correction context',
      );

      expect(submitted, isTrue);
      expect(correctionSaves, 1);
      expect(communitySaves, 0);
      expect(appState.pendingReviewQueue, isEmpty);
      expect(appState.communityPosts, isEmpty);
      appState.dispose();
    },
  );

  testWidgets('Community Hub surfaces feed errors and a retry action', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final appState = AppState(aiApiKeyStorage: _MemoryAiApiKeyStorage());
    await tester.pumpWidget(
      MaterialApp(home: CommunityHubScreen(appState: appState, isTab: true)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Could not load community posts'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(tester.takeException(), isNull);
    appState.dispose();
  });

  test(
    'Community contribution cannot bypass the consent confirmation',
    () async {
      var saveCalls = 0;
      final appState = AppState(
        aiApiKeyStorage: _MemoryAiApiKeyStorage(),
        communityEntrySaver: (_, {Uint8List? audioBytes}) async {
          saveCalls++;
        },
      );

      final saved = await appState.submitContribution(
        subanen: 'consent word',
        filipino: 'salita',
        english: 'word',
        consentGiven: false,
      );

      expect(saved, isFalse);
      expect(saveCalls, 0);
      expect(appState.pendingReviewQueue, isEmpty);
      expect(
        appState.toastStack.first,
        'Consent is required before submitting a community entry.',
      );
      appState.dispose();
    },
  );

  test(
    'Community contributions require admin approval before publication',
    () async {
      final appState = AppState(
        aiApiKeyStorage: _MemoryAiApiKeyStorage(),
        communityEntrySaver: (_, {Uint8List? audioBytes}) async {},
      );
      await appState.submitContribution(
        subanen: 'test word',
        filipino: 'salita',
        english: 'word',
        consentGiven: true,
        audioBytes: pcm16ToWav(Uint8List.fromList([0, 0])),
        audioDurationSeconds: 1,
      );
      final submitted = appState.pendingReviewQueue.firstWhere(
        (entry) => entry.subanen == 'test word',
      );

      expect(submitted.status, EntryStatus.pending);
      expect(submitted.hasAudio, isTrue);
      expect(submitted.audioId, submitted.id);
      expect(submitted.audioDurationSeconds, 1);
      expect(submitted.consentGiven, isTrue);
      expect(submitted.consentRecordedAt, isNotNull);
      expect(
        appState.communityPosts.any((entry) => entry.id == submitted.id),
        isFalse,
      );

      appState.setRole(UserRole.reviewer);
      expect(await appState.approveEntry(submitted.id), isFalse);
      expect(
        appState.pendingReviewQueue.any((entry) => entry.id == submitted.id),
        isTrue,
      );
      expect(
        appState.communityPosts.any((entry) => entry.id == submitted.id),
        isFalse,
      );

      appState.setRole(UserRole.admin);
      expect(await appState.approveEntry(submitted.id), isTrue);
      expect(
        appState.communityPosts.any(
          (entry) =>
              entry.id == submitted.id && entry.status == EntryStatus.verified,
        ),
        isTrue,
      );
      appState.dispose();
    },
  );

  test(
    'Community posts are not reported as saved when Firebase is unavailable',
    () async {
      final appState = AppState(aiApiKeyStorage: _MemoryAiApiKeyStorage());
      final saved = await appState.submitContribution(
        subanen: 'offline word',
        filipino: 'salita',
        english: 'word',
        consentGiven: true,
      );

      expect(saved, isFalse);
      expect(
        appState.pendingReviewQueue.any(
          (entry) => entry.subanen == 'offline word',
        ),
        isFalse,
      );
      expect(appState.toastStack.last, contains('Sign in with Firebase'));
      appState.dispose();
    },
  );

  testWidgets('Gemini key dialog remains usable with the keyboard open', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.reset);
    final appState = AppState(aiApiKeyStorage: _MemoryAiApiKeyStorage());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showAiApiKeyDialog(context, appState),
              child: const Text('Open key dialog'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open key dialog'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Save'));
    expect(tester.takeException(), isNull);
    appState.dispose();
  });

  testWidgets('Translate tab does not overflow when the keyboard opens', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final appState = AppState(aiApiKeyStorage: _MemoryAiApiKeyStorage());
    await tester.pumpWidget(MaterialApp(home: MainShell(appState: appState)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 650));

    await tester.tap(find.byIcon(Icons.translate_rounded).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 650));
    const toastMessage =
        'AI could not generate a translation this time. Try again or ask a fluent Subanen speaker.';
    appState.showToast(toastMessage);
    await tester.pump();

    final toastRect = tester.getRect(find.text(toastMessage));
    final selectedTabRect = tester.getRect(
      find.byIcon(Icons.translate_rounded).last,
    );
    expect(toastRect.bottom, lessThan(selectedTabRect.top));
    appState.dismissToastAt(0);
    await tester.pump();

    tester.view.viewInsets = const FakeViewPadding(bottom: 360);
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'test translation');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 650));

    expect(find.text('Dict'), findsNothing);
    expect(find.text('Ask AI'), findsNothing);
    expect(tester.takeException(), isNull);
    appState.dispose();
  });

  test('Phrase lookup does not return a partial word translation', () async {
    final appState = AppState(
      aiApiKeyStorage: _MemoryAiApiKeyStorage(),
      communityEntrySaver: (entry, {audioBytes}) async {},
    );
    appState.signIn(email: FirebaseService.adminEmail, name: 'Admin');
    final added = await appState.adminAddVerifiedWord(
      subanen: 'Gompia gendaw',
      english: 'hello good morning greeting',
      filipino: 'Magandang umaga',
      partOfSpeech: 'Phrase',
    );

    expect(added, isTrue);
    expect(appState.findVerifiedEntry('hello good morning'), isNull);
    appState.dispose();
  });

  testWidgets('Contribution form and confirmation fit with keyboard open', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.reset);
    final appState = AppState(
      aiApiKeyStorage: _MemoryAiApiKeyStorage(),
      communityEntrySaver: (_, {Uint8List? audioBytes}) async {},
    );
    await tester.pumpWidget(
      MaterialApp(home: ContributeScreen(appState: appState)),
    );

    await tester.enterText(find.byType(TextField).at(0), 'test word');
    await tester.enterText(find.byType(TextField).at(1), 'salita');
    await tester.enterText(find.byType(TextField).at(2), 'word');
    expect(tester.takeException(), isNull);
    tester.view.viewInsets = const FakeViewPadding();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Submit for Review'));
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
    expect(
      tester
          .widget<ElevatedButton>(
            find.ancestor(
              of: find.text('Submit for Review'),
              matching: find.byType(ElevatedButton),
            ),
          )
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.text('Submit for Review'));
    await tester.pumpAndSettle();

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(
      appState.pendingReviewQueue.any((entry) => entry.subanen == 'test word'),
      isTrue,
    );
    expect(find.text('Submitted for review'), findsOneWidget);
    await tester.ensureVisible(find.text('Add another entry'));
    expect(tester.takeException(), isNull);
    appState.dispose();
  });

  test('PCM audio recordings are wrapped in a WAV container', () {
    final wav = pcm16ToWav(Uint8List.fromList([0, 1, 2, 3]));
    final header = ByteData.sublistView(wav);

    expect(wav.length, 48);
    expect(String.fromCharCodes(wav.take(4)), 'RIFF');
    expect(header.getUint32(40, Endian.little), 4);
    expect(header.getUint32(24, Endian.little), 44100);
  });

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

  testWidgets('Login back arrow returns to Get Started', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SubanenTranslatorApp());
    await pumpAnimations(tester);

    await tester.tap(find.text('Get Started'));
    await pumpAnimations(tester);
    expect(find.text('Welcome back'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back).first);
    await pumpAnimations(tester);

    expect(find.text('Get Started'), findsOneWidget);
    expect(find.text('Welcome back'), findsNothing);
  });

  testWidgets('Restricted account displays its reason before sign in', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const reason =
        'Your account has been suspended. Reason: repeated violations of the '
        'community guidelines. Please contact the app administrator for more '
        'information about this restriction.';
    await tester.pumpWidget(
      const SubanenTranslatorApp(initialRestriction: reason),
    );
    await pumpAnimations(tester);

    expect(find.text('Account access restricted'), findsOneWidget);
    expect(find.text(reason), findsOneWidget);
    await tester.ensureVisible(find.text('Return to sign in'));
    await tester.tap(find.text('Return to sign in'));
    await pumpAnimations(tester);

    expect(find.text('Welcome back'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Deleted account opens registration without a restriction overlay',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const SubanenTranslatorApp(initialAccountDeleted: true),
      );
      await pumpAnimations(tester);

      expect(find.text('Create account'), findsOneWidget);
      expect(find.text('Account access restricted'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  test('Deleted status is not treated as a suspension or ban', () {
    const deletedData = {'accountStatus': 'deleted'};
    const suspendedData = {
      'accountStatus': 'suspended',
      'accountStatusReason': 'Review in progress.',
    };

    expect(FirebaseService.isDeletedAccount(deletedData), isTrue);
    expect(FirebaseService.accountRestrictionFrom(deletedData), isNull);
    expect(
      FirebaseService.accountRestrictionFrom(suspendedData)?.reason,
      'Review in progress.',
    );
  });

  test('Deleting an account does not require an admin reason', () {
    expect(ManagedAccountStatus.deleted.requiresReason, isFalse);
    expect(ManagedAccountStatus.suspended.requiresReason, isTrue);
    expect(ManagedAccountStatus.banned.requiresReason, isTrue);
  });

  testWidgets('Admin overview chart header wraps on narrow screens', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final appState = AppState(aiApiKeyStorage: _MemoryAiApiKeyStorage());
    appState.setRole(UserRole.admin);

    await tester.pumpWidget(
      MaterialApp(home: AdminOverviewScreen(appState: appState)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Submissions per week'), findsOneWidget);
    expect(tester.takeException(), isNull);
    appState.dispose();
  });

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

  testWidgets('Translate tab renders without overflow on 360px mobile width', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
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
