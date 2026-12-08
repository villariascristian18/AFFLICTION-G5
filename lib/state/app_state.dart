import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/lexicon_entry.dart';
import '../models/phrase_item.dart';
import '../models/user_profile.dart';
import '../data/sample_data.dart';
import '../data/dictionary_loader.dart';
import '../data/tagalog_bridge.dart';
import '../services/ai_translation_service.dart';
import '../services/firebase_service.dart';

class TranslationHistoryItem {
  final String sourceText;
  final String translatedText;
  final String direction;
  final DateTime timestamp;

  const TranslationHistoryItem({
    required this.sourceText,
    required this.translatedText,
    required this.direction,
    required this.timestamp,
  });
}

class AppNotification {
  final String id;
  final String title;
  final String body;
  final DateTime timestamp;
  final bool isRead;
  final String type; // 'community', 'dictionary', 'study'

  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.timestamp,
    this.isRead = false,
    this.type = 'dictionary',
  });

  AppNotification copyWith({bool? isRead}) {
    return AppNotification(
      id: id,
      title: title,
      body: body,
      timestamp: timestamp,
      isRead: isRead ?? this.isRead,
      type: type,
    );
  }
}

class AppState extends ChangeNotifier {
  UserProfile _currentUser = UserProfile(
    id: 'usr-1',
    name: 'Your name',
    email: 'you@example.com',
    role: UserRole.learner,
    savedCount: 11,
    entriesCount: 4,
    verifiedCount: 3,
  );

  List<LexiconEntry> _lexicon = [];
  List<_SearchIndexItem> _searchIndex = [];
  List<LexiconEntry> _pendingReviewQueue = [];
  List<LexiconEntry> _approvedEntries = [];
  List<LexiconEntry> _rejectedEntries = [];
  StreamSubscription<List<LexiconEntry>>? _communitySubscription;
  List<PhraseItem> _phrasebook = [];
  List<String> _recentSearches = [];
  final List<TranslationHistoryItem> _translationHistory = [];
  final List<AppNotification> _notifications = [
    AppNotification(
      id: 'notif-1',
      title: 'SIL Central Subanen Dictionary Loaded',
      body: 'Browse 5,598 verified Subanen words and search by English or Tagalog.',
      timestamp: DateTime.now().subtract(const Duration(hours: 2)),
      type: 'dictionary',
    ),
    AppNotification(
      id: 'notif-2',
      title: 'Community Hub Open',
      body: 'Submit Subanen words with Tagalog and English definitions for admin review.',
      timestamp: DateTime.now().subtract(const Duration(days: 1)),
      type: 'community',
    ),
    AppNotification(
      id: 'notif-3',
      title: 'Daily Study Ready',
      body:
          'Practice 10 Subanen flashcards or test your knowledge in Quiz mode.',
      timestamp: DateTime.now().subtract(const Duration(days: 2)),
      type: 'study',
    ),
  ];
  int _studyStreak = 3;
  int _wordsLearnedToday = 0;
  bool _isSignedIn = false;
  bool _isDarkMode = false;
  String _searchDirection = 'English → Subanen';
  String _selectedDialect = 'All';

  static const List<String> dialectFilters = [
    'All',
    'Noun',
    'Verb',
    'Adjective',
    'Adverb',
    'Pronoun',
    'Particle',
    'Community',
  ];

  // Feedback toast stack (supports stacked notification pop-ups)
  final List<String> _toastStack = [];

  // Gemini AI API key (optional --dart-define=GEMINI_API_KEY=... or set in-app)
  String _aiApiKey = const String.fromEnvironment('GEMINI_API_KEY');

  AppState() {
    _lexicon = [];
    _rebuildSearchIndex();
    _pendingReviewQueue = List.from(SampleData.pendingReviewQueue);
    _approvedEntries = List.from(SampleData.initialApprovedEntries);
    _rejectedEntries = List.from(SampleData.initialRejectedEntries);
    _phrasebook = List.from(SampleData.phrasebook);
    _loadFullDictionary();
    syncCommunityFromFirebase();
  }

  @override
  void dispose() {
    unawaited(_communitySubscription?.cancel());
    super.dispose();
  }

