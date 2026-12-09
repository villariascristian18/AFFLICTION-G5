import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../firebase_options.dart';
import '../models/admin_audit_record.dart';
import '../models/backup_snapshot.dart';
import '../models/lexicon_entry.dart';
import '../models/managed_user_account.dart';
import '../models/security_report.dart';
import '../models/user_profile.dart';
import 'security_utils.dart';

class FirebaseAuthResult {
  final String uid;
  final String name;
  final String email;
  final UserRole role;
  final bool reviewNotifications;
  final bool autoplayPronunciation;
  final bool isDarkMode;
  final bool requestedReviewer;
  final int studyStreak;
  final int wordsLearnedToday;

  const FirebaseAuthResult({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
    this.reviewNotifications = true,
    this.autoplayPronunciation = false,
    this.isDarkMode = false,
    this.requestedReviewer = false,
    this.studyStreak = 0,
    this.wordsLearnedToday = 0,
  });
}

/// Manages Firebase initialization, Authentication (Email & Google), and Firestore sync.
class FirebaseService {
  static const String adminEmail = 'admin@subanen.app';

  static bool _initialized = false;
  static bool get isAvailable => _initialized && Firebase.apps.isNotEmpty;
  static bool get hasSignedInUser => isAvailable && _auth.currentUser != null;
  static String? get currentUserUid =>
      isAvailable ? _auth.currentUser?.uid : null;
  static bool get canChangePassword =>
      hasSignedInUser &&
      (_auth.currentUser?.providerData.any(
            (provider) => provider.providerId == 'password',
          ) ??
          false);

