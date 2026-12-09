import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/lexicon_entry.dart';
import '../models/managed_user_account.dart';
import '../models/phrase_item.dart';
import '../models/subanen_variety.dart';
import '../models/user_profile.dart';
import '../data/sample_data.dart';
import '../data/dictionary_loader.dart';
import '../data/tagalog_bridge.dart';
import '../services/ai_api_key_storage.dart';
import '../services/ai_translation_service.dart';
import '../services/firebase_service.dart';
import '../services/security_utils.dart';

typedef CommunityEntrySaver = Future<void> Function(
  LexiconEntry entry, {
  Uint8List? audioBytes,
});

typedef TranslationCorrectionSaver = Future<void> Function({
  required LexiconEntry entry,
  required String proposedFilipino,
  required String proposedEnglish,
  required String submittedBy,
  required String notes,
});

class TranslationHistoryItem {
  final String? id;
  final String sourceText;
  final String translatedText;
  final String direction;
  final DateTime timestamp;

  const TranslationHistoryItem({
    this.id,
    required this.sourceText,
    required this.translatedText,
    required this.direction,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
    'sourceText': sourceText,
    'translatedText': translatedText,
    'direction': direction,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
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
  String _selectedSubanenVariety = SubanenVariety.central;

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
  final Map<String, String> _aiApiKeysByEmail = {};
  final Set<String> _loadedAiApiKeyUsers = {};
  final AiApiKeyStorage _aiApiKeyStorage;
  final CommunityEntrySaver _communityEntrySaver;
  final TranslationCorrectionSaver _translationCorrectionSaver;
  final LoginRateLimiter _loginRateLimiter = LoginRateLimiter();
  StreamSubscription<dynamic>? _accountStatusSubscription;
  String? _accountRestrictionReason;
  bool _isHandlingAccountRestriction = false;
  bool _isHandlingAccountDeletion = false;
  bool _accountDeletedNeedsRegistration = false;
  bool _disposed = false;
  String? _communitySyncError;

  bool get isLoginLocked => _loginRateLimiter.isLocked;
  int get loginLockRemainingSeconds => _loginRateLimiter.remainingSeconds;

  AppState({
    AiApiKeyStorage? aiApiKeyStorage,
    CommunityEntrySaver? communityEntrySaver,
    TranslationCorrectionSaver? translationCorrectionSaver,
  }) : _aiApiKeyStorage = aiApiKeyStorage ?? FirestoreAiApiKeyStorage(),
       _communityEntrySaver =
           communityEntrySaver ?? FirebaseService.saveCommunityEntry,
       _translationCorrectionSaver =
           translationCorrectionSaver ??
           FirebaseService.submitTranslationCorrection {
    _lexicon = [SampleData.initialLexicon.first];
    _rebuildSearchIndex();
    _pendingReviewQueue = [];
    _approvedEntries = [];
    _rejectedEntries = [];
    _phrasebook = List.from(SampleData.phrasebook);
    _loadFullDictionary();
    syncCommunityFromFirebase();
  }

  Future<void> syncCommunityFromFirebase() async {
    if (!FirebaseService.isAvailable) {
      _communitySyncError = 'Community posts need a Firebase connection.';
      return;
    }
    if (!FirebaseService.hasSignedInUser) {
      _communitySyncError = 'Sign in to load community posts.';
      return;
    }
    try {
      final remote = await FirebaseService.fetchCommunityEntries();
      final pendingCorrections = _currentUser.role == UserRole.admin
          ? await FirebaseService.fetchPendingCorrectionSuggestions()
          : const <LexiconEntry>[];
      final rejectedCorrections = _currentUser.role == UserRole.admin
          ? await FirebaseService.fetchRejectedCorrectionSuggestions()
          : const <LexiconEntry>[];
      final remoteById = {for (final entry in remote) entry.id: entry};
      final remoteApprovedIds = remote
          .where((entry) => entry.status == EntryStatus.verified)
          .map((entry) => entry.id)
          .toSet();
      final removedApprovedIds = _approvedEntries
          .where((entry) => !remoteApprovedIds.contains(entry.id))
          .map((entry) => entry.id)
          .toSet();
      _approvedEntries.removeWhere(
        (entry) => !remoteApprovedIds.contains(entry.id),
      );
      _lexicon.removeWhere((entry) => removedApprovedIds.contains(entry.id));
      _lexicon.removeWhere(
        (entry) =>
            entry.sourceCollection == 'community_entries' &&
            remoteById[entry.id]?.status != EntryStatus.verified,
      );
      final pendingCorrectionIds = pendingCorrections
          .map((entry) => entry.id)
          .toSet();
      _pendingReviewQueue.removeWhere((entry) {
        if (entry.isCorrectionSuggestion) {
          return !pendingCorrectionIds.contains(entry.id);
        }
        if (entry.isAiSuggestion) return false;
        final remoteEntry = remoteById[entry.id];
        return remoteEntry != null
            ? remoteEntry.status != EntryStatus.pending
            : entry.sourceCollection == 'community_entries' ||
                  entry.ownerUid != null;
      });
      final rejectedCorrectionIds = rejectedCorrections
          .map((entry) => entry.id)
          .toSet();
      _rejectedEntries.removeWhere((entry) {
        if (entry.isCorrectionSuggestion) {
          return !rejectedCorrectionIds.contains(entry.id);
        }
        final remoteEntry = remoteById[entry.id];
        return remoteEntry != null
            ? remoteEntry.status != EntryStatus.rejected
            : entry.sourceCollection == 'community_entries' ||
                  entry.ownerUid != null;
      });
      for (final entry in remote) {
        if (entry.status == EntryStatus.verified) {
          final approvedIndex = _approvedEntries.indexWhere(
            (e) => e.id == entry.id,
          );
          if (approvedIndex == -1) {
            _approvedEntries.insert(0, entry);
          } else {
            _approvedEntries[approvedIndex] = entry;
          }
          final lexiconIndex = _lexicon.indexWhere((e) => e.id == entry.id);
          if (lexiconIndex == -1) {
            _lexicon.insert(0, entry);
          } else {
            _lexicon[lexiconIndex] = entry;
          }
        } else if (entry.status == EntryStatus.pending) {
          final pendingIndex = _pendingReviewQueue.indexWhere(
            (e) => e.id == entry.id,
          );
          if (pendingIndex == -1) {
            _pendingReviewQueue.insert(0, entry);
          } else {
            _pendingReviewQueue[pendingIndex] = entry;
          }
        } else if (entry.status == EntryStatus.rejected) {
          final rejectedIndex = _rejectedEntries.indexWhere(
            (e) => e.id == entry.id,
          );
          if (rejectedIndex == -1) {
            _rejectedEntries.insert(0, entry);
          } else {
            _rejectedEntries[rejectedIndex] = entry;
          }
        }
      }
      for (final correction in pendingCorrections) {
        final correctionIndex = _pendingReviewQueue.indexWhere(
          (entry) => entry.id == correction.id,
        );
        if (correctionIndex == -1) {
          _pendingReviewQueue.insert(0, correction);
        } else {
          _pendingReviewQueue[correctionIndex] = correction;
        }
      }
      for (final correction in rejectedCorrections) {
        final correctionIndex = _rejectedEntries.indexWhere(
          (entry) => entry.id == correction.id,
        );
        if (correctionIndex == -1) {
          _rejectedEntries.insert(0, correction);
        } else {
          _rejectedEntries[correctionIndex] = correction;
        }
      }
      _communitySyncError = null;
      _rebuildSearchIndex();
      notifyListeners();
    } catch (e) {
      _communitySyncError = 'Could not refresh community posts. Check your connection and permissions.';
      debugPrint('Failed to sync community entries: $e');
      notifyListeners();
    }
  }

  String? get accountRestrictionReason => _accountRestrictionReason;

  void showAccountRestriction(String reason) {
    _accountRestrictionReason = reason;
    notifyListeners();
  }

  void clearAccountRestriction() {
    if (_accountRestrictionReason == null) return;
    _accountRestrictionReason = null;
    notifyListeners();
  }

  void _watchAccountStatus(String uid) {
    unawaited(_accountStatusSubscription?.cancel() ?? Future<void>.value());
    if (FirebaseService.currentUserUid != uid) return;
    try {
      _accountStatusSubscription = FirebaseService.watchUserAccount(uid).listen(
        (snapshot) {
          final data = snapshot.data();
          if (FirebaseService.isDeletedAccount(data)) {
            unawaited(_handleDeletedAccount());
            return;
          }
          final restriction = FirebaseService.accountRestrictionFrom(data);
          if (restriction != null) {
            unawaited(_handleAccountRestriction(restriction));
            return;
          }
          if (data != null) {
            final updatedRole = FirebaseService.parseRole(
              data['role'] as String?,
              _currentUser.email,
            );
            if (updatedRole != _currentUser.role) {
              _currentUser = _currentUser.copyWith(role: updatedRole);
              showToast(
                'Your account role is now ${updatedRole.displayName}.',
              );
              notifyListeners();
            }
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('Failed to monitor account status: $error');
        },
      );
    } on FirebaseException catch (error) {
      debugPrint('Failed to monitor account status: ${error.message}');
    }
  }

  Future<void> _handleAccountRestriction(
    AccountRestrictionException restriction,
  ) async {
    if (_isHandlingAccountRestriction) return;
    _isHandlingAccountRestriction = true;
    _accountRestrictionReason = restriction.message;
    _isSignedIn = false;
    notifyListeners();
    await _accountStatusSubscription?.cancel();
    _accountStatusSubscription = null;
    try {
      await FirebaseService.signOut();
    } on FirebaseException catch (error) {
      debugPrint('Failed to sign out restricted account: ${error.message}');
    }
    _clearUserSessionData();
    _currentUser = _currentUser.copyWith(
      name: 'Guest Learner',
      email: 'guest@subanen.app',
      role: UserRole.learner,
      savedCount: 0,
      entriesCount: 0,
      verifiedCount: 0,
    );
    _isHandlingAccountRestriction = false;
    notifyListeners();
  }

  bool get accountDeletedNeedsRegistration => _accountDeletedNeedsRegistration;

  void clearAccountDeletedNavigation() {
    _accountDeletedNeedsRegistration = false;
  }

  Future<void> _handleDeletedAccount() async {
    if (_isHandlingAccountDeletion) return;
    _isHandlingAccountDeletion = true;
    _isSignedIn = false;
    notifyListeners();
    await _accountStatusSubscription?.cancel();
    _accountStatusSubscription = null;
    try {
      await FirebaseService.signOut();
    } on FirebaseException catch (error) {
      debugPrint('Failed to sign out deleted account: ${error.message}');
    }
    _clearUserSessionData();
    _currentUser = _currentUser.copyWith(
      name: 'Guest Learner',
      email: 'guest@subanen.app',
      role: UserRole.learner,
      savedCount: 0,
      entriesCount: 0,
      verifiedCount: 0,
    );
    _accountDeletedNeedsRegistration = true;
    _isHandlingAccountDeletion = false;
    notifyListeners();
  }

  void _clearUserSessionData() {
    _aiApiKeysByEmail.clear();
    _loadedAiApiKeyUsers.clear();
    _translationHistory.clear();
    _recentSearches.clear();
    _pendingReviewQueue.clear();
    _rejectedEntries.clear();
    _notifications.clear();
    _studyStreak = 0;
    _wordsLearnedToday = 0;
    _lexicon = _lexicon
        .map((entry) => entry.isSaved ? entry.copyWith(isSaved: false) : entry)
        .toList();
    _rebuildSearchIndex();
  }

  Future<void> _hydrateUserWorkspace() async {
    if (!FirebaseService.hasSignedInUser) return;
    try {
      final results = await Future.wait([
        FirebaseService.fetchTranslationHistory(),
        FirebaseService.fetchSavedWordIds(),
        FirebaseService.fetchUserNotifications(),
      ]);
      final historyRows = results[0] as List<Map<String, dynamic>>;
      final savedIds = results[1] as Set<String>;
      final notificationRows = results[2] as List<Map<String, dynamic>>;

      _translationHistory
        ..clear()
        ..addAll(
          historyRows.map((row) {
            final ts = row['timestamp'];
            return TranslationHistoryItem(
              id: row['id'] as String?,
              sourceText: (row['sourceText'] as String?) ?? '',
              translatedText: (row['translatedText'] as String?) ?? '',
              direction: (row['direction'] as String?) ?? 'English → Subanen',
              timestamp: ts is Timestamp ? ts.toDate() : DateTime.now(),
            );
          }).where((item) => item.sourceText.isNotEmpty),
        );

      if (savedIds.isNotEmpty) {
        _lexicon = _lexicon
            .map(
              (entry) => savedIds.contains(entry.id)
                  ? entry.copyWith(isSaved: true)
                  : entry,
            )
            .toList();
        _rebuildSearchIndex();
        _currentUser = _currentUser.copyWith(savedCount: savedIds.length);
      }

      if (notificationRows.isNotEmpty) {
        _notifications
          ..clear()
          ..addAll(
            notificationRows.map((row) {
              final ts = row['timestamp'];
              return AppNotification(
                id: (row['id'] as String?) ?? 'notif',
                title: (row['title'] as String?) ?? 'Update',
                body: (row['body'] as String?) ?? '',
                timestamp: ts is Timestamp ? ts.toDate() : DateTime.now(),
                isRead: (row['isRead'] as bool?) ?? false,
                type: (row['type'] as String?) ?? 'dictionary',
              );
            }),
          );
      }
      notifyListeners();
    } catch (error) {
      debugPrint('Failed to hydrate user workspace: $error');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_accountStatusSubscription?.cancel());
    super.dispose();
  }

  Future<int?> uploadDictionaryToFirebase(
    List<LexiconEntry> entries, {
    required void Function(int uploaded, int total) onProgress,
  }) async {
    if (_currentUser.role != UserRole.admin) {
      showToast('Only admins can upload the dictionary.');
      return null;
    }

    try {
      await FirebaseService.uploadDictionaryEntries(
        entries,
        onProgress: onProgress,
      );
      return entries.length;
    } on FirebaseException catch (error) {
      showToast(
        'Could not upload dictionary to Firebase: '
        '${error.message ?? error.code}',
      );
      return null;
    }
  }

  void _rebuildSearchIndex() {
    _searchIndex = _lexicon
        .map((e) => _SearchIndexItem.fromEntry(e))
        .toList(growable: false);
  }

  Future<void> _loadFullDictionary() async {
    try {
      final bundledEntries = await DictionaryLoader.loadEntries();
      var overrides = <String, Map<String, dynamic>>{};
      if (FirebaseService.hasSignedInUser) {
        try {
          overrides = await FirebaseService.fetchDictionaryOverrides();
        } on FirebaseException catch (error) {
          showToast(
            'Could not load approved dictionary changes from Firebase: '
            '${error.message ?? error.code}',
          );
        }
      }

      LexiconEntry applyOverride(LexiconEntry entry) {
        final override = overrides[entry.id];
        if (override == null) return entry;
        return entry.copyWith(
          subanen: override['subanen'] is String
              ? override['subanen'] as String
              : null,
          phonetic: override['phonetic'] is String
              ? override['phonetic'] as String
              : null,
          filipino: override['filipino'] is String
              ? override['filipino'] as String
              : null,
          english: override['english'] is String
              ? override['english'] as String
              : null,
          partOfSpeech: override['partOfSpeech'] is String
              ? override['partOfSpeech'] as String
              : null,
          meaning: override['meaning'] is String
              ? override['meaning'] as String
              : null,
          category: override['category'] is String
              ? override['category'] as String
              : null,
        );
      }

      _lexicon.removeWhere(
        (entry) =>
            entry.sourceCollection != 'community_entries' &&
            entry.ownerUid == null &&
            overrides[entry.id]?['isDeleted'] == true,
      );
      for (var index = 0; index < _lexicon.length; index++) {
        final entry = _lexicon[index];
        if (entry.sourceCollection != 'community_entries' &&
            entry.ownerUid == null &&
            overrides.containsKey(entry.id)) {
          _lexicon[index] = applyOverride(entry);
        }
      }

      final existing = _lexicon
          .map((entry) => entry.subanen.trim().toLowerCase())
          .toSet();
      final additions = bundledEntries
          .where((entry) => overrides[entry.id]?['isDeleted'] != true)
          .map(applyOverride)
          .where(
            (entry) => !existing.contains(entry.subanen.trim().toLowerCase()),
          )
          .toList();
      _lexicon.addAll(additions);
      if (_disposed) return;
      if (additions.isNotEmpty || overrides.isNotEmpty) {
        _rebuildSearchIndex();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Failed to load bundled dictionary: $e');
    }
  }

  Future<void> refreshDictionary() => _loadFullDictionary();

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
  String? get communitySyncError => _communitySyncError;
  List<LexiconEntry> get savedLexiconEntries =>
      _lexicon.where((e) => e.isSaved).toList(growable: false);
  List<LexiconEntry> get myContributions {
    final name = _currentUser.name.trim().toLowerCase();
    final uid = FirebaseService.currentUserUid;
    return [
      ..._pendingReviewQueue,
      ..._approvedEntries,
      ..._rejectedEntries,
    ].where((e) {
      if (uid != null && e.ownerUid == uid) return true;
      return e.submittedBy.trim().toLowerCase() == name;
    }).toList();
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
    unawaited(
      FirebaseService.updateUserPreferences(
        studyStreak: _studyStreak,
        wordsLearnedToday: _wordsLearnedToday,
      ).catchError((Object _) {}),
    );
    notifyListeners();
  }

  Future<void> markAllNotificationsRead() async {
    for (int i = 0; i < _notifications.length; i++) {
      _notifications[i] = _notifications[i].copyWith(isRead: true);
    }
    notifyListeners();
    try {
      await FirebaseService.markAllUserNotificationsRead();
    } catch (error) {
      debugPrint('Failed to mark notifications read: $error');
    }
  }

  Future<void> markNotificationRead(String id) async {
    final idx = _notifications.indexWhere((n) => n.id == id);
    if (idx == -1 || _notifications[idx].isRead) return;
    _notifications[idx] = _notifications[idx].copyWith(isRead: true);
    notifyListeners();
    try {
      await FirebaseService.markUserNotificationRead(id);
    } catch (error) {
      debugPrint('Failed to mark notification read: $error');
    }
  }

  void addNotification({
    required String title,
    required String body,
    String type = 'community',
  }) {
    final notification = AppNotification(
      id: 'notif-${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      body: body,
      timestamp: DateTime.now(),
      type: type,
    );
    _notifications.insert(0, notification);
    unawaited(
      FirebaseService.createUserNotification(
        title: title,
        body: body,
        type: type,
      ).catchError((Object _) => null),
    );
    notifyListeners();
  }

  bool get isSignedIn => _isSignedIn;
  bool get isDarkMode => _isDarkMode;

  void toggleThemeMode() {
    _isDarkMode = !_isDarkMode;
    unawaited(
      FirebaseService.updateUserPreferences(
        isDarkMode: _isDarkMode,
      ).catchError((Object _) {}),
    );
    notifyListeners();
  }

  String get searchDirection => _searchDirection;
  String get selectedDialect => _selectedDialect;
  String get selectedSubanenVariety => _selectedSubanenVariety;
  String get aiApiKey =>
      _aiApiKeysByEmail[_currentUser.email.trim().toLowerCase()] ?? '';
  bool get hasAiApiKey => aiApiKey.isNotEmpty;
  String? get toastMessage => _toastStack.isNotEmpty ? _toastStack.first : null;
  List<String> get toastStack => List.unmodifiable(_toastStack);

  int get pendingCount => _pendingReviewQueue.length;
  int get aiPendingCount =>
      _pendingReviewQueue.where((e) => e.isAiSuggestion).length;
  int get correctionPendingCount =>
      _pendingReviewQueue.where((e) => e.isCorrectionSuggestion).length;
  int get approvedEntryCount => _approvedEntries.length;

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

  Future<bool> loadAiApiKey() async {
    final userEmail = _currentUser.email.trim().toLowerCase();
    if (_loadedAiApiKeyUsers.contains(userEmail)) return true;

    try {
      final savedKey = await _aiApiKeyStorage.readForUser(userEmail);
      if (savedKey != null && savedKey.trim().isNotEmpty) {
        _aiApiKeysByEmail[userEmail] = savedKey.trim();
      }
      _loadedAiApiKeyUsers.add(userEmail);
      notifyListeners();
      return true;
    } on AiApiKeyStorageException catch (error) {
      showToast(error.message);
      return false;
    }
  }

  Future<bool> setAiApiKey(String key) async {
    final userEmail = _currentUser.email.trim().toLowerCase();
    final cleanKey = key.trim();
    try {
      if (cleanKey.isEmpty) {
        await _aiApiKeyStorage.deleteForUser(userEmail);
      } else {
        await _aiApiKeyStorage.writeForUser(userEmail, cleanKey);
      }
    } on AiApiKeyStorageException catch (error) {
      showToast(error.message);
      return false;
    }

    if (cleanKey.isEmpty) {
      _aiApiKeysByEmail.remove(userEmail);
      _loadedAiApiKeyUsers.add(userEmail);
      showToast('Gemini API key removed from Firestore.');
    } else {
      _aiApiKeysByEmail[userEmail] = cleanKey;
      _loadedAiApiKeyUsers.add(userEmail);
      showToast(
        'Your Gemini API key is saved to your private Firestore account.',
      );
    }
    return true;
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
      reviewNotifications: session.reviewNotifications,
      autoplayPronunciation: session.autoplayPronunciation,
      requestedReviewer: session.requestedReviewer,
    );
    _isDarkMode = session.isDarkMode;
    _studyStreak = session.studyStreak;
    _wordsLearnedToday = session.wordsLearnedToday;
    _isSignedIn = true;
    _watchAccountStatus(session.uid);
    unawaited(_loadFullDictionary());
    unawaited(syncCommunityFromFirebase());
    unawaited(_hydrateUserWorkspace());
    notifyListeners();
  }

  String _authErrorMessage(FirebaseAuthException error) =>
      SecurityUtils.safeErrorMessage(error);

  Future<UserRole?> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim();
    if (!SecurityUtils.isValidEmail(cleanEmail) || password.isEmpty) {
      showToast('Enter a valid email and password.');
      return null;
    }
    if (_loginRateLimiter.isLocked) {
      showToast(
        'Too many failed attempts. Wait ${_loginRateLimiter.remainingSeconds}s and try again.',
      );
      return null;
    }
    if (FirebaseService.isAvailable) {
      try {
        final res = await FirebaseService.signInWithEmail(
          email: cleanEmail,
          password: password,
        );
        if (res != null) {
          _loginRateLimiter.reset();
          _currentUser = _currentUser.copyWith(
            id: res.uid,
            name: res.name,
            email: res.email,
            role: res.role,
            reviewNotifications: res.reviewNotifications,
            autoplayPronunciation: res.autoplayPronunciation,
            requestedReviewer: res.requestedReviewer,
          );
          _isDarkMode = res.isDarkMode;
          _studyStreak = res.studyStreak;
          _wordsLearnedToday = res.wordsLearnedToday;
          _isSignedIn = true;
          _watchAccountStatus(res.uid);
          unawaited(_loadFullDictionary());
          unawaited(syncCommunityFromFirebase());
          unawaited(_hydrateUserWorkspace());
          showToast('Signed in as ${res.name}.');
          notifyListeners();
          return res.role;
        }
      } on AccountRestrictionException catch (error) {
        _accountRestrictionReason = error.message;
        showToast(error.message);
        return null;
      } on DeletedAccountException catch (error) {
        showToast(error.message);
        return null;
      } on FirebaseAuthException catch (error) {
        final lockedNow = _loginRateLimiter.recordFailure();
        if (lockedNow) {
          showToast(
            'Too many failed attempts. Sign-in locked for ${SecurityUtils.lockoutDuration.inSeconds} seconds.',
          );
        } else {
          showToast(_authErrorMessage(error));
        }
        return null;
      } catch (e) {
        _loginRateLimiter.recordFailure();
        showToast(
          SecurityUtils.safeErrorMessage(
            e,
            fallback: 'Sign in failed. Please check your credentials.',
          ),
        );
        return null;
      }
      return null;
    }

    if (SecurityUtils.isTestEnvironment) {
      final isAdmin = cleanEmail.toLowerCase() == FirebaseService.adminEmail;
      signIn(email: cleanEmail);
      if (isAdmin) {
        setRole(UserRole.admin);
        return UserRole.admin;
      }
      return _currentUser.role;
    }

    showToast(
      'Sign in requires a Firebase connection. Check your internet connection and try again.',
    );
    return null;
  }

  Future<bool> sendPasswordResetEmail(String email) async {
    final cleanEmail = email.trim();
    if (!SecurityUtils.isValidEmail(cleanEmail)) {
      showToast('Enter a valid email address.');
      return false;
    }
    if (!FirebaseService.isAvailable) {
      showToast('Password reset is unavailable without a Firebase connection.');
      return false;
    }
    try {
      await FirebaseService.sendPasswordResetEmail(cleanEmail);
      showToast(
        'If an account exists for this email, a reset link has been sent.',
      );
      return true;
    } on FirebaseAuthException catch (error) {
      showToast('Could not send reset email: ${_authErrorMessage(error)}');
      return false;
    } on FirebaseException catch (error) {
      showToast(
        'Could not send reset email: ${SecurityUtils.safeErrorMessage(error)}',
      );
      return false;
    }
  }

  Future<bool> registerWithEmailPassword({
    required String name,
    required String email,
    required String password,
  }) async {
    final cleanName = SecurityUtils.sanitizeInput(
      name,
      maxLength: SecurityUtils.maxNameLength,
    );
    final cleanEmail = email.trim();
    if (cleanName.isEmpty || !SecurityUtils.isValidEmail(cleanEmail)) {
      showToast('Enter your full name and a valid email address.');
      return false;
    }
    final passwordIssue = SecurityUtils.validatePasswordStrength(password);
    if (passwordIssue != null) {
      showToast(passwordIssue);
      return false;
    }
    if (FirebaseService.isAvailable) {
      try {
        final res = await FirebaseService.registerWithEmail(
          name: cleanName,
          email: cleanEmail,
          password: password,
        );
        if (res != null) {
          _loginRateLimiter.reset();
          _currentUser = _currentUser.copyWith(
            id: res.uid,
            name: res.name,
            email: res.email,
            role: res.role,
            savedCount: 0,
            entriesCount: 0,
            verifiedCount: 0,
          );
          _isSignedIn = true;
          _watchAccountStatus(res.uid);
          unawaited(_loadFullDictionary());
          unawaited(syncCommunityFromFirebase());
          unawaited(_hydrateUserWorkspace());
          showToast('Account created for ${res.name}.');
          notifyListeners();
          return true;
        }
      } on FirebaseAuthException catch (error) {
        showToast(_authErrorMessage(error));
        return false;
      } on FirebaseException catch (error) {
        showToast(
          'Could not save your account profile: '
          '${SecurityUtils.safeErrorMessage(error)} You can retry sign-up with the same details.',
        );
        return false;
      } catch (e) {
        showToast(
          SecurityUtils.safeErrorMessage(
            e,
            fallback: 'Sign up failed. Please try again.',
          ),
        );
        return false;
      }
    }
    showToast(
      'Account creation needs a Firebase connection. Check your internet connection and try again.',
    );
    return false;
  }

  Future<UserRole?> signInWithGoogle() async {
    if (FirebaseService.isAvailable) {
      try {
        final res = await FirebaseService.signInWithGoogle();
        if (res == null) {
          showToast('Google sign-in cancelled.');
          return null;
        }
        _loginRateLimiter.reset();
        _currentUser = _currentUser.copyWith(
          id: res.uid,
          name: res.name,
          email: res.email,
          role: res.role,
          reviewNotifications: res.reviewNotifications,
          autoplayPronunciation: res.autoplayPronunciation,
          requestedReviewer: res.requestedReviewer,
        );
        _isDarkMode = res.isDarkMode;
        _studyStreak = res.studyStreak;
        _wordsLearnedToday = res.wordsLearnedToday;
        _isSignedIn = true;
        _watchAccountStatus(res.uid);
        unawaited(_loadFullDictionary());
        unawaited(syncCommunityFromFirebase());
        unawaited(_hydrateUserWorkspace());
        showToast('Signed in with Google as ${res.name}.');
        notifyListeners();
        return res.role;
      } on AccountRestrictionException catch (error) {
        _accountRestrictionReason = error.message;
        showToast(error.message);
        return null;
      } catch (e) {
        showToast(
          SecurityUtils.safeErrorMessage(
            e,
            fallback: 'Google sign-in failed. Please try again.',
          ),
        );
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

  Future<void> signOut() async {
    await _accountStatusSubscription?.cancel();
    _accountStatusSubscription = null;
    if (FirebaseService.hasSignedInUser) {
      await FirebaseService.recordSecurityActivity(
        action: 'User signed out',
        details: 'Session ended cleanly by user.',
      );
    }
    await FirebaseService.signOut();
    _clearUserSessionData();
    _accountRestrictionReason = null;
    _isSignedIn = false;
    _currentUser = _currentUser.copyWith(
      id: 'usr-guest',
      name: 'Guest Learner',
      email: 'guest@subanen.app',
      role: UserRole.learner,
      savedCount: 0,
      entriesCount: 0,
      verifiedCount: 0,
      requestedReviewer: false,
    );
    showToast('Signed out.');
    notifyListeners();
  }

  Future<bool> deleteCommunityPost(String entryId) async {
    if (_currentUser.role != UserRole.admin) {
      showToast('Only admins can delete community posts.');
      return false;
    }
    LexiconEntry? audioEntry;
    for (final entry in [
      ..._approvedEntries,
      ..._pendingReviewQueue,
      ..._rejectedEntries,
    ]) {
      if (entry.id == entryId) {
        audioEntry = entry;
        break;
      }
    }
    try {
      await FirebaseService.deleteCommunityEntry(
        entryId,
        audioId: audioEntry?.audioId ?? entryId,
        itemLabel: audioEntry?.subanen,
      );
    } on FirebaseException catch (error) {
      showToast(
        'Could not delete the community post: '
        '${error.message ?? error.code}',
      );
      return false;
    }
    _approvedEntries.removeWhere((entry) => entry.id == entryId);
    _pendingReviewQueue.removeWhere((entry) => entry.id == entryId);
    _rejectedEntries.removeWhere((entry) => entry.id == entryId);
    _lexicon.removeWhere((entry) => entry.id == entryId);
    _rebuildSearchIndex();
    showToast('Community post deleted.');
    notifyListeners();
    return true;
  }

  Future<void> addTranslationHistory({
    required String sourceText,
    required String translatedText,
    required String direction,
  }) async {
    final s = SecurityUtils.sanitizeInput(
      sourceText,
      maxLength: SecurityUtils.maxTranslationLength,
    );
    final t = SecurityUtils.sanitizeInput(
      translatedText,
      maxLength: SecurityUtils.maxTranslationLength,
    );
    if (s.isEmpty || t.isEmpty) return;
    _translationHistory.removeWhere(
      (item) =>
          item.sourceText.toLowerCase() == s.toLowerCase() &&
          item.direction == direction,
    );
    final newItem = TranslationHistoryItem(
      sourceText: s,
      translatedText: t,
      direction: direction,
      timestamp: DateTime.now(),
    );
    _translationHistory.insert(0, newItem);
    if (_translationHistory.length > 50) {
      _translationHistory.removeRange(50, _translationHistory.length);
    }
    notifyListeners();
    try {
      final docId = await FirebaseService.saveTranslationHistory(
        sourceText: s,
        translatedText: t,
        direction: direction,
      );
      if (docId != null) {
        final idx = _translationHistory.indexOf(newItem);
        if (idx != -1) {
          _translationHistory[idx] = TranslationHistoryItem(
            id: docId,
            sourceText: s,
            translatedText: t,
            direction: direction,
            timestamp: newItem.timestamp,
          );
          notifyListeners();
        }
      }
    } catch (error) {
      debugPrint('Failed to save translation history: $error');
    }
  }

  Future<void> deleteHistoryItem(int index) async {
    if (index < 0 || index >= _translationHistory.length) return;
    final removed = _translationHistory.removeAt(index);
    notifyListeners();
    if (removed.id != null) {
      try {
        await FirebaseService.deleteTranslationHistoryItem(removed.id!);
      } catch (error) {
        showToast(
          SecurityUtils.safeErrorMessage(
            error,
            fallback: 'Could not delete history item.',
          ),
        );
      }
    }
  }

  Future<void> clearTranslationHistory() async {
    _translationHistory.clear();
    _recentSearches.clear();
    notifyListeners();
    try {
      await FirebaseService.clearTranslationHistory();
      showToast('Translation history cleared.');
    } catch (error) {
      showToast(
        SecurityUtils.safeErrorMessage(
          error,
          fallback: 'Cleared local history, but cloud sync failed.',
        ),
      );
    }
  }

  void setRole(UserRole role) {
    _currentUser = _currentUser.copyWith(role: role);
    notifyListeners();
  }

  Future<void> updateName(String name) async {
    final clean = SecurityUtils.sanitizeInput(
      name,
      maxLength: SecurityUtils.maxNameLength,
    );
    final nextName = clean.isEmpty ? 'Your name' : clean;
    final previousName = _currentUser.name;
    _currentUser = _currentUser.copyWith(name: nextName);
    notifyListeners();
    try {
      await FirebaseService.updateUserProfileName(nextName);
      showToast('Profile updated.');
    } catch (error) {
      _currentUser = _currentUser.copyWith(name: previousName);
      notifyListeners();
      showToast(
        SecurityUtils.safeErrorMessage(
          error,
          fallback: 'Could not save profile name.',
        ),
      );
    }
  }

  void toggleReviewNotifications() {
    _currentUser = _currentUser.copyWith(
      reviewNotifications: !_currentUser.reviewNotifications,
    );
    unawaited(
      FirebaseService.updateUserPreferences(
        reviewNotifications: _currentUser.reviewNotifications,
      ).catchError((Object _) {}),
    );
    notifyListeners();
  }

  void toggleAutoplay() {
    _currentUser = _currentUser.copyWith(
      autoplayPronunciation: !_currentUser.autoplayPronunciation,
    );
    unawaited(
      FirebaseService.updateUserPreferences(
        autoplayPronunciation: _currentUser.autoplayPronunciation,
      ).catchError((Object _) {}),
    );
    notifyListeners();
  }

  Future<void> requestReviewerRole() async {
    if (!_currentUser.requestedReviewer) {
      _currentUser = _currentUser.copyWith(requestedReviewer: true);
      notifyListeners();
      try {
        await FirebaseService.updateUserPreferences(requestedReviewer: true);
        await FirebaseService.recordSecurityActivity(
          action: 'Requested reviewer role',
          details: 'User requested elevated reviewer access.',
        );
      } catch (error) {
        debugPrint('Failed to persist role request: $error');
      }
      showToast('Request sent. An admin will review it.');
    }
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      await FirebaseService.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      showToast('Password updated.');
      return true;
    } catch (error) {
      showToast(
        SecurityUtils.safeErrorMessage(
          error,
          fallback: 'Could not update password.',
        ),
      );
      return false;
    }
  }

  Future<bool> deleteOwnAccount({String? currentPassword}) async {
    try {
      await _accountStatusSubscription?.cancel();
      _accountStatusSubscription = null;
      await FirebaseService.deleteOwnAccount(currentPassword: currentPassword);
      _clearUserSessionData();
      _isSignedIn = false;
      _currentUser = _currentUser.copyWith(
        id: 'usr-guest',
        name: 'Guest Learner',
        email: 'guest@subanen.app',
        role: UserRole.learner,
        savedCount: 0,
        entriesCount: 0,
        verifiedCount: 0,
        requestedReviewer: false,
      );
      showToast('Your account profile has been deleted.');
      notifyListeners();
      return true;
    } catch (error) {
      showToast(
        SecurityUtils.safeErrorMessage(
          error,
          fallback: 'Could not delete account.',
        ),
      );
      return false;
    }
  }

  Future<bool> submitSecurityReport({
    required String category,
    required String description,
    String targetReference = '',
  }) async {
    try {
      await FirebaseService.submitSecurityReport(
        category: category,
        description: description,
        targetReference: targetReference,
      );
      addNotification(
        title: 'Security Report Submitted',
        body: 'Your $category report was logged for administrator review.',
        type: 'security',
      );
      showToast('Security report submitted to administrators.');
      return true;
    } catch (error) {
      showToast(
        SecurityUtils.safeErrorMessage(
          error,
          fallback: 'Could not submit security report.',
        ),
      );
      return false;
    }
  }

  String exportPersonalBackupJson() {
    final savedIds = savedLexiconEntries.map((e) => e.id).toList();
    return const JsonEncoder.withIndent('  ').convert({
      'app': 'SubaLingua',
      'schemaVersion': 1,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'user': {'name': _currentUser.name, 'email': _currentUser.email},
      'savedWordIds': savedIds,
      'history': _translationHistory.map((item) => item.toJson()).toList(),
    });
  }

  Future<bool> restorePersonalBackupJson(String rawJson) async {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Backup must be a JSON object.');
      }
      final savedIdsRaw = decoded['savedWordIds'];
      final historyRaw = decoded['history'];
      if (savedIdsRaw is! List || historyRaw is! List) {
        throw const FormatException(
          'Backup JSON is missing savedWordIds or history.',
        );
      }

      final targetIds = savedIdsRaw.whereType<String>().toSet();
      var restoredSavedCount = 0;
      for (var i = 0; i < _lexicon.length; i++) {
        final entry = _lexicon[i];
        if (targetIds.contains(entry.id) && !entry.isSaved) {
          final updated = entry.copyWith(isSaved: true);
          _lexicon[i] = updated;
          restoredSavedCount++;
          unawaited(
            FirebaseService.saveBookmark(
              entry: updated,
              isSaved: true,
            ).catchError((Object _) {}),
          );
        }
      }
      if (restoredSavedCount > 0) {
        _rebuildSearchIndex();
        _currentUser = _currentUser.copyWith(
          savedCount: savedLexiconEntries.length,
        );
      }

      var restoredHistoryCount = 0;
      for (final raw in historyRaw.reversed) {
        if (raw is! Map) continue;
        final source = (raw['sourceText'] as String?)?.trim() ?? '';
        final target = (raw['translatedText'] as String?)?.trim() ?? '';
        final direction =
            (raw['direction'] as String?)?.trim() ?? 'English → Subanen';
        if (source.isEmpty || target.isEmpty) continue;
        final exists = _translationHistory.any(
          (h) =>
              h.sourceText.toLowerCase() == source.toLowerCase() &&
              h.direction == direction,
        );
        if (!exists) {
          final tsRaw = raw['timestamp'];
          final ts = tsRaw is String
              ? (DateTime.tryParse(tsRaw) ?? DateTime.now())
              : DateTime.now();
          _translationHistory.insert(
            0,
            TranslationHistoryItem(
              sourceText: source,
              translatedText: target,
              direction: direction,
              timestamp: ts,
            ),
          );
          restoredHistoryCount++;
          unawaited(
            FirebaseService.saveTranslationHistory(
              sourceText: source,
              translatedText: target,
              direction: direction,
            ).catchError((Object _) => null),
          );
        }
      }
      if (_translationHistory.length > 50) {
        _translationHistory.removeRange(50, _translationHistory.length);
      }
      showToast(
        'Restored $restoredSavedCount saved words and $restoredHistoryCount history items.',
      );
      notifyListeners();
      return true;
    } catch (error) {
      showToast(
        SecurityUtils.safeErrorMessage(
          error,
          fallback: 'Invalid backup JSON.',
        ),
      );
      return false;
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

  void setSelectedSubanenVariety(String variety) {
    if (!SubanenVariety.options.contains(variety)) {
      throw ArgumentError.value(variety, 'variety', 'Unknown Subanen variety');
    }
    if (_selectedSubanenVariety == variety) return;
    _selectedSubanenVariety = variety;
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
      if (item.matchesExactGloss(clean)) {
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
    if (clean.contains(RegExp(r'\s'))) return null;
    return prefixMatch ?? containsMatch;
  }

  List<LexiconEntry> _buildAiGroundingContext(String clean) {
    const englishStopWords = {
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
    };
    const tagalogStopWords = {'ng', 'na', 'sa', 'ang', 'mga', 'si', 'ni'};
    final sourceIsSubanen = _searchDirection.startsWith('Subanen');
    final sourceIsTagalog =
        _searchDirection.startsWith('Tagalog') ||
        _searchDirection.startsWith('Filipino');
    final stopWords = sourceIsSubanen
        ? const <String>{}
        : sourceIsTagalog
        ? tagalogStopWords
        : englishStopWords;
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

    final tokens = clean
        .toLowerCase()
        .split(RegExp(r'[^a-zA-Z0-9\u00C0-\u024F\-]+'))
        .where(
          (token) =>
              token.isNotEmpty &&
              (sourceIsSubanen || token.length >= 2) &&
              !stopWords.contains(token),
        )
        .toList();
    final maxContextEntries = (8 + tokens.length * 4).clamp(32, 96).toInt();
    final contextMap = <String, LexiconEntry>{};
    void addMatches(String term, int limit) {
      for (final entry in searchMatches(term, dialect: 'All', limit: limit)) {
        contextMap[entry.id] = entry;
        if (contextMap.length >= maxContextEntries) break;
      }
    }

    addMatches(clean, 8);
    for (final token in tokens) {
      if (contextMap.length >= maxContextEntries) break;
      addMatches(token, 4);

      // Expand Tagalog words to English glosses for SIL lookup.
      if (sourceIsTagalog) {
        for (final gloss in TagalogBridge.expandToEnglish(token)) {
          if (contextMap.length >= maxContextEntries) break;
          addMatches(gloss, 3);
        }
      }

      // Match possible Central Subanen roots while preserving the original input.
      for (final prefix in subanenPrefixes) {
        if (token.length > prefix.length + 2 && token.startsWith(prefix)) {
          addMatches(token.substring(prefix.length), 3);
        }
      }
    }
    return contextMap.values.toList();
  }

  Future<LexiconEntry?> searchWithAi(
    String query, {
    String? subanenVariety,
  }) async {
    final clean = query.trim();
    if (clean.isEmpty) return null;
    final targetVariety = subanenVariety ?? _selectedSubanenVariety;

    // Prefer exact verified dictionary matches over generated suggestions.
    if (targetVariety == SubanenVariety.central) {
      final lower = clean.toLowerCase();
      for (final item in _searchIndex) {
        if (item.matchesExactGloss(lower)) {
          return item.entry;
        }
      }
    }

    if (!hasAiApiKey) {
      showToast('Add your Gemini API key in Settings to use Ask AI.');
      return null;
    }

    final dictionaryContext = targetVariety == SubanenVariety.central
        ? _buildAiGroundingContext(clean)
        : const <LexiconEntry>[];

    try {
      return await AiTranslationService.translate(
        query: clean,
        direction: _searchDirection,
        dialect: targetVariety,
        apiKey: aiApiKey,
        dictionaryContext: dictionaryContext,
        submittedBy: _currentUser.name,
      );
    } on AiServiceException catch (e) {
      showToast(e.message);
      return null;
    } catch (e) {
      debugPrint('AI lookup failed: $e');
      showToast('AI lookup failed. Please try again.');
      return null;
    }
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
            : (_currentUser.savedCount > 0 ? _currentUser.savedCount - 1 : 0),
      );
      unawaited(
        FirebaseService.saveBookmark(
          entry: updated,
          isSaved: newSaved,
        ).catchError((Object error) {
          showToast(
            SecurityUtils.safeErrorMessage(
              error,
              fallback: 'Could not sync bookmark.',
            ),
          );
        }),
      );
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

  bool hasDuplicateEntry({
    required String subanen,
    required String filipino,
    required String english,
    String? excludeId,
  }) {
    final normSub = SecurityUtils.normalizeLexiconKey(subanen);
    final normFil = SecurityUtils.normalizeLexiconKey(filipino);
    final normEng = SecurityUtils.normalizeLexiconKey(english);
    if (normSub.isEmpty) return false;
    final allEntries = [..._lexicon, ..._pendingReviewQueue];
    return allEntries.any((entry) {
      if (excludeId != null && entry.id == excludeId) return false;
      if (SecurityUtils.normalizeLexiconKey(entry.subanen) != normSub) {
        return false;
      }
      final sameFil =
          normFil.isNotEmpty &&
          SecurityUtils.normalizeLexiconKey(entry.filipino) == normFil;
      final sameEng =
          normEng.isNotEmpty &&
          SecurityUtils.normalizeLexiconKey(entry.english) == normEng;
      return sameFil || sameEng;
    });
  }

  Future<bool> submitContribution({
    required String subanen,
    required String filipino,
    required String english,
    required bool consentGiven,
    String? example,
    Uint8List? audioBytes,
    int audioDurationSeconds = 0,
  }) async {
    if (!consentGiven) {
      showToast('Consent is required before submitting a community entry.');
      return false;
    }
    final cleanSub = SecurityUtils.sanitizeInput(
      subanen,
      maxLength: SecurityUtils.maxWordLength,
    );
    final cleanFil = SecurityUtils.sanitizeInput(
      filipino,
      maxLength: SecurityUtils.maxTranslationLength,
    );
    final cleanEng = SecurityUtils.sanitizeInput(
      english,
      maxLength: SecurityUtils.maxTranslationLength,
    );
    final cleanExample = SecurityUtils.sanitizeInput(
      example ?? '',
      maxLength: SecurityUtils.maxTranslationLength,
    );
    if (cleanSub.isEmpty || cleanFil.isEmpty || cleanEng.isEmpty) {
      showToast('Subanen, Filipino, and English fields are required.');
      return false;
    }
    if (hasDuplicateEntry(
      subanen: cleanSub,
      filipino: cleanFil,
      english: cleanEng,
    )) {
      showToast('A matching entry for "$cleanSub" already exists.');
      return false;
    }

    final id = 'contrib-${DateTime.now().microsecondsSinceEpoch}';
    final submittedAt = DateTime.now();
    final newEntry = LexiconEntry(
      id: id,
      subanen: cleanSub,
      phonetic: '/${cleanSub.toLowerCase()}/',
      filipino: cleanFil,
      english: cleanEng,
      partOfSpeech: cleanSub.contains(' ') ? 'Phrase' : 'Word',
      meaning:
          'Contributed by ${_currentUser.name} awaiting community speaker verification.',
      exampleSubanen: cleanExample,
      exampleFilipino: '',
      exampleEnglish: '',
      culturalNote: 'Submitted with informed speaker consent to safeguard Subanen heritage.',
      isVerified: false,
      isAiSuggestion: false,
      hasAudio: audioBytes != null,
      consentGiven: true,
      consentRecordedAt: submittedAt,
      audioDurationSeconds: audioBytes == null
          ? 0
          : audioDurationSeconds.clamp(1, 5),
      audioId: audioBytes == null ? null : id,
      ownerUid: FirebaseService.currentUserUid,
      category: 'General',
      submittedBy: _currentUser.name,
      submittedAt: submittedAt,
      status: EntryStatus.pending,
    );

    if (!await _saveCommunityEntry(newEntry, audioBytes: audioBytes)) {
      return false;
    }

    _pendingReviewQueue.insert(0, newEntry);
    _currentUser = _currentUser.copyWith(
      entriesCount: _currentUser.entriesCount + 1,
    );
    unawaited(
      FirebaseService.updateUserPreferences(
        entriesCount: _currentUser.entriesCount,
      ).catchError((Object _) {}),
    );
    addNotification(
      title: 'Word Submitted for Review',
      body: '"${newEntry.subanen}" is awaiting admin verification.',
      type: 'community',
    );
    showToast('Submitted for review. Thank you for contributing!');
    notifyListeners();
    return true;
  }

  Future<bool> updateOwnContribution({
    required String entryId,
    required String subanen,
    required String filipino,
    required String english,
    String? example,
  }) async {
    final cleanSub = SecurityUtils.sanitizeInput(
      subanen,
      maxLength: SecurityUtils.maxWordLength,
    );
    final cleanFil = SecurityUtils.sanitizeInput(
      filipino,
      maxLength: SecurityUtils.maxTranslationLength,
    );
    final cleanEng = SecurityUtils.sanitizeInput(
      english,
      maxLength: SecurityUtils.maxTranslationLength,
    );
    final cleanExample = SecurityUtils.sanitizeInput(
      example ?? '',
      maxLength: SecurityUtils.maxTranslationLength,
    );
    if (cleanSub.isEmpty || cleanFil.isEmpty || cleanEng.isEmpty) {
      showToast('Subanen, Filipino, and English fields are required.');
      return false;
    }
    if (hasDuplicateEntry(
      subanen: cleanSub,
      filipino: cleanFil,
      english: cleanEng,
      excludeId: entryId,
    )) {
      showToast('A matching entry for "$cleanSub" already exists.');
      return false;
    }

    final pendingIdx = _pendingReviewQueue.indexWhere((e) => e.id == entryId);
    final rejectedIdx = _rejectedEntries.indexWhere((e) => e.id == entryId);
    final existing = pendingIdx != -1
        ? _pendingReviewQueue[pendingIdx]
        : (rejectedIdx != -1 ? _rejectedEntries[rejectedIdx] : null);
    if (existing == null) return false;
    if (existing.ownerUid != null &&
        FirebaseService.currentUserUid != null &&
        existing.ownerUid != FirebaseService.currentUserUid) {
      showToast('You can modify only your own submissions.');
      return false;
    }

    final updated = existing.copyWith(
      subanen: cleanSub,
      phonetic: '/${cleanSub.toLowerCase()}/',
      filipino: cleanFil,
      english: cleanEng,
      partOfSpeech: cleanSub.contains(' ') ? 'Phrase' : 'Word',
      exampleSubanen: cleanExample,
      status: EntryStatus.pending,
      isVerified: false,
      reviewerNotes: '',
    );
    if (!await _saveCommunityEntry(updated)) return false;

    if (pendingIdx != -1) {
      _pendingReviewQueue[pendingIdx] = updated;
    } else if (rejectedIdx != -1) {
      _rejectedEntries.removeAt(rejectedIdx);
      _pendingReviewQueue.insert(0, updated);
    }
    showToast('Submission updated and returned to review queue.');
    notifyListeners();
    return true;
  }

  Future<bool> deleteOwnContribution(String entryId) async {
    final pendingIdx = _pendingReviewQueue.indexWhere((e) => e.id == entryId);
    final rejectedIdx = _rejectedEntries.indexWhere((e) => e.id == entryId);
    final existing = pendingIdx != -1
        ? _pendingReviewQueue[pendingIdx]
        : (rejectedIdx != -1 ? _rejectedEntries[rejectedIdx] : null);
    if (existing == null) return false;
    if (existing.ownerUid != null &&
        FirebaseService.currentUserUid != null &&
        existing.ownerUid != FirebaseService.currentUserUid) {
      showToast('You can delete only your own submissions.');
      return false;
    }

    if (FirebaseService.hasSignedInUser && !existing.isAiSuggestion) {
      try {
        await FirebaseService.deleteCommunityEntryByOwner(
          entryId,
          audioId: existing.audioId,
        );
      } catch (error) {
        showToast(
          SecurityUtils.safeErrorMessage(
            error,
            fallback: 'Could not delete your submission.',
          ),
        );
        return false;
      }
    }

    _pendingReviewQueue.removeWhere((e) => e.id == entryId);
    _rejectedEntries.removeWhere((e) => e.id == entryId);
    showToast('Submission deleted.');
    notifyListeners();
    return true;
  }

  Future<bool> suggestTranslationCorrection({
    required LexiconEntry entry,
    required String filipino,
    required String english,
    String notes = '',
  }) async {
    try {
      await _translationCorrectionSaver(
        entry: entry,
        proposedFilipino: filipino,
        proposedEnglish: english,
        submittedBy: _currentUser.name,
        notes: notes,
      );
    } on FirebaseException catch (error) {
      showToast('Could not submit correction: ${error.message ?? error.code}');
      return false;
    } on ArgumentError catch (error) {
      showToast('Could not submit correction: ${error.message}');
      return false;
    }
    showToast('Correction sent to the admin for review.');
    return true;
  }

  Future<bool> updateApprovedEntry(LexiconEntry updatedEntry) async {
    if (_currentUser.role != UserRole.admin) {
      showToast('Only admins can edit approved words.');
      return false;
    }
    final isCommunityEntry =
        updatedEntry.sourceCollection == 'community_entries' ||
        updatedEntry.ownerUid != null;
    if (!isCommunityEntry) {
      try {
        await FirebaseService.updateApprovedDictionaryEntry(updatedEntry);
      } on FirebaseException catch (error) {
        showToast(
          'Could not update dictionary word: ${error.message ?? error.code}',
        );
        return false;
      }
    } else if (!await _saveCommunityEntry(updatedEntry)) {
      return false;
    }
    final index = _lexicon.indexWhere((entry) => entry.id == updatedEntry.id);
    if (index >= 0) _lexicon[index] = updatedEntry;
    final approvedIndex = _approvedEntries.indexWhere(
      (entry) => entry.id == updatedEntry.id,
    );
    if (approvedIndex >= 0) _approvedEntries[approvedIndex] = updatedEntry;
    _rebuildSearchIndex();
    showToast('Approved word updated.');
    notifyListeners();
    return true;
  }

  Future<bool> deleteApprovedEntry(String entryId) async {
    if (_currentUser.role != UserRole.admin) {
      showToast('Only admins can delete approved words.');
      return false;
    }
    final index = _lexicon.indexWhere((entry) => entry.id == entryId);
    if (index == -1) return false;
    final entry = _lexicon[index];
    if (entry.sourceCollection == 'community_entries' ||
        entry.ownerUid != null) {
      return deleteCommunityPost(entryId);
    }
    try {
      await FirebaseService.deleteApprovedDictionaryEntry(
        entryId: entryId,
        itemLabel: entry.subanen,
      );
    } on FirebaseException catch (error) {
      showToast(
        'Could not delete dictionary word: ${error.message ?? error.code}',
      );
      return false;
    }
    _lexicon.removeAt(index);
    _approvedEntries.removeWhere((approved) => approved.id == entryId);
    _rebuildSearchIndex();
    showToast('Approved word deleted.');
    notifyListeners();
    return true;
  }

  Future<bool> adminAddVerifiedWord({
    required String subanen,
    required String english,
    required String filipino,
    String phonetic = '',
    String partOfSpeech = 'Word',
    String exampleSubanen = '',
    String culturalNote = '',
  }) async {
    if (_currentUser.role != UserRole.admin) {
      showToast('Only admins can publish verified words.');
      return false;
    }
    final cleanSub = SecurityUtils.sanitizeInput(
      subanen,
      maxLength: SecurityUtils.maxWordLength,
    );
    final cleanEng = SecurityUtils.sanitizeInput(
      english,
      maxLength: SecurityUtils.maxTranslationLength,
    );
    final cleanFil = SecurityUtils.sanitizeInput(
      filipino,
      maxLength: SecurityUtils.maxTranslationLength,
    );
    if (cleanSub.isEmpty || cleanEng.isEmpty || cleanFil.isEmpty) {
      showToast('Subanen, Filipino, and English fields are required.');
      return false;
    }
    if (hasDuplicateEntry(
      subanen: cleanSub,
      filipino: cleanFil,
      english: cleanEng,
    )) {
      showToast('A matching entry for "$cleanSub" already exists.');
      return false;
    }
    final entry = LexiconEntry(
      id: 'admin-${DateTime.now().millisecondsSinceEpoch}',
      subanen: cleanSub,
      dialect: 'Central Subanen (Admin Verified)',
      phonetic: phonetic.trim().isNotEmpty
          ? SecurityUtils.sanitizeInput(phonetic, maxLength: 160)
          : '/${cleanSub.toLowerCase()}/',
      filipino: cleanFil,
      english: cleanEng,
      partOfSpeech: partOfSpeech,
      meaning: cleanEng,
      exampleSubanen: SecurityUtils.sanitizeInput(
        exampleSubanen,
        maxLength: SecurityUtils.maxTranslationLength,
      ),
      culturalNote: SecurityUtils.sanitizeInput(
        culturalNote,
        maxLength: SecurityUtils.maxNotesLength,
      ),
      isVerified: true,
      isAiSuggestion: false,
      submittedBy: _currentUser.name,
      ownerUid: FirebaseService.currentUserUid,
      status: EntryStatus.verified,
    );
    if (!await _saveCommunityEntry(entry)) return false;
    _approvedEntries.insert(0, entry);
    _lexicon.insert(0, entry);
    _rebuildSearchIndex();
    addNotification(
      title: 'New Verified Word Published',
      body: '"$cleanSub" was published to the dictionary by Admin.',
      type: 'community',
    );
    showToast('Published "$cleanSub" to Firebase & Community Hub.');
    notifyListeners();
    return true;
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

  Future<bool> approveEntry(
    String id, {
    String? filipino,
    String? english,
    String? notes,
  }) async {
    if (_currentUser.role != UserRole.admin) {
      showToast('Only admins can approve community posts.');
      return false;
    }

    final idx = _pendingReviewQueue.indexWhere((e) => e.id == id);
    if (idx == -1) return false;
    final entry = _pendingReviewQueue[idx];
    if (entry.isCorrectionSuggestion) {
      if (entry.correctionTargetId?.isNotEmpty != true) {
        showToast('This correction is missing its original entry reference.');
        return false;
      }
      try {
        await FirebaseService.approveTranslationCorrection(
          suggestionId: entry.id,
          filipino: filipino ?? entry.filipino,
          english: english ?? entry.english,
          notes: notes ?? '',
        );
      } on FirebaseException catch (error) {
        showToast(
          'Could not apply translation correction: '
          '${error.message ?? error.code}',
        );
        return false;
      } on ArgumentError catch (error) {
        showToast('Could not apply translation correction: ${error.message}');
        return false;
      }

      final targetId = entry.correctionTargetId;
      if (targetId != null) {
        for (var index = 0; index < _lexicon.length; index++) {
          if (_lexicon[index].id == targetId) {
            _lexicon[index] = _lexicon[index].copyWith(
              filipino: filipino ?? entry.filipino,
              english: english ?? entry.english,
            );
          }
        }
        for (var index = 0; index < _approvedEntries.length; index++) {
          if (_approvedEntries[index].id == targetId) {
            _approvedEntries[index] = _approvedEntries[index].copyWith(
              filipino: filipino ?? entry.filipino,
              english: english ?? entry.english,
            );
          }
        }
      }
      _pendingReviewQueue.removeWhere((pending) => pending.id == id);
      _rebuildSearchIndex();
      addNotification(
        title: 'Translation correction approved',
        body:
            '"${entry.subanen}" was updated in its existing dictionary entry.',
        type: 'community',
      );
      showToast('Correction applied to the existing translation.');
      notifyListeners();
      return true;
    }

    final approved = entry.copyWith(
      filipino: filipino ?? entry.filipino,
      english: english ?? entry.english,
      reviewerNotes: notes,
      isVerified: true,
      status: EntryStatus.verified,
    );
    if (!await _saveCommunityEntry(approved)) return false;
    final currentIdx = _pendingReviewQueue.indexWhere((e) => e.id == id);
    if (currentIdx == -1) return false;
    _pendingReviewQueue.removeAt(currentIdx);
    _approvedEntries.insert(0, approved);
    _lexicon.insert(0, approved);
    _rebuildSearchIndex();
    addNotification(
      title: 'Community Word Approved',
      body: '"${approved.subanen}" is now live in the Community Hub.',
      type: 'community',
    );
    if (approved.ownerUid != null &&
        approved.ownerUid != FirebaseService.currentUserUid) {
      unawaited(
        FirebaseService.createUserNotification(
          targetUid: approved.ownerUid,
          title: 'Contribution Verified',
          body: 'Your word "${approved.subanen}" is now verified and live.',
          type: 'community',
        ).catchError((Object _) => null),
      );
    }
    showToast('Entry approved and marked "Verified".');
    notifyListeners();
    return true;
  }

  Future<bool> rejectEntry(String id, String reason) async {
    if (_currentUser.role != UserRole.admin) {
      showToast('Only admins can reject community posts.');
      return false;
    }

    final idx = _pendingReviewQueue.indexWhere((e) => e.id == id);
    if (idx == -1) return false;
    final entry = _pendingReviewQueue[idx];
    if (entry.isCorrectionSuggestion) {
      final targetId = entry.correctionTargetId;
      if (targetId == null || targetId.isEmpty) {
        showToast('This correction is missing its original entry reference.');
        return false;
      }
      try {
        await FirebaseService.rejectTranslationCorrection(
          suggestionId: entry.id,
          targetId: targetId,
          itemLabel: entry.subanen,
          reason: reason,
        );
      } on FirebaseException catch (error) {
        showToast(
          'Could not reject translation correction: '
          '${error.message ?? error.code}',
        );
        return false;
      }
      _pendingReviewQueue.removeWhere((pending) => pending.id == id);
      _rejectedEntries.insert(
        0,
        entry.copyWith(reviewerNotes: reason, status: EntryStatus.rejected),
      );
      showToast('Correction suggestion rejected with notes.');
      notifyListeners();
      return true;
    }

    final rejected = entry.copyWith(
      reviewerNotes: reason,
      status: EntryStatus.rejected,
    );
    if (!await _saveCommunityEntry(rejected)) return false;
    final currentIdx = _pendingReviewQueue.indexWhere((e) => e.id == id);
    if (currentIdx == -1) return false;
    _pendingReviewQueue.removeAt(currentIdx);
    _rejectedEntries.insert(0, rejected);
    if (rejected.ownerUid != null &&
        rejected.ownerUid != FirebaseService.currentUserUid) {
      unawaited(
        FirebaseService.createUserNotification(
          targetUid: rejected.ownerUid,
          title: 'Contribution Needs Revision',
          body: '"${rejected.subanen}" was returned: $reason',
          type: 'community',
        ).catchError((Object _) => null),
      );
    }
    showToast('Entry returned or rejected with notes.');
    notifyListeners();
    return true;
  }

  Future<bool> returnToQueue(String id) async {
    final idx = _approvedEntries.indexWhere((e) => e.id == id);
    if (idx == -1) return false;
    final pending = _approvedEntries[idx].copyWith(
      status: EntryStatus.pending,
      isVerified: false,
    );
    if (!await _saveCommunityEntry(pending)) return false;
    final currentIdx = _approvedEntries.indexWhere((e) => e.id == id);
    if (currentIdx == -1) return false;
    _approvedEntries.removeAt(currentIdx);
    _lexicon.removeWhere((e) => e.id == id);
    _rebuildSearchIndex();
    _pendingReviewQueue.insert(0, pending);
    showToast('Entry moved back to pending review queue.');
    notifyListeners();
    return true;
  }

  Future<bool> _saveCommunityEntry(
    LexiconEntry entry, {
    Uint8List? audioBytes,
  }) async {
    try {
      await _communityEntrySaver(entry, audioBytes: audioBytes);
      return true;
    } on FirebaseException catch (error) {
      showToast(
        'Could not save community data to Firebase: '
        '${error.message ?? error.code}',
      );
      return false;
    } on ArgumentError catch (error) {
      showToast('Could not save community audio: ${error.message}');
      return false;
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

  bool matchesExactGloss(String query) =>
      _matchesExactAlternative(subanenLower, query) ||
      _matchesExactAlternative(filipinoLower, query) ||
      _matchesExactAlternative(englishLower, query);

  bool _matchesExactAlternative(String field, String query) =>
      field == query ||
      field.split('/').any((alternative) => alternative.trim() == query);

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