  void syncCommunityFromFirebase() {
    if (!FirebaseService.hasSignedInUser) return;
    unawaited(_communitySubscription?.cancel());
    _communitySubscription = FirebaseService.watchCommunityEntries().listen(
      _mergeCommunityEntries,
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('Failed to sync community entries: $error');
        showToast('Community data could not sync. Check your connection.');
      },
    );
  }

  Future<void> publishInitialCommunityData() async {
    if (_currentUser.role != UserRole.admin ||
        !FirebaseService.hasSignedInUser) {
      showToast(
        'Sign in with a Firebase admin account to publish starter data.',
      );
      return;
    }

    try {
      final count = await FirebaseService.seedCommunityEntriesIfEmpty(
        SampleData.initialApprovedEntries,
      );
      showToast(
        count == 0
            ? 'Firebase already has community entries; syncing the latest data.'
            : 'Published $count starter entries to Firebase.',
      );
      syncCommunityFromFirebase();
    } on FirebaseException catch (error) {
      debugPrint('Failed to publish starter community entries: $error');
      showToast(
        'Could not publish community data: ${error.message ?? error.code}',
      );
    }
  }

  void _mergeCommunityEntries(List<LexiconEntry> remoteEntries) {
    final remoteIds = remoteEntries.map((entry) => entry.id).toSet();
    _approvedEntries.removeWhere((entry) => remoteIds.contains(entry.id));
    _pendingReviewQueue.removeWhere((entry) => remoteIds.contains(entry.id));
    _rejectedEntries.removeWhere((entry) => remoteIds.contains(entry.id));
    _lexicon.removeWhere((entry) => remoteIds.contains(entry.id));

    for (final entry in remoteEntries.reversed) {
      switch (entry.status) {
        case EntryStatus.verified:
          _approvedEntries.insert(0, entry);
          _lexicon.insert(0, entry);
        case EntryStatus.pending:
          _pendingReviewQueue.insert(0, entry);
        case EntryStatus.rejected:
          _rejectedEntries.insert(0, entry);
      }
    }

    _rebuildSearchIndex();
    notifyListeners();
  }

  void _rebuildSearchIndex() {
    _searchIndex = _lexicon
        .map((e) => _SearchIndexItem.fromEntry(e))
        .toList(growable: false);
  }

  Future<void> _loadFullDictionary() async {
    try {
      final loaded = await DictionaryLoader.loadEntries();
      final existing = _searchIndex.map((item) => item.subanenLower).toSet();
      final additions = loaded
          .where((e) => !existing.contains(e.subanen.trim().toLowerCase()))
          .toList();
      if (additions.isNotEmpty) {
        _lexicon.addAll(additions);
        _rebuildSearchIndex();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Failed to load bundled dictionary: $e');
    }
  }

  // Getters
  UserProfile get currentUser => _currentUser;
  List<LexiconEntry> get lexicon => List.unmodifiable(_lexicon);
  List<LexiconEntry> get pendingReviewQueue =>
      List.unmodifiable(_pendingReviewQueue);
  List<LexiconEntry> get approvedEntries => List.unmodifiable(_approvedEntries);
  List<LexiconEntry> get rejectedEntries => List.unmodifiable(_rejectedEntries);
  List<PhraseItem> get phrasebook => List.unmodifiable(_phrasebook);
  List<String> get recentSearches => List.unmodifiable(_recentSearches);
  List<TranslationHistoryItem> get translationHistory =>
      List.unmodifiable(_translationHistory);
  List<LexiconEntry> get communityPosts => List.unmodifiable(_approvedEntries);
  List<LexiconEntry> get savedLexiconEntries =>
      _lexicon.where((e) => e.isSaved).toList(growable: false);
  List<LexiconEntry> get myContributions {
    final name = _currentUser.name.trim().toLowerCase();
    return [
      ..._pendingReviewQueue,
      ..._approvedEntries,
      ..._rejectedEntries,
    ].where((e) => e.submittedBy.trim().toLowerCase() == name).toList();
  }

  List<AppNotification> get notifications => List.unmodifiable(_notifications);
  int get unreadNotificationCount =>
      _notifications.where((n) => !n.isRead).length;
  int get studyStreak => _studyStreak;
  int get wordsLearnedToday => _wordsLearnedToday;

  LexiconEntry? get wordOfTheDay {
    if (_lexicon.isEmpty) return null;
    final candidates = _lexicon
        .where(
          (e) =>
              e.subanen.length >= 3 &&
              e.subanen.length <= 16 &&
              e.english.isNotEmpty &&
              e.english.length <= 80,
        )
        .toList();
    final pool = candidates.isNotEmpty ? candidates : _lexicon;
    final daySeed = DateTime.now().year * 366 + DateTime.now().day;
    return pool[daySeed % pool.length];
  }

  List<LexiconEntry> getStudyDeck(String topic, {int limit = 10}) {
    if (_lexicon.isEmpty) return const [];
    Iterable<LexiconEntry> filtered;
    switch (topic) {
      case 'Nouns':
        filtered = _lexicon.where(
          (e) => e.partOfSpeech.toLowerCase() == 'noun',
        );
        break;
      case 'Verbs':
        filtered = _lexicon.where(
          (e) => e.partOfSpeech.toLowerCase() == 'verb',
        );
        break;
      case 'Adjectives':
        filtered = _lexicon.where(
          (e) => e.partOfSpeech.toLowerCase() == 'adjective',
        );
        break;
      case 'Saved Words':
        filtered = _lexicon.where((e) => e.isSaved);
        break;
      case 'Community':
        filtered = _approvedEntries;
        break;
      default:
        filtered = _lexicon.where(
          (e) =>
              e.english.isNotEmpty &&
              e.english.length <= 60 &&
              e.subanen.length <= 18,
        );
    }
    final list = filtered.toList();
    if (list.length <= limit) return list;
    // Pick a deterministic spread across the dictionary so it isn't always just 'a...'
    final step = (list.length / limit).floor().clamp(1, list.length);
    return List<LexiconEntry>.generate(
      limit,
      (i) => list[(i * step) % list.length],
    );
  }

  void recordStudyProgress({int count = 1}) {
    _wordsLearnedToday += count;
    if (_wordsLearnedToday == 10) {
      _studyStreak += 1;
    }
    notifyListeners();
  }

  void markAllNotificationsRead() {
    for (int i = 0; i < _notifications.length; i++) {
      _notifications[i] = _notifications[i].copyWith(isRead: true);
    }
    notifyListeners();
  }

  void addNotification({
    required String title,
    required String body,
    String type = 'community',
  }) {
    _notifications.insert(
      0,
      AppNotification(
        id: 'notif-${DateTime.now().millisecondsSinceEpoch}',
        title: title,
        body: body,
        timestamp: DateTime.now(),
        type: type,
      ),
    );
    notifyListeners();
  }

  bool get isSignedIn => _isSignedIn;
  bool get isDarkMode => _isDarkMode;

  void toggleThemeMode() {
    _isDarkMode = !_isDarkMode;
    notifyListeners();
  }

  String get searchDirection => _searchDirection;
  String get selectedDialect => _selectedDialect;
  String get aiApiKey => _aiApiKey;
  bool get hasAiApiKey => _aiApiKey.trim().isNotEmpty;
  String? get toastMessage => _toastStack.isNotEmpty ? _toastStack.first : null;
  List<String> get toastStack => List.unmodifiable(_toastStack);

  int get pendingCount => _pendingReviewQueue.length;
  int get aiPendingCount =>
      _pendingReviewQueue.where((e) => e.isAiSuggestion).length;
  int get approvedTodayCount => _approvedEntries.length;

  void showToast(String message) {
    final clean = message.trim();
    if (clean.isEmpty) return;
    _toastStack.remove(clean);
    _toastStack.insert(0, clean);
    if (_toastStack.length > 3) {
      _toastStack.removeRange(3, _toastStack.length);
    }
    notifyListeners();
  }

  void dismissToastAt(int index) {
    if (index >= 0 && index < _toastStack.length) {
      _toastStack.removeAt(index);
      notifyListeners();
    }
  }

  void clearToast() {
    _toastStack.clear();
    notifyListeners();
  }

  void signIn({required String email, String? name}) {
    final cleanEmail = email.trim();
    final isAdmin = cleanEmail.toLowerCase() == FirebaseService.adminEmail;
    final derivedName = (name != null && name.trim().isNotEmpty)
        ? name.trim()
        : (isAdmin
              ? 'Subanen Admin'
              : (cleanEmail.contains('@')
                    ? cleanEmail.split('@').first
                    : 'Subanen Learner'));
    _currentUser = _currentUser.copyWith(
      email: cleanEmail.isNotEmpty ? cleanEmail : _currentUser.email,
      name: derivedName,
      role: isAdmin ? UserRole.admin : UserRole.learner,
    );
    _isSignedIn = true;
    showToast('Signed in as ${_currentUser.name}.');
    notifyListeners();
  }

  void applyRestoredSession(FirebaseAuthResult session) {
    _currentUser = _currentUser.copyWith(
      id: session.uid,
      name: session.name,
      email: session.email,
      role: session.role,
    );
    _isSignedIn = true;
    notifyListeners();
    syncCommunityFromFirebase();
  }

  Future<UserRole?> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim();
    if (!cleanEmail.contains('@') || password.isEmpty) {
      showToast('Enter a valid email and password.');
      return null;
    }
    if (FirebaseService.isAvailable) {
      try {
        final res = await FirebaseService.signInWithEmail(
          email: cleanEmail,
          password: password,
        );
        if (res != null) {
          _currentUser = _currentUser.copyWith(
            id: res.uid,
            name: res.name,
            email: res.email,
            role: res.role,
          );
          _isSignedIn = true;
          showToast('Signed in as ${res.name}.');
          notifyListeners();
          syncCommunityFromFirebase();
          return res.role;
        }
      } catch (e) {
        showToast('Sign in failed: $e');
        return null;
      }
      return null;
    }

    final isAdmin =
        cleanEmail.toLowerCase() == FirebaseService.adminEmail &&
        password == FirebaseService.adminPassword;
    signIn(email: cleanEmail);
    if (isAdmin) {
      setRole(UserRole.admin);
      return UserRole.admin;
    }
    return _currentUser.role;
  }

  Future<bool> registerWithEmailPassword({
    required String name,
    required String email,
    required String password,
  }) async {
    if (FirebaseService.isAvailable) {
      try {
        final res = await FirebaseService.registerWithEmail(
          name: name,
          email: email,
          password: password,
        );
        if (res != null) {
          _currentUser = _currentUser.copyWith(
            id: res.uid,
            name: res.name,
            email: res.email,
            role: res.role,
          );
          _isSignedIn = true;
          showToast('Account created for ${res.name}.');
          notifyListeners();
          syncCommunityFromFirebase();
          return true;
        }
      } catch (e) {
        showToast('Sign up failed: $e');
        return false;
      }
    }
    registerAccount(name: name, email: email);
    return true;
  }

  Future<UserRole?> signInWithGoogle() async {
    if (FirebaseService.isAvailable) {
      try {
        final res = await FirebaseService.signInWithGoogle();
        if (res == null) {
          showToast('Google sign-in cancelled.');
          return null;
        }
        _currentUser = _currentUser.copyWith(
          id: res.uid,
          name: res.name,
          email: res.email,
          role: res.role,
        );
        _isSignedIn = true;
        showToast('Signed in with Google as ${res.name}.');
        notifyListeners();
        syncCommunityFromFirebase();
        return res.role;
      } catch (e) {
        showToast('Google sign-in failed: $e');
        return null;
      }
    }
    showToast('Google Sign-In is unavailable offline.');
    return null;
  }

  void registerAccount({required String name, required String email}) {
    _currentUser = _currentUser.copyWith(
      name: name.trim().isNotEmpty ? name.trim() : 'Subanen Learner',
      email: email.trim().isNotEmpty ? email.trim() : _currentUser.email,
      role: UserRole.learner,
    );
    _isSignedIn = true;
    showToast('Account created for ${_currentUser.name}.');
    notifyListeners();
  }

  void signOut() {
    unawaited(_communitySubscription?.cancel());
    _communitySubscription = null;
    FirebaseService.signOut();
    _isSignedIn = false;
    _currentUser = _currentUser.copyWith(
      name: 'Guest Learner',
      email: 'guest@subanen.app',
      role: UserRole.learner,
    );
    showToast('Signed out.');
    notifyListeners();
  }

  void addTranslationHistory({
    required String sourceText,
    required String translatedText,
    required String direction,
  }) {
    final s = sourceText.trim();
    final t = translatedText.trim();
    if (s.isEmpty || t.isEmpty) return;
    _translationHistory.removeWhere(
      (item) =>
          item.sourceText.toLowerCase() == s.toLowerCase() &&
          item.direction == direction,
    );
    _translationHistory.insert(
      0,
      TranslationHistoryItem(
        sourceText: s,
        translatedText: t,
        direction: direction,
        timestamp: DateTime.now(),
      ),
    );
    if (_translationHistory.length > 50) {
      _translationHistory.removeRange(50, _translationHistory.length);
    }
    FirebaseService.saveTranslationHistory(
      sourceText: s,
      translatedText: t,
      direction: direction,
    );
    notifyListeners();
  }

  void clearTranslationHistory() {
    _translationHistory.clear();
    _recentSearches.clear();
    showToast('Translation history cleared.');
    notifyListeners();
  }

  void setRole(UserRole role) {
    _currentUser = _currentUser.copyWith(role: role);
    notifyListeners();
  }

  void updateName(String name) {
    _currentUser = _currentUser.copyWith(
      name: name.trim().isEmpty ? 'Your name' : name.trim(),
    );
    showToast('Profile updated.');
    notifyListeners();
  }

  void toggleReviewNotifications() {
    _currentUser = _currentUser.copyWith(
      reviewNotifications: !_currentUser.reviewNotifications,
    );
    notifyListeners();
  }

  void toggleAutoplay() {
    _currentUser = _currentUser.copyWith(
      autoplayPronunciation: !_currentUser.autoplayPronunciation,
    );
    notifyListeners();
  }

  void requestReviewerRole() {
    if (!_currentUser.requestedReviewer) {
      _currentUser = _currentUser.copyWith(requestedReviewer: true);
      showToast('Request sent. An admin will review it.');
      notifyListeners();
    }
  }

  void setSearchDirection(String dir) {
    _searchDirection = dir;
    notifyListeners();
  }

  void setSelectedDialect(String dialect) {
    if (_selectedDialect == dialect) return;
    _selectedDialect = dialect;
    notifyListeners();
  }

  bool _matchesDialect(_SearchIndexItem item, String filter) {
    switch (filter) {
      case 'Noun':
      case 'Verb':
      case 'Adjective':
      case 'Adverb':
      case 'Pronoun':
      case 'Particle':
        return item.entry.partOfSpeech.toLowerCase() == filter.toLowerCase();
      case 'Community':
        return item.entry.submittedBy != 'SIL Central Subanen Dictionary';
      default:
        return true;
    }
  }

  void swapDirection() {
    if (_searchDirection == 'Subanen → Filipino') {
      _searchDirection = 'Filipino → Subanen';
    } else if (_searchDirection == 'Filipino → Subanen') {
      _searchDirection = 'Subanen → Filipino';
    } else if (_searchDirection == 'Subanen → English') {
      _searchDirection = 'English → Subanen';
    } else {
      _searchDirection = 'Subanen → English';
    }
    notifyListeners();
  }

  List<LexiconEntry> searchMatches(
    String query, {
    String? dialect,
    int limit = 25,
  }) {
    final clean = query.trim().toLowerCase();
    if (clean.isEmpty) return const [];
    final activeDialect = dialect ?? _selectedDialect;

    final exact = <LexiconEntry>[];
    final prefix = <LexiconEntry>[];
    final contains = <LexiconEntry>[];
    final tagalogGlosses = TagalogBridge.expandToEnglish(clean);

    for (final item in _searchIndex) {
      if (!_matchesDialect(item, activeDialect)) continue;
      final tagalogMatch =
          tagalogGlosses.isNotEmpty &&
          tagalogGlosses.any(
            (g) =>
                RegExp(r'\b' + RegExp.escape(g) + r'\b')
                    .hasMatch(item.englishLower),
          );

      if (item.subanenLower == clean ||
          item.filipinoLower == clean ||
          item.englishLower == clean) {
        exact.add(item.entry);
      } else if (item.subanenLower.startsWith(clean) ||
          item.filipinoLower.startsWith(clean) ||
          item.englishLower.startsWith(clean) ||
          tagalogMatch) {
        prefix.add(item.entry);
      } else if (contains.length < limit &&
          (item.subanenLower.contains(clean) ||
              item.filipinoLower.contains(clean) ||
              item.englishLower.contains(clean))) {
        contains.add(item.entry);
      }
      if (exact.length + prefix.length >= limit) break;
    }

    final results = <LexiconEntry>[...exact, ...prefix, ...contains];
    if (results.length > limit) {
      return results.sublist(0, limit);
    }
    return results;
  }

  void addRecentSearch(String query) {
    final clean = query.trim();
    if (clean.isEmpty) return;
    _recentSearches.remove(clean);
    _recentSearches.insert(0, clean);
    if (_recentSearches.length > 5) {
      _recentSearches = _recentSearches.sublist(0, 5);
    }
    notifyListeners();
  }

  LexiconEntry? findVerifiedEntry(String query, {String? dialect}) {
    final clean = query.trim().toLowerCase();
    if (clean.isEmpty) return _lexicon.isNotEmpty ? _lexicon.first : null;
    final activeDialect = dialect ?? _selectedDialect;

    LexiconEntry? prefixMatch;
    LexiconEntry? containsMatch;
    final tagalogGlosses = TagalogBridge.expandToEnglish(clean);

    for (final item in _searchIndex) {
      if (!_matchesDialect(item, activeDialect)) continue;
      if (item.subanenLower == clean ||
          item.filipinoLower == clean ||
          item.englishLower == clean) {
        return item.entry;
      }
      final tagalogMatch =
          tagalogGlosses.isNotEmpty &&
          tagalogGlosses.any(
            (g) =>
                RegExp(r'\b' + RegExp.escape(g) + r'\b')
                    .hasMatch(item.englishLower),
          );
      prefixMatch ??=
          (item.subanenLower.startsWith(clean) ||
              item.filipinoLower.startsWith(clean) ||
              item.englishLower.startsWith(clean) ||
              tagalogMatch)
          ? item.entry
          : null;
      containsMatch ??=
          (item.subanenLower.contains(clean) ||
              item.filipinoLower.contains(clean) ||
              item.englishLower.contains(clean))
          ? item.entry
          : null;
    }
    return prefixMatch ?? containsMatch;
  }

  void setAiApiKey(String key) {
    _aiApiKey = key.trim();
    showToast(
      _aiApiKey.isEmpty ? 'AI API key cleared.' : 'Gemini AI API key saved.',
    );
    notifyListeners();
  }

  List<LexiconEntry> _buildAiGroundingContext(String clean) {
    const stopWords = {
      'the',
      'a',
      'an',
      'is',
      'are',
      'was',
      'were',
      'to',
      'of',
      'in',
      'on',
      'at',
      'for',
      'and',
      'or',
      'ng',
      'na',
      'sa',
      'ang',
      'mga',
      'si',
      'ni',
    };
    const subanenPrefixes = [
      'mig',
      'mog',
      'peg',
      'min',
      'ka',
      'ki',
      'ma',
      'mi',
    ];

    final contextMap = <String, LexiconEntry>{};
    void addMatches(String term, int limit) {
      for (final entry in searchMatches(term, dialect: 'All', limit: limit)) {
        contextMap[entry.id] = entry;
        if (contextMap.length >= 24) break;
      }
    }

    addMatches(clean, 8);
    if (contextMap.length < 24) {
      final tokens = clean
          .toLowerCase()
          .split(RegExp(r'[^a-zA-Z0-9\u00C0-\u024F\-]+'))
          .where((t) => t.length >= 2 && !stopWords.contains(t));

      for (final token in tokens) {
        if (contextMap.length >= 24) break;
        addMatches(token, 4);

        // Expand Tagalog words to English glosses for SIL lookup
        for (final gloss in TagalogBridge.expandToEnglish(token)) {
          if (contextMap.length >= 24) break;
          addMatches(gloss, 3);
        }

        // Strip common Central Subanen prefixes to match dictionary root words
        for (final prefix in subanenPrefixes) {
          if (token.length > prefix.length + 2 && token.startsWith(prefix)) {
            addMatches(token.substring(prefix.length), 3);
          }
        }
      }
    }
    return contextMap.values.toList();
  }

  Future<LexiconEntry> searchWithAi(String query) async {
    final clean = query.trim();
    if (clean.isEmpty) return generateAiSuggestion(clean);

    // 1. Return exact SIL / admin-verified entry immediately to guarantee 100% lexical accuracy
    final lower = clean.toLowerCase();
    for (final item in _searchIndex) {
      if (item.subanenLower == lower ||
          item.englishLower == lower ||
          (item.filipinoLower.isNotEmpty && item.filipinoLower == lower)) {
        return item.entry;
      }
    }

    if (!hasAiApiKey) {
      return generateAiSuggestion(clean);
    }

    final dictionaryContext = _buildAiGroundingContext(clean);

    try {
      return await AiTranslationService.translate(
        query: clean,
        direction: _searchDirection,
        dialect: _selectedDialect,
        apiKey: _aiApiKey,
        dictionaryContext: dictionaryContext,
        submittedBy: _currentUser.name,
      );
    } on AiServiceException catch (e) {
      showToast(e.message);
      return generateAiSuggestion(clean);
    } catch (_) {
      showToast('AI lookup failed. Showing offline approximation.');
      return generateAiSuggestion(clean);
    }
  }

  LexiconEntry generateAiSuggestion(String query) {
    final isFilToSub = _searchDirection.startsWith('Filipino');
    final isEngToSub = _searchDirection.startsWith('English');

    String subanen = query;
    String filipino = 'Salin sa Filipino (AI suggestion)';
    String english = 'English translation (AI suggestion)';

    if (isFilToSub) {
      filipino = query;
      subanen = '$query (Subanen approximation)';
      english = 'English equivalent of $query';
    } else if (isEngToSub) {
      english = query;
      subanen = '$query (Subanen approximation)';
      filipino = 'Filipino equivalent of $query';
    }

    return LexiconEntry(
      id: 'ai-${DateTime.now().millisecondsSinceEpoch}',
      subanen: subanen,
      phonetic: '/un·ve·ri·fied/',
      filipino: filipino,
      english: english,
      partOfSpeech: 'Phrase',
      meaning: 'Generated by pretrained multilingual AI. Not yet reviewed by a Subanen native speaker.',
      isVerified: false,
      isAiSuggestion: true,
      hasAudio: false,
      status: EntryStatus.pending,
      submittedBy: _currentUser.name,
    );
  }

  void toggleSaveWord(String entryId) {
    final idx = _lexicon.indexWhere((e) => e.id == entryId);
    if (idx != -1) {
      final entry = _lexicon[idx];
      final newSaved = !entry.isSaved;
      final updated = entry.copyWith(isSaved: newSaved);
      _lexicon[idx] = updated;
      if (idx < _searchIndex.length) {
        _searchIndex[idx] = _SearchIndexItem.fromEntry(updated);
      }
      _currentUser = _currentUser.copyWith(
        savedCount: newSaved
            ? _currentUser.savedCount + 1
            : _currentUser.savedCount - 1,
      );
      FirebaseService.saveBookmark(entry: updated, isSaved: newSaved);
      showToast(newSaved ? 'Saved to your words.' : 'Removed from your words.');
      notifyListeners();
    }
  }

  void toggleSavePhrase(int phraseId) {
    final idx = _phrasebook.indexWhere((p) => p.id == phraseId);
    if (idx != -1) {
      final phrase = _phrasebook[idx];
      final newSaved = !phrase.isSaved;
      _phrasebook[idx] = phrase.copyWith(isSaved: newSaved);
      showToast(
        newSaved ? 'Saved to your phrases.' : 'Removed from saved phrases.',
      );
      notifyListeners();
    }
  }

  void submitContribution({
    required String subanen,
    required String filipino,
    required String english,
    String? example,
    bool hasAudio = false,
  }) {
    final newEntry = LexiconEntry(
      id: 'contrib-${DateTime.now().millisecondsSinceEpoch}',
      subanen: subanen.trim(),
      phonetic: '/${subanen.trim().toLowerCase()}/',
      filipino: filipino.trim(),
      english: english.trim(),
      partOfSpeech: subanen.trim().contains(' ') ? 'Phrase' : 'Word',
      meaning:
          'Contributed by ${_currentUser.name} awaiting community speaker verification.',
      exampleSubanen: example?.trim() ?? '',
      exampleFilipino: '',
      exampleEnglish: '',
      culturalNote: 'Submitted with informed speaker consent to safeguard Subanen heritage.',
      isVerified: false,
      isAiSuggestion: false,
      hasAudio: hasAudio,
      audioDurationSeconds: hasAudio ? 3 : 0,
      category: 'General',
      submittedBy: _currentUser.name,
      status: EntryStatus.pending,
    );

    _pendingReviewQueue.insert(0, newEntry);
    _currentUser = _currentUser.copyWith(
      entriesCount: _currentUser.entriesCount + 1,
    );
    FirebaseService.saveCommunityEntry(newEntry);
    addNotification(
      title: 'Word Submitted for Review',
      body: '"${newEntry.subanen}" is awaiting admin verification.',
      type: 'community',
    );
    showToast('Submitted for review. Thank you for contributing!');
    notifyListeners();
  }

  void adminAddVerifiedWord({
    required String subanen,
    required String english,
    required String filipino,
    String phonetic = '',
    String partOfSpeech = 'Word',
    String exampleSubanen = '',
    String culturalNote = '',
  }) {
    final cleanSub = subanen.trim();
    if (cleanSub.isEmpty) return;
    final entry = LexiconEntry(
      id: 'admin-${DateTime.now().millisecondsSinceEpoch}',
      subanen: cleanSub,
      dialect: 'Central Subanen (Admin Verified)',
      phonetic: phonetic.trim().isNotEmpty
          ? phonetic.trim()
          : '/${cleanSub.toLowerCase()}/',
      filipino: filipino.trim(),
      english: english.trim(),
      partOfSpeech: partOfSpeech,
      meaning: english.trim(),
      exampleSubanen: exampleSubanen.trim(),
      culturalNote: culturalNote.trim(),
      isVerified: true,
      isAiSuggestion: false,
      submittedBy: _currentUser.name,
      status: EntryStatus.verified,
    );
    _approvedEntries.insert(0, entry);
    _lexicon.insert(0, entry);
    _rebuildSearchIndex();
    FirebaseService.saveCommunityEntry(entry);
    addNotification(
      title: 'New Verified Word Published',
      body: '"$cleanSub" was published to the dictionary by Admin.',
      type: 'community',
    );
    showToast('Published "$cleanSub" to Firebase & Community Hub.');
    notifyListeners();
  }

  void sendAiForReview(LexiconEntry aiEntry) {
    final entry = aiEntry.copyWith(
      status: EntryStatus.pending,
      submittedBy: _currentUser.name,
      submittedAt: DateTime.now(),
    );
    _pendingReviewQueue.insert(0, entry);
    showToast('Sent to Subanen speaker-reviewers.');
    notifyListeners();
  }

  void reportIssue(LexiconEntry entry) {
    entry.isReported = !entry.isReported;
    showToast(
      entry.isReported
          ? 'Thanks. Our reviewers will look at this issue.'
          : 'Report withdrawn.',
    );
    notifyListeners();
  }

  void approveEntry(
    String id, {
    String? filipino,
    String? english,
    String? notes,
  }) {
    final idx = _pendingReviewQueue.indexWhere((e) => e.id == id);
    if (idx != -1) {
      final entry = _pendingReviewQueue.removeAt(idx);
      final approved = entry.copyWith(
        filipino: filipino ?? entry.filipino,
        english: english ?? entry.english,
        reviewerNotes: notes,
        isVerified: true,
        status: EntryStatus.verified,
      );
      _approvedEntries.insert(0, approved);
      _lexicon.insert(0, approved);
      _rebuildSearchIndex();
      FirebaseService.saveCommunityEntry(approved);
      addNotification(
        title: 'Community Word Approved',
        body: '"${approved.subanen}" is now live in the Community Hub.',
        type: 'community',
      );
      showToast('Entry approved and marked "Verified".');
      notifyListeners();
    }
  }

  void rejectEntry(String id, String reason) {
    final idx = _pendingReviewQueue.indexWhere((e) => e.id == id);
    if (idx != -1) {
      final entry = _pendingReviewQueue.removeAt(idx);
      final rejected = entry.copyWith(
        reviewerNotes: reason,
        status: EntryStatus.rejected,
      );
      _rejectedEntries.insert(0, rejected);
      FirebaseService.saveCommunityEntry(rejected);
      showToast('Entry returned or rejected with notes.');
      notifyListeners();
    }
  }

  void returnToQueue(String id) {
    final idx = _approvedEntries.indexWhere((e) => e.id == id);
    if (idx != -1) {
      final entry = _approvedEntries.removeAt(idx);
      _lexicon.removeWhere((e) => e.id == id);
      _rebuildSearchIndex();
      _pendingReviewQueue.insert(
        0,
        entry.copyWith(status: EntryStatus.pending, isVerified: false),
      );
      showToast('Entry moved back to pending review queue.');
      notifyListeners();
    }
  }
}

class _SearchIndexItem {
  final LexiconEntry entry;
  final String subanenLower;
  final String filipinoLower;
  final String englishLower;
  final String dialectLower;

  const _SearchIndexItem({
    required this.entry,
    required this.subanenLower,
    required this.filipinoLower,
    required this.englishLower,
    required this.dialectLower,
  });

  factory _SearchIndexItem.fromEntry(LexiconEntry entry) {
    return _SearchIndexItem(
      entry: entry,
      subanenLower: entry.subanen.trim().toLowerCase(),
      filipinoLower: entry.filipino.trim().toLowerCase(),
      englishLower: entry.english.trim().toLowerCase(),
      dialectLower: entry.dialect.trim().toLowerCase(),
    );
  }
}