  static DocumentReference<Map<String, dynamic>> _geminiApiKeyDocument(
    String email,
  ) {
    if (!isAvailable) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'Sign in with Firebase before saving a Gemini API key.',
      );
    }
    final user = _auth.currentUser;
    if (user == null) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'Sign in with Firebase before saving a Gemini API key.',
      );
    }
    if ((user.email ?? '').trim().toLowerCase() != email.trim().toLowerCase()) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'The signed-in account does not match the key owner.',
      );
    }
    return _db
        .collection('users')
        .doc(user.uid)
        .collection('private_settings')
        .doc('gemini_api_key');
  }

  static Future<String?> readGeminiApiKey(String email) async {
    final snapshot = await _geminiApiKeyDocument(email).get();
    final value = snapshot.data()?['apiKey'];
    if (value == null) return null;
    if (value is String) return value;
    throw FirebaseException(
      plugin: 'cloud_firestore',
      message: 'The saved Gemini API key has an invalid format.',
    );
  }

  static Future<void> writeGeminiApiKey(String email, String value) async {
    await _geminiApiKeyDocument(email)
        .set({'apiKey': value, 'updatedAt': FieldValue.serverTimestamp()});
  }

  static Future<void> deleteGeminiApiKey(String email) async {
    await _geminiApiKeyDocument(email).delete();
  }

  static Future<void> sendPasswordResetEmail(String email) async {
    if (!isAvailable) {
      throw FirebaseException(
        plugin: 'firebase_auth',
        message: 'Firebase Authentication is not available.',
      );
    }
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  static Future<FirebaseAuthResult?> restoreCurrentSession() async {
    if (!isAvailable) return null;
    final user = _auth.currentUser;
    if (user == null) return null;
    final email = user.email ?? '';
    UserRole role = parseRole(null, email);
    String name = user.displayName?.trim().isNotEmpty == true
        ? user.displayName!.trim()
        : (role == UserRole.admin
              ? 'Subanen Admin'
              : (email.contains('@')
                    ? email.split('@').first
                    : 'Subanen Learner'));
    final snapshot = await _db.collection('users').doc(user.uid).get();
    final data = snapshot.data();
    if (isDeletedAccount(data)) {
      await _auth.signOut();
      throw const DeletedAccountException();
    }
    final restriction = accountRestrictionFrom(data);
    if (restriction != null) {
      await _auth.signOut();
      throw restriction;
    }
    if (data != null) {
      role = parseRole(data['role'] as String?, email);
      final dbName = (data['name'] as String?)?.trim();
      if (dbName != null && dbName.isNotEmpty) {
        name = dbName;
      }
    }
    return FirebaseAuthResult(
      uid: user.uid,
      name: name,
      email: email,
      role: role,
      reviewNotifications: (data?['reviewNotifications'] as bool?) ?? true,
      autoplayPronunciation:
          (data?['autoplayPronunciation'] as bool?) ?? false,
      isDarkMode: (data?['isDarkMode'] as bool?) ?? false,
      requestedReviewer: (data?['requestedReviewer'] as bool?) ?? false,
      studyStreak: (data?['studyStreak'] as num?)?.toInt() ?? 0,
      wordsLearnedToday: (data?['wordsLearnedToday'] as num?)?.toInt() ?? 0,
    );
  }

  static Future<void> _recreateDeletedAccountProfile({
    required User user,
    required String name,
    required String email,
    required String provider,
    String photoUrl = '',
  }) async {
    final userDocument = _db.collection('users').doc(user.uid);
    await userDocument
        .collection('private_settings')
        .doc('gemini_api_key')
        .delete();
    await _deleteSubcollection(userDocument.collection('history'));
    await _deleteSubcollection(userDocument.collection('saved_words'));
    await _deleteSubcollection(userDocument.collection('notifications'));
    await user.updateDisplayName(name);
    await userDocument.set({
      'uid': user.uid,
      'name': name,
      'email': email,
      'role': UserRole.learner.name,
      'accountStatus': ManagedAccountStatus.active.name,
      'provider': provider,
      'photoUrl': photoUrl,
      'savedCount': 0,
      'entriesCount': 0,
      'verifiedCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
      'lastLoginAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<void> _createEmailAccountProfile({
    required User user,
    required String name,
    required String email,
    required UserRole role,
  }) async {
    await user.updateDisplayName(name);
    await _db.collection('users').doc(user.uid).set({
      'uid': user.uid,
      'name': name,
      'email': email,
      'role': role.name,
      'accountStatus': 'active',
      'provider': 'email',
      'savedCount': 0,
      'entriesCount': 0,
      'verifiedCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
      'lastLoginAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<void> _deleteSubcollection(
    CollectionReference<Map<String, dynamic>> collection,
  ) async {
    final snapshot = await collection.get();
    for (var start = 0; start < snapshot.docs.length; start += 400) {
      final batch = _db.batch();
      for (final document in snapshot.docs.skip(start).take(400)) {
        batch.delete(document.reference);
      }
      await batch.commit();
    }
  }

  static Future<void> initialize() async {
    if (_initialized) return;
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      _initialized = true;
    } catch (e) {
      debugPrint('Firebase initialization skipped or failed: $e');
      _initialized = false;
    }
  }

  static FirebaseAuth get _auth => FirebaseAuth.instance;
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static UserRole parseRole(String? raw, String email) {
    if (email.trim().toLowerCase() == adminEmail) {
      return UserRole.admin;
    }
    switch (raw?.toLowerCase()) {
      case 'admin':
        return UserRole.admin;
      case 'reviewer':
        return UserRole.reviewer;
      case 'contributor':
        return UserRole.contributor;
      default:
        return UserRole.learner;
    }
  }

  static AccountRestrictionException? accountRestrictionFrom(
    Map<String, dynamic>? data,
  ) {
    final rawStatus = data?['accountStatus'];
    final status = ManagedAccountStatus.values.firstWhere(
      (value) => value.name == rawStatus,
      orElse: () => ManagedAccountStatus.active,
    );
    if (status == ManagedAccountStatus.deleted || !status.blocksAccess) {
      return null;
    }
    final rawReason = data?['accountStatusReason'];
    return AccountRestrictionException(
      status: status,
      reason: rawReason is String ? rawReason : '',
    );
  }

  static bool isDeletedAccount(Map<String, dynamic>? data) =>
      data?['accountStatus'] == ManagedAccountStatus.deleted.name;

  static void _requireAdmin() {
    if (!hasSignedInUser ||
        (_auth.currentUser?.email ?? '').trim().toLowerCase() != adminEmail) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'Only the Firebase admin account can perform this action.',
      );
    }
  }

  static void _addAdminAuditRecord(
    WriteBatch batch, {
    required String action,
    required String item,
    required String targetId,
  }) {
    _requireAdmin();
    final admin = _auth.currentUser!;
    batch.set(_db.collection('admin_audit_log').doc(), {
      'action': action,
      'item': item,
      'targetId': targetId,
      'adminUid': admin.uid,
      'adminEmail': admin.email ?? '',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<List<AdminAuditRecord>> fetchAdminAuditLog({
    int limit = 100,
  }) async {
    _requireAdmin();
    final snapshot = await _db
        .collection('admin_audit_log')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .get();
    return snapshot.docs.map(AdminAuditRecord.fromDocument).toList();
  }

  static Stream<DocumentSnapshot<Map<String, dynamic>>> watchUserAccount(
    String uid,
  ) {
    if (!hasSignedInUser || currentUserUid != uid) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'Sign in to monitor this account.',
      );
    }
    return _db.collection('users').doc(uid).snapshots();
  }

  static Future<List<ManagedUserAccount>> fetchManagedUsers() async {
    _requireAdmin();
    final snapshot = await _db.collection('users').limit(500).get();
    return snapshot.docs
        .map((doc) => ManagedUserAccount.fromMap(doc.id, doc.data()))
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  static Future<void> setManagedUserStatus({
    required String uid,
    required ManagedAccountStatus status,
    required String reason,
  }) async {
    _requireAdmin();
    if (uid == currentUserUid) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'You cannot restrict your own admin account.',
      );
    }
    final cleanReason = reason.trim();
    if (status.requiresReason && cleanReason.isEmpty) {
      throw ArgumentError.value(
        reason,
        'reason',
        'A reason is required for account restrictions.',
      );
    }
    final userDocument = _db.collection('users').doc(uid);
    final target = await userDocument.get();
    if (!target.exists) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'That Firebase account no longer exists.',
      );
    }
    if ((target.data()?['email'] as String?)?.trim().toLowerCase() ==
        adminEmail) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'The primary admin account cannot be restricted.',
      );
    }
    final batch = _db.batch();
    batch.set(userDocument, {
      'accountStatus': status.name,
      'accountStatusReason': status.requiresReason ? cleanReason : '',
      'accountStatusUpdatedAt': FieldValue.serverTimestamp(),
      'accountStatusUpdatedBy': currentUserUid,
    }, SetOptions(merge: true));
    _addAdminAuditRecord(
      batch,
      action: 'Changed account status to ${status.label}',
      item: (target.data()?['name'] as String?) ?? target.id,
      targetId: uid,
    );
    await batch.commit();
  }

  static Future<FirebaseAuthResult?> signInWithEmail({
    required String email,
    required String password,
  }) async {
    if (!isAvailable) return null;
    final cleanEmail = email.trim();
    final cred = await _auth.signInWithEmailAndPassword(
      email: cleanEmail,
      password: password,
    );

    final user = cred.user;
    if (user == null) return null;

    final docRef = _db.collection('users').doc(user.uid);
    final snap = await docRef.get();
    final data = snap.data();
    if (isDeletedAccount(data)) {
      await _auth.signOut();
      throw const DeletedAccountException();
    }
    final restriction = accountRestrictionFrom(data);
    if (restriction != null) {
      await _auth.signOut();
      throw restriction;
    }
    final role = parseRole(data?['role'] as String?, cleanEmail);
    final name = (data?['name'] as String?)?.trim().isNotEmpty == true
        ? data!['name'] as String
        : (user.displayName ??
              (role == UserRole.admin
                  ? 'Subanen Admin'
                  : cleanEmail.split('@').first));

    await docRef.set({
      'uid': user.uid,
      'name': name,
      'email': cleanEmail,
      'role': role.name,
      'accountStatus': 'active',
      'lastLoginAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await recordSecurityActivity(
      action: 'User signed in',
      details: 'Email authentication succeeded.',
    );

    return FirebaseAuthResult(
      uid: user.uid,
      name: name,
      email: cleanEmail,
      role: role,
      reviewNotifications: (data?['reviewNotifications'] as bool?) ?? true,
      autoplayPronunciation:
          (data?['autoplayPronunciation'] as bool?) ?? false,
      isDarkMode: (data?['isDarkMode'] as bool?) ?? false,
      requestedReviewer: (data?['requestedReviewer'] as bool?) ?? false,
      studyStreak: (data?['studyStreak'] as num?)?.toInt() ?? 0,
      wordsLearnedToday: (data?['wordsLearnedToday'] as num?)?.toInt() ?? 0,
    );
  }

  static Future<FirebaseAuthResult?> registerWithEmail({
    required String name,
    required String email,
    required String password,
  }) async {
    if (!isAvailable) return null;
    final cleanEmail = email.trim();
    final cleanName = name.trim();
    UserCredential cred;
    try {
      cred = await _auth.createUserWithEmailAndPassword(
        email: cleanEmail,
        password: password,
      );
    } on FirebaseAuthException catch (error) {
      if (error.code != 'email-already-in-use') rethrow;
      try {
        cred = await _auth.signInWithEmailAndPassword(
          email: cleanEmail,
          password: password,
        );
      } on FirebaseAuthException {
        throw FirebaseAuthException(
          code: 'deleted-account-recreation-needs-password',
          message: 'This email already has an account. If it was deleted, use its existing password or reset it first.',
        );
      }
      final existingUser = cred.user;
      if (existingUser == null) {
        await _auth.signOut();
        rethrow;
      }

      final docRef = _db.collection('users').doc(existingUser.uid);
      DocumentSnapshot<Map<String, dynamic>> snapshot;
      try {
        snapshot = await docRef.get();
      } on FirebaseException {
        await _auth.signOut();
        rethrow;
      }
      if (!isDeletedAccount(snapshot.data())) {
        if (!snapshot.exists) {
          final role = parseRole(null, cleanEmail);
          await _createEmailAccountProfile(
            user: existingUser,
            name: cleanName,
            email: existingUser.email ?? cleanEmail,
            role: role,
          );
          return FirebaseAuthResult(
            uid: existingUser.uid,
            name: cleanName,
            email: existingUser.email ?? cleanEmail,
            role: role,
          );
        }
        await _auth.signOut();
        rethrow;
      }

      try {
        await _recreateDeletedAccountProfile(
          user: existingUser,
          name: cleanName,
          email: existingUser.email ?? cleanEmail,
          provider: 'email',
        );
      } on FirebaseException {
        await _auth.signOut();
        rethrow;
      }
      await recordSecurityActivity(
        action: 'Account recreated',
        details: 'Profile recreated with verified email credential.',
      );
      return FirebaseAuthResult(
        uid: existingUser.uid,
        name: cleanName,
        email: existingUser.email ?? cleanEmail,
        role: UserRole.learner,
      );
    }

    final user = cred.user;
    if (user == null) return null;
    final role = parseRole(null, cleanEmail);
    await _createEmailAccountProfile(
      user: user,
      name: cleanName,
      email: cleanEmail,
      role: role,
    );
    await recordSecurityActivity(
      action: 'Account registered',
      details: 'New email account created.',
    );

    return FirebaseAuthResult(
      uid: user.uid,
      name: cleanName,
      email: cleanEmail,
      role: role,
    );
  }

  static Future<FirebaseAuthResult?> signInWithGoogle() async {
    if (!isAvailable) return null;
    final googleUser = await GoogleSignIn().signIn();
    if (googleUser == null) return null; // User cancelled

    final googleAuth = await googleUser.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );
    final cred = await _auth.signInWithCredential(credential);
    final user = cred.user;
    if (user == null) return null;

    final email = user.email ?? googleUser.email;
    final docRef = _db.collection('users').doc(user.uid);
    final snap = await docRef.get();
    final data = snap.data();
    final role = parseRole(data?['role'] as String?, email);
    final name = (user.displayName?.trim().isNotEmpty == true)
        ? user.displayName!.trim()
        : (googleUser.displayName?.trim().isNotEmpty == true
              ? googleUser.displayName!.trim()
              : email.split('@').first);

    if (isDeletedAccount(data)) {
      try {
        await _recreateDeletedAccountProfile(
          user: user,
          name: name,
          email: email,
          provider: 'google',
          photoUrl: user.photoURL ?? googleUser.photoUrl ?? '',
        );
      } on FirebaseException {
        await _auth.signOut();
        rethrow;
      }
    } else {
      final restriction = accountRestrictionFrom(data);
      if (restriction != null) {
        await _auth.signOut();
        throw restriction;
      }
      await docRef.set({
        'uid': user.uid,
        'name': name,
        'email': email,
        'role': role.name,
        'accountStatus': 'active',
        'provider': 'google',
        'photoUrl': user.photoURL ?? googleUser.photoUrl ?? '',
        'lastLoginAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }

    await recordSecurityActivity(
      action: 'Google sign-in',
      details: 'Google OAuth sign-in succeeded.',
    );

    return FirebaseAuthResult(
      uid: user.uid,
      name: name,
      email: email,
      role: isDeletedAccount(data) ? UserRole.learner : role,
      reviewNotifications: (data?['reviewNotifications'] as bool?) ?? true,
      autoplayPronunciation:
          (data?['autoplayPronunciation'] as bool?) ?? false,
      isDarkMode: (data?['isDarkMode'] as bool?) ?? false,
      requestedReviewer: (data?['requestedReviewer'] as bool?) ?? false,
      studyStreak: (data?['studyStreak'] as num?)?.toInt() ?? 0,
      wordsLearnedToday: (data?['wordsLearnedToday'] as num?)?.toInt() ?? 0,
    );
  }

  static Future<void> signOut() async {
    if (!isAvailable) return;
    try {
      await GoogleSignIn().signOut();
    } catch (_) {}
    await _auth.signOut();
  }

  static Future<void> saveCommunityEntry(
    LexiconEntry entry, {
    Uint8List? audioBytes,
  }) async {
    if (!hasSignedInUser) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'Sign in with Firebase before saving community data.',
      );
    }
    final ownerUid = entry.ownerUid ?? currentUserUid!;
    final batch = _db.batch();
    if (audioBytes != null) {
      if (audioBytes.length > 700 * 1024) {
        throw ArgumentError.value(
          audioBytes.length,
          'audioBytes.length',
          'Community audio must be shorter than five seconds.',
        );
      }
      batch.set(_db.collection('community_audio').doc(entry.id), {
        'audioData': Blob(audioBytes),
        'contentType': 'audio/wav',
        'durationSeconds': entry.audioDurationSeconds,
        'ownerUid': ownerUid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    batch.set(_db.collection('community_entries').doc(entry.id), {
      'id': entry.id,
      'subanen': entry.subanen,
      'dialect': entry.dialect,
      'phonetic': entry.phonetic,
      'filipino': entry.filipino,
      'english': entry.english,
      'partOfSpeech': entry.partOfSpeech,
      'meaning': entry.meaning,
      'exampleSubanen': entry.exampleSubanen,
      'exampleFilipino': entry.exampleFilipino,
      'exampleEnglish': entry.exampleEnglish,
      'culturalNote': entry.culturalNote,
      'related': entry.related,
      'isVerified': entry.isVerified,
      'isAiSuggestion': entry.isAiSuggestion,
      'hasAudio': entry.hasAudio,
      'consentGiven': entry.consentGiven,
      'consentRecordedAt':
          entry.consentGiven &&
              entry.status == EntryStatus.pending &&
              entry.ownerUid == currentUserUid
          ? FieldValue.serverTimestamp()
          : entry.consentRecordedAt == null
          ? null
          : Timestamp.fromDate(entry.consentRecordedAt!),
      'audioDurationSeconds': entry.audioDurationSeconds,
      'audioId': entry.audioId,
      'ownerUid': ownerUid,
      'category': entry.category,
      'submittedBy': entry.submittedBy,
      'reviewerNotes': entry.reviewerNotes ?? '',
      'status': entry.status.name,
      'submittedAt': Timestamp.fromDate(entry.submittedAt),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    if ((_auth.currentUser?.email ?? '').trim().toLowerCase() == adminEmail) {
      _addAdminAuditRecord(
        batch,
        action: entry.status == EntryStatus.verified
            ? 'Published community entry'
            : 'Updated community entry',
        item: entry.subanen,
        targetId: entry.id,
      );
    }
    await batch.commit();
  }

  static Future<void> deleteCommunityEntry(
    String entryId, {
    String? audioId,
    String? itemLabel,
  }) async {
    _requireAdmin();
    final batch = _db.batch();
    batch.delete(_db.collection('community_entries').doc(entryId));
    if (audioId != null) {
      batch.delete(_db.collection('community_audio').doc(audioId));
    }
    _addAdminAuditRecord(
      batch,
      action: 'Deleted community entry',
      item: itemLabel ?? entryId,
      targetId: entryId,
    );
    await batch.commit();
  }

  static Future<Uint8List?> fetchCommunityAudio(String entryId) async {
    if (!hasSignedInUser) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'Sign in with Firebase to play community audio.',
      );
    }
    final snapshot = await _db.collection('community_audio').doc(entryId).get();
    final audioData = snapshot.data()?['audioData'];
    if (audioData == null) return null;
    if (audioData is Blob) return audioData.bytes;
    if (audioData is Uint8List) return audioData;
    throw StateError('Community audio has an unsupported Firestore format.');
  }

  static Future<List<LexiconEntry>> fetchCommunityEntries() async {
    if (!hasSignedInUser) return const [];
    final entries = _db.collection('community_entries');
    final isAdmin =
        (_auth.currentUser?.email ?? '').trim().toLowerCase() == adminEmail;
    final documents = isAdmin
        ? (await entries
                  .orderBy('submittedAt', descending: true)
                  .limit(500)
                  .get())
              .docs
        : (await Future.wait([
            entries.where('status', isEqualTo: 'verified').limit(500).get(),
            entries
                .where('ownerUid', isEqualTo: currentUserUid)
                .limit(500)
                .get(),
          ])).expand((snapshot) => snapshot.docs).toList();
    final uniqueDocuments =
        {for (final doc in documents) doc.id: doc}.values.toList()..sort((
          a,
          b,
        ) {
          final aTime = a.data()['updatedAt'];
          final bTime = b.data()['updatedAt'];
          final aMillis = aTime is Timestamp ? aTime.millisecondsSinceEpoch : 0;
          final bMillis = bTime is Timestamp ? bTime.millisecondsSinceEpoch : 0;
          return bMillis.compareTo(aMillis);
        });
    return uniqueDocuments.map((doc) {
      final d = doc.data();
      final rawStatus = (d['status'] as String?) ?? 'pending';
      final status = EntryStatus.values.firstWhere(
        (s) => s.name == rawStatus,
        orElse: () => EntryStatus.pending,
      );
      return LexiconEntry(
        id: (d['id'] as String?) ?? doc.id,
        subanen: (d['subanen'] as String?) ?? '',
        dialect: (d['dialect'] as String?) ?? 'Central Subanen (Community)',
        phonetic: (d['phonetic'] as String?) ?? '',
        filipino: (d['filipino'] as String?) ?? '',
        english: (d['english'] as String?) ?? '',
        partOfSpeech: (d['partOfSpeech'] as String?) ?? 'Word',
        meaning: (d['meaning'] as String?) ?? '',
        exampleSubanen: (d['exampleSubanen'] as String?) ?? '',
        exampleFilipino: (d['exampleFilipino'] as String?) ?? '',
        exampleEnglish: (d['exampleEnglish'] as String?) ?? '',
        culturalNote: (d['culturalNote'] as String?) ?? '',
        related: (d['related'] as String?) ?? '',
        isVerified:
            (d['isVerified'] as bool?) ?? (status == EntryStatus.verified),
        isAiSuggestion: (d['isAiSuggestion'] as bool?) ?? false,
        sourceCollection: 'community_entries',
        hasAudio: (d['hasAudio'] as bool?) ?? false,
        consentGiven: (d['consentGiven'] as bool?) ?? false,
        consentRecordedAt: (d['consentRecordedAt'] as Timestamp?)?.toDate(),
        audioDurationSeconds: (d['audioDurationSeconds'] as int?) ?? 0,
        audioId: (d['audioId'] as String?),
        ownerUid: (d['ownerUid'] as String?),
        category: (d['category'] as String?) ?? 'General',
        submittedBy: (d['submittedBy'] as String?) ?? 'Community Member',
        reviewerNotes: (d['reviewerNotes'] as String?)?.isNotEmpty == true
            ? d['reviewerNotes'] as String
            : null,
        submittedAt: (d['submittedAt'] as Timestamp?)?.toDate(),
        status: status,
      );
    }).toList();
  }

  static Future<void> submitTranslationCorrection({
    required LexiconEntry entry,
    required String proposedFilipino,
    required String proposedEnglish,
    required String submittedBy,
    required String notes,
  }) async {
    if (!hasSignedInUser) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'Sign in before suggesting a translation correction.',
      );
    }
    final filipino = proposedFilipino.trim();
    final english = proposedEnglish.trim();
    if (filipino.isEmpty || english.isEmpty) {
      throw ArgumentError('Both translations are required.');
    }
    if (filipino == entry.filipino.trim() && english == entry.english.trim()) {
      throw ArgumentError('Change at least one translation before submitting.');
    }
    final targetCollection =
        entry.sourceCollection == 'community_entries' || entry.ownerUid != null
        ? 'community_entries'
        : 'dictionary_entries';
    await _db.collection('correction_suggestions').add({
      'targetId': entry.id,
      'targetCollection': targetCollection,
      'subanen': entry.subanen,
      'partOfSpeech': entry.partOfSpeech,
      'originalFilipino': entry.filipino,
      'originalEnglish': entry.english,
      'proposedFilipino': filipino,
      'proposedEnglish': english,
      'notes': notes.trim(),
      'ownerUid': currentUserUid,
      'submittedBy': submittedBy.trim(),
      'status': 'pending',
      'submittedAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<List<LexiconEntry>> _fetchCorrectionSuggestions(
    String status,
  ) async {
    _requireAdmin();
    final snapshot = await _db
        .collection('correction_suggestions')
        .where('status', isEqualTo: status)
        .limit(500)
        .get();
    return snapshot.docs.map((document) {
      final data = document.data();
      final timestamp = data['submittedAt'];
      return LexiconEntry(
        id: document.id,
        subanen: (data['subanen'] as String?) ?? '',
        phonetic: (data['phonetic'] as String?) ?? '',
        filipino: (data['proposedFilipino'] as String?) ?? '',
        english: (data['proposedEnglish'] as String?) ?? '',
        partOfSpeech: (data['partOfSpeech'] as String?) ?? 'Word',
        isVerified: false,
        isCorrectionSuggestion: true,
        correctionTargetId: data['targetId'] as String?,
        correctionTargetCollection: data['targetCollection'] as String?,
        originalFilipino: (data['originalFilipino'] as String?) ?? '',
        originalEnglish: (data['originalEnglish'] as String?) ?? '',
        hasAudio: false,
        audioDurationSeconds: 0,
        ownerUid: data['ownerUid'] as String?,
        submittedBy: (data['submittedBy'] as String?) ?? 'Community member',
        reviewerNotes: (data['notes'] as String?)?.isNotEmpty == true
            ? data['notes'] as String
            : null,
        submittedAt: timestamp is Timestamp
            ? timestamp.toDate()
            : DateTime.now(),
        status: status == 'rejected'
            ? EntryStatus.rejected
            : EntryStatus.pending,
      );
    }).toList();
  }

  static Future<List<LexiconEntry>> fetchPendingCorrectionSuggestions() =>
      _fetchCorrectionSuggestions('pending');

  static Future<List<LexiconEntry>> fetchRejectedCorrectionSuggestions() =>
      _fetchCorrectionSuggestions('rejected');

  static Future<void> approveTranslationCorrection({
    required String suggestionId,
    required String filipino,
    required String english,
    required String notes,
  }) async {
    _requireAdmin();
    final suggestionRef = _db
        .collection('correction_suggestions')
        .doc(suggestionId);
    final admin = _auth.currentUser!;
    await _db.runTransaction((transaction) async {
      final suggestionSnapshot = await transaction.get(suggestionRef);
      final suggestion = suggestionSnapshot.data();
      if (suggestion == null || suggestion['status'] != 'pending') {
        throw FirebaseException(
          plugin: 'cloud_firestore',
          message: 'This correction is no longer pending review.',
        );
      }
      final targetIdValue = suggestion['targetId'];
      final targetCollectionValue = suggestion['targetCollection'];
      if (targetIdValue is! String ||
          targetCollectionValue is! String ||
          (targetCollectionValue != 'dictionary_entries' &&
              targetCollectionValue != 'community_entries')) {
        throw FirebaseException(
          plugin: 'cloud_firestore',
          message: 'The correction has an invalid target entry.',
        );
      }
      final targetId = targetIdValue;
      final targetCollection = targetCollectionValue;
      final targetRef = _db.collection(targetCollection).doc(targetId);
      final targetSnapshot = await transaction.get(targetRef);
      final target = targetSnapshot.data();
      if (target == null) {
        throw FirebaseException(
          plugin: 'cloud_firestore',
          message: 'The original entry no longer exists.',
        );
      }
      final correctedFilipino = filipino.trim();
      final correctedEnglish = english.trim();
      if (correctedFilipino.isEmpty || correctedEnglish.isEmpty) {
        throw ArgumentError('Both translations are required.');
      }
      transaction.update(targetRef, {
        'filipino': correctedFilipino,
        'english': correctedEnglish,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (targetCollection == 'dictionary_entries') {
        transaction.set(_db.collection('dictionary_overrides').doc(targetId), {
          'id': targetId,
          'subanen': (target['subanen'] as String?) ?? suggestion['subanen'],
          'filipino': correctedFilipino,
          'english': correctedEnglish,
          'isDeleted': false,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
      transaction.update(suggestionRef, {
        'status': 'approved',
        'reviewerNotes': notes.trim(),
        'reviewedAt': FieldValue.serverTimestamp(),
        'reviewedBy': admin.uid,
      });
      transaction.set(_db.collection('admin_audit_log').doc(), {
        'action': 'Applied translation correction',
        'item': (suggestion['subanen'] as String?) ?? targetId,
        'targetId': targetId,
        'adminUid': admin.uid,
        'adminEmail': admin.email ?? '',
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  static Future<void> rejectTranslationCorrection({
    required String suggestionId,
    required String targetId,
    required String itemLabel,
    required String reason,
  }) async {
    _requireAdmin();
    final batch = _db.batch();
    batch.update(_db.collection('correction_suggestions').doc(suggestionId), {
      'status': 'rejected',
      'reviewerNotes': reason.trim(),
      'reviewedAt': FieldValue.serverTimestamp(),
      'reviewedBy': currentUserUid,
    });
    _addAdminAuditRecord(
      batch,
      action: 'Rejected translation correction',
      item: itemLabel,
      targetId: targetId,
    );
    await batch.commit();
  }

  static Future<Map<String, Map<String, dynamic>>>
  fetchDictionaryOverrides() async {
    if (!hasSignedInUser) return const {};
    final snapshot = await _db.collection('dictionary_overrides').get();
    return {for (final document in snapshot.docs) document.id: document.data()};
  }

  static Future<void> updateApprovedDictionaryEntry(LexiconEntry entry) async {
    _requireAdmin();
    final dictionaryData = {
      'id': entry.id,
      'subanen': entry.subanen,
      'phonetic': entry.phonetic,
      'filipino': entry.filipino,
      'english': entry.english,
      'partOfSpeech': entry.partOfSpeech,
      'meaning': entry.meaning,
      'dialect': entry.dialect,
      'related': entry.related,
      'category': entry.category,
      'source': entry.submittedBy,
      'isVerified': true,
      'status': EntryStatus.verified.name,
      'isDeleted': false,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    final batch = _db.batch();
    batch.set(
      _db.collection('dictionary_entries').doc(entry.id),
      dictionaryData,
      SetOptions(merge: true),
    );
    batch.set(
      _db.collection('dictionary_overrides').doc(entry.id),
      dictionaryData,
      SetOptions(merge: true),
    );
    _addAdminAuditRecord(
      batch,
      action: 'Edited dictionary entry',
      item: entry.subanen,
      targetId: entry.id,
    );
    await batch.commit();
  }

  static Future<void> deleteApprovedDictionaryEntry({
    required String entryId,
    required String itemLabel,
  }) async {
    _requireAdmin();
    final batch = _db.batch();
    batch.delete(_db.collection('dictionary_entries').doc(entryId));
    batch.set(_db.collection('dictionary_overrides').doc(entryId), {
      'id': entryId,
      'isDeleted': true,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    _addAdminAuditRecord(
      batch,
      action: 'Deleted dictionary entry',
      item: itemLabel,
      targetId: entryId,
    );
    await batch.commit();
  }

  static Future<void> uploadDictionaryEntries(
    List<LexiconEntry> entries, {
    required void Function(int uploaded, int total) onProgress,
  }) async {
    if (!hasSignedInUser) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'Only the Firebase admin account can upload the dictionary.',
      );
    }
    final user = _auth.currentUser;
    if (user?.email?.trim().toLowerCase() != adminEmail) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'Only the Firebase admin account can upload the dictionary.',
      );
    }

    const batchSize = 400;
    final collection = _db.collection('dictionary_entries');
    for (var start = 0; start < entries.length; start += batchSize) {
      final end = (start + batchSize).clamp(0, entries.length).toInt();
      final batch = _db.batch();
      for (final entry in entries.sublist(start, end)) {
        batch.set(collection.doc(entry.id), {
          'id': entry.id,
          'subanen': entry.subanen,
          'phonetic': entry.phonetic,
          'filipino': entry.filipino,
          'english': entry.english,
          'partOfSpeech': entry.partOfSpeech,
          'meaning': entry.meaning,
          'dialect': entry.dialect,
          'related': entry.related,
          'category': entry.category,
          'source': entry.submittedBy,
          'isVerified': true,
          'status': EntryStatus.verified.name,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
      if (end == entries.length) {
        _addAdminAuditRecord(
          batch,
          action: 'Uploaded bundled dictionary',
          item: '${entries.length} dictionary entries',
          targetId: 'dictionary',
        );
      }
      await batch.commit();
      onProgress(end, entries.length);
    }
  }

  static Future<String?> saveTranslationHistory({
    required String sourceText,
    required String translatedText,
    required String direction,
  }) async {
    if (!isAvailable) return null;
    final uid = _auth.currentUser?.uid;
    if (uid == null) return null;
    final docRef = await _db
        .collection('users')
        .doc(uid)
        .collection('history')
        .add({
          'sourceText': sourceText,
          'translatedText': translatedText,
          'direction': direction,
          'timestamp': FieldValue.serverTimestamp(),
        });
    return docRef.id;
  }

  static Future<List<Map<String, dynamic>>> fetchTranslationHistory({
    int limit = 50,
  }) async {
    if (!hasSignedInUser) return const [];
    final uid = _auth.currentUser!.uid;
    final snapshot = await _db
        .collection('users')
        .doc(uid)
        .collection('history')
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .get();
    return snapshot.docs.map((doc) {
      final data = doc.data();
      return <String, dynamic>{'id': doc.id, ...data};
    }).toList();
  }

  static Future<void> deleteTranslationHistoryItem(String docId) async {
    if (!hasSignedInUser || docId.isEmpty) return;
    final uid = _auth.currentUser!.uid;
    await _db
        .collection('users')
        .doc(uid)
        .collection('history')
        .doc(docId)
        .delete();
  }

  static Future<void> clearTranslationHistory() async {
    if (!hasSignedInUser) return;
    final uid = _auth.currentUser!.uid;
    await _deleteSubcollection(
      _db.collection('users').doc(uid).collection('history'),
    );
  }

  static Future<Set<String>> fetchSavedWordIds() async {
    if (!hasSignedInUser) return const {};
    final uid = _auth.currentUser!.uid;
    final snapshot = await _db
        .collection('users')
        .doc(uid)
        .collection('saved_words')
        .get();
    return snapshot.docs.map((doc) => doc.id).toSet();
  }

  static Future<void> saveBookmark({
    required LexiconEntry entry,
    required bool isSaved,
  }) async {
    if (!isAvailable) return;
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    final ref = _db
        .collection('users')
        .doc(uid)
        .collection('saved_words')
        .doc(entry.id);
    if (isSaved) {
      await ref.set({
        'id': entry.id,
        'subanen': entry.subanen,
        'english': entry.english,
        'filipino': entry.filipino,
        'savedAt': FieldValue.serverTimestamp(),
      });
    } else {
      await ref.delete();
    }
  }

  static Future<void> updateUserProfileName(String name) async {
    if (!hasSignedInUser) return;
    final user = _auth.currentUser!;
    final cleanName = SecurityUtils.sanitizeInput(
      name,
      maxLength: SecurityUtils.maxNameLength,
    );
    if (cleanName.isEmpty) return;
    await user.updateDisplayName(cleanName);
    await _db.collection('users').doc(user.uid).set({
      'name': cleanName,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<void> updateUserPreferences({
    bool? reviewNotifications,
    bool? autoplayPronunciation,
    bool? isDarkMode,
    bool? requestedReviewer,
    int? studyStreak,
    int? wordsLearnedToday,
    int? savedCount,
    int? entriesCount,
  }) async {
    if (!hasSignedInUser) return;
    final uid = _auth.currentUser!.uid;
    final updates = <String, dynamic>{};
    if (reviewNotifications != null) {
      updates['reviewNotifications'] = reviewNotifications;
    }
    if (autoplayPronunciation != null) {
      updates['autoplayPronunciation'] = autoplayPronunciation;
    }
    if (isDarkMode != null) updates['isDarkMode'] = isDarkMode;
    if (requestedReviewer != null) {
      updates['requestedReviewer'] = requestedReviewer;
    }
    if (studyStreak != null) updates['studyStreak'] = studyStreak;
    if (wordsLearnedToday != null) {
      updates['wordsLearnedToday'] = wordsLearnedToday;
    }
    if (savedCount != null) updates['savedCount'] = savedCount;
    if (entriesCount != null) updates['entriesCount'] = entriesCount;
    if (updates.isEmpty) return;
    await _db
        .collection('users')
        .doc(uid)
        .set(updates, SetOptions(merge: true));
  }

  static Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (!hasSignedInUser) {
      throw FirebaseException(
        plugin: 'firebase_auth',
        message: 'Sign in before changing your password.',
      );
    }
    final user = _auth.currentUser!;
    final email = user.email;
    if (email == null || !canChangePassword) {
      throw FirebaseException(
        plugin: 'firebase_auth',
        message: 'Password changes apply only to email and password accounts.',
      );
    }
    final passwordIssue = SecurityUtils.validatePasswordStrength(newPassword);
    if (passwordIssue != null) {
      throw ArgumentError(passwordIssue);
    }
    final cred = EmailAuthProvider.credential(
      email: email,
      password: currentPassword,
    );
    await user.reauthenticateWithCredential(cred);
    await user.updatePassword(newPassword);
    await recordSecurityActivity(
      action: 'Password changed',
      details: 'User updated account password after re-authentication.',
    );
  }

  static Future<void> deleteOwnAccount({String? currentPassword}) async {
    if (!hasSignedInUser) {
      throw FirebaseException(
        plugin: 'firebase_auth',
        message: 'Sign in before deleting your account.',
      );
    }
    final user = _auth.currentUser!;
    final email = user.email ?? '';
    if (email.trim().toLowerCase() == adminEmail) {
      throw FirebaseException(
        plugin: 'firebase_auth',
        message: 'The primary admin account cannot be self-deleted.',
      );
    }
    if (canChangePassword &&
        currentPassword != null &&
        currentPassword.isNotEmpty) {
      final cred = EmailAuthProvider.credential(
        email: email,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(cred);
    }
    final userDocument = _db.collection('users').doc(user.uid);
    await userDocument
        .collection('private_settings')
        .doc('gemini_api_key')
        .delete();
    await _deleteSubcollection(userDocument.collection('history'));
    await _deleteSubcollection(userDocument.collection('saved_words'));
    await _deleteSubcollection(userDocument.collection('notifications'));
    await userDocument.set({
      'accountStatus': ManagedAccountStatus.deleted.name,
      'accountStatusReason': 'Deleted by account owner',
      'accountStatusUpdatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await recordSecurityActivity(
      action: 'Account self-deleted',
      details: 'User removed their profile and cleared personal data.',
      severity: 'warning',
    );
    await signOut();
  }

  static Future<void> setManagedUserRole({
    required String uid,
    required UserRole role,
  }) async {
    _requireAdmin();
    if (uid == currentUserUid) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'You cannot change your own primary admin role.',
      );
    }
    final userDocument = _db.collection('users').doc(uid);
    final target = await userDocument.get();
    if (!target.exists) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'That Firebase account no longer exists.',
      );
    }
    if ((target.data()?['email'] as String?)?.trim().toLowerCase() ==
        adminEmail) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'The primary admin role cannot be modified.',
      );
    }
    final batch = _db.batch();
    batch.set(userDocument, {
      'role': role.name,
      'requestedReviewer': false,
      'roleUpdatedAt': FieldValue.serverTimestamp(),
      'roleUpdatedBy': currentUserUid,
    }, SetOptions(merge: true));
    batch.set(userDocument.collection('notifications').doc(), {
      'title': 'Account Role Updated',
      'body': 'An administrator changed your role to ${role.displayName}.',
      'type': 'security',
      'isRead': false,
      'timestamp': FieldValue.serverTimestamp(),
    });
    _addAdminAuditRecord(
      batch,
      action: 'Assigned role ${role.displayName}',
      item: (target.data()?['name'] as String?) ?? target.id,
      targetId: uid,
    );
    await batch.commit();
  }

  static Future<void> deleteCommunityEntryByOwner(
    String entryId, {
    String? audioId,
  }) async {
    if (!hasSignedInUser) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'Sign in before deleting a submission.',
      );
    }
    final batch = _db.batch();
    batch.delete(_db.collection('community_entries').doc(entryId));
    if (audioId != null && audioId.isNotEmpty) {
      batch.delete(_db.collection('community_audio').doc(audioId));
    }
    await batch.commit();
  }

  static Future<List<Map<String, dynamic>>> fetchUserNotifications({
    int limit = 50,
  }) async {
    if (!hasSignedInUser) return const [];
    final uid = _auth.currentUser!.uid;
    final snapshot = await _db
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .get();
    return snapshot.docs
        .map((doc) => <String, dynamic>{'id': doc.id, ...doc.data()})
        .toList();
  }

  static Future<String?> createUserNotification({
    String? targetUid,
    required String title,
    required String body,
    required String type,
  }) async {
    if (!hasSignedInUser) return null;
    final uid = targetUid ?? _auth.currentUser!.uid;
    final docRef = await _db
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .add({
          'title': title,
          'body': body,
          'type': type,
          'isRead': false,
          'timestamp': FieldValue.serverTimestamp(),
        });
    return docRef.id;
  }

  static Future<void> markAllUserNotificationsRead() async {
    if (!hasSignedInUser) return;
    final uid = _auth.currentUser!.uid;
    final snapshot = await _db
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .where('isRead', isEqualTo: false)
        .get();
    if (snapshot.docs.isEmpty) return;
    final batch = _db.batch();
    for (final doc in snapshot.docs) {
      batch.update(doc.reference, {'isRead': true});
    }
    await batch.commit();
  }

  static Future<void> markUserNotificationRead(String notificationId) async {
    if (!hasSignedInUser || notificationId.isEmpty) return;
    final uid = _auth.currentUser!.uid;
    await _db
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .doc(notificationId)
        .set({'isRead': true}, SetOptions(merge: true));
  }

  static Future<void> recordSecurityActivity({
    required String action,
    required String details,
    String severity = 'info',
  }) async {
    if (!hasSignedInUser) return;
    final user = _auth.currentUser!;
    try {
      await _db.collection('security_activity_log').add({
        'action': SecurityUtils.sanitizeInput(action, maxLength: 120),
        'details': SecurityUtils.sanitizeInput(details, maxLength: 500),
        'actorUid': user.uid,
        'actorEmail': user.email ?? '',
        'severity': severity,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (error) {
      debugPrint('Failed to record security activity: $error');
    }
  }

  static Future<List<SecurityActivityEvent>> fetchSecurityActivity({
    int limit = 100,
  }) async {
    _requireAdmin();
    final snapshot = await _db
        .collection('security_activity_log')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .get();
    return snapshot.docs.map(SecurityActivityEvent.fromDocument).toList();
  }

  static Future<void> submitSecurityReport({
    required String category,
    required String description,
    String targetReference = '',
  }) async {
    if (!hasSignedInUser) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'Sign in before submitting a security incident report.',
      );
    }
    final user = _auth.currentUser!;
    final cleanDescription = SecurityUtils.sanitizeInput(
      description,
      maxLength: SecurityUtils.maxReportLength,
    );
    if (cleanDescription.length < 10) {
      throw ArgumentError(
        'Provide at least 10 characters describing the incident.',
      );
    }
    await _db.collection('security_reports').add({
      'category': SecurityUtils.sanitizeInput(category, maxLength: 120),
      'description': cleanDescription,
      'targetReference': SecurityUtils.sanitizeInput(
        targetReference,
        maxLength: 200,
      ),
      'reporterUid': user.uid,
      'reporterEmail': user.email ?? '',
      'status': SecurityReportStatus.open.name,
      'resolutionNotes': '',
      'createdAt': FieldValue.serverTimestamp(),
    });
    await recordSecurityActivity(
      action: 'Security incident reported',
      details: 'Category: $category',
      severity: 'alert',
    );
  }

  static Future<List<SecurityReport>> fetchSecurityReports({
    int limit = 100,
  }) async {
    _requireAdmin();
    final snapshot = await _db
        .collection('security_reports')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .get();
    return snapshot.docs.map(SecurityReport.fromDocument).toList();
  }

  static Future<void> updateSecurityReportStatus({
    required String reportId,
    required SecurityReportStatus status,
    required String resolutionNotes,
  }) async {
    _requireAdmin();
    final batch = _db.batch();
    batch.update(_db.collection('security_reports').doc(reportId), {
      'status': status.name,
      'resolutionNotes': SecurityUtils.sanitizeInput(
        resolutionNotes,
        maxLength: 500,
      ),
      'reviewedAt': FieldValue.serverTimestamp(),
      'reviewedBy': currentUserUid,
    });
    _addAdminAuditRecord(
      batch,
      action: 'Updated security report to ${status.label}',
      item: reportId,
      targetId: reportId,
    );
    await batch.commit();
  }

  static Future<SystemBackupRecord> createSystemBackup({
    required String label,
  }) async {
    _requireAdmin();
    final communitySnapshot = await _db.collection('community_entries').get();
    final overridesSnapshot = await _db.collection('dictionary_overrides').get();
    final communityList = communitySnapshot.docs
        .map((doc) => _jsonifyFirestoreMap(doc.id, doc.data()))
        .toList();
    final overridesList = overridesSnapshot.docs
        .map((doc) => _jsonifyFirestoreMap(doc.id, doc.data()))
        .toList();
    final payload = jsonEncode({
      'schemaVersion': 1,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'community_entries': communityList,
      'dictionary_overrides': overridesList,
    });
    final cleanLabel = SecurityUtils.sanitizeInput(label, maxLength: 100);
    final finalLabel = cleanLabel.isEmpty ? 'Manual Backup' : cleanLabel;
    final docRef = _db.collection('system_backups').doc();
    final batch = _db.batch();
    batch.set(docRef, {
      'label': finalLabel,
      'createdByEmail': _auth.currentUser?.email ?? adminEmail,
      'communityCount': communityList.length,
      'overridesCount': overridesList.length,
      'payloadJson': payload,
      'createdAt': FieldValue.serverTimestamp(),
    });
    _addAdminAuditRecord(
      batch,
      action: 'Created system backup',
      item: finalLabel,
      targetId: docRef.id,
    );
    await batch.commit();
    return SystemBackupRecord(
      id: docRef.id,
      label: finalLabel,
      createdByEmail: _auth.currentUser?.email ?? adminEmail,
      communityCount: communityList.length,
      overridesCount: overridesList.length,
      createdAt: DateTime.now(),
      payloadJson: payload,
    );
  }

  static Future<List<SystemBackupRecord>> fetchSystemBackups({
    int limit = 25,
  }) async {
    _requireAdmin();
    final snapshot = await _db
        .collection('system_backups')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .get();
    return snapshot.docs.map(SystemBackupRecord.fromDocument).toList();
  }

  static Future<Map<String, int>> restoreSystemBackupFromJson(
    String payloadJson,
  ) async {
    _requireAdmin();
    final decoded = jsonDecode(payloadJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Backup payload must be a JSON object.');
    }
    final communityRaw = decoded['community_entries'];
    final overridesRaw = decoded['dictionary_overrides'];
    if (communityRaw is! List || overridesRaw is! List) {
      throw const FormatException(
        'Backup payload is missing community_entries or dictionary_overrides.',
      );
    }

    var restoredCommunity = 0;
    var restoredOverrides = 0;

    final operations = <({DocumentReference<Map<String, dynamic>> ref, Map<String, dynamic> data})>[];
    for (final item in communityRaw) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final id = map.remove('__docId') as String? ?? (map['id'] as String?);
      if (id == null || id.isEmpty) continue;
      for (final dateKey in ['submittedAt', 'consentRecordedAt']) {
        final rawDate = map[dateKey];
        if (rawDate is String) {
          final parsed = DateTime.tryParse(rawDate);
          if (parsed != null) {
            map[dateKey] = Timestamp.fromDate(parsed);
          }
        }
      }
      map['updatedAt'] = FieldValue.serverTimestamp();
      operations.add((
        ref: _db.collection('community_entries').doc(id),
        data: map,
      ));
      restoredCommunity++;
    }
    for (final item in overridesRaw) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final id = map.remove('__docId') as String? ?? (map['id'] as String?);
      if (id == null || id.isEmpty) continue;
      map['updatedAt'] = FieldValue.serverTimestamp();
      operations.add((
        ref: _db.collection('dictionary_overrides').doc(id),
        data: map,
      ));
      restoredOverrides++;
    }

    for (var start = 0; start < operations.length; start += 400) {
      final end = (start + 400).clamp(0, operations.length).toInt();
      final batch = _db.batch();
      for (final op in operations.sublist(start, end)) {
        batch.set(op.ref, op.data, SetOptions(merge: true));
      }
      if (end == operations.length) {
        _addAdminAuditRecord(
          batch,
          action: 'Restored system backup',
          item:
              '$restoredCommunity community, $restoredOverrides overrides',
          targetId: 'system_restore',
        );
      }
      await batch.commit();
    }
    if (operations.isEmpty) {
      final batch = _db.batch();
      _addAdminAuditRecord(
        batch,
        action: 'Restored empty backup',
        item: '0 records',
        targetId: 'system_restore',
      );
      await batch.commit();
    }

    return {
      'community': restoredCommunity,
      'overrides': restoredOverrides,
    };
  }

  static Map<String, dynamic> _jsonifyFirestoreMap(
    String docId,
    Map<String, dynamic> raw,
  ) {
    final result = <String, dynamic>{'__docId': docId};
    for (final entry in raw.entries) {
      final value = entry.value;
      if (value is Timestamp) {
        result[entry.key] = value.toDate().toUtc().toIso8601String();
      } else if (value is Blob) {
        continue;
      } else {
        result[entry.key] = value;
      }
    }
    return result;
  }
}
