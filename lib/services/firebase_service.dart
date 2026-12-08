import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../firebase_options.dart';
import '../models/lexicon_entry.dart';
import '../models/user_profile.dart';

class FirebaseAuthResult {
  final String uid;
  final String name;
  final String email;
  final UserRole role;

  const FirebaseAuthResult({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
  });
}

/// Manages Firebase initialization, Authentication (Email & Google), and Firestore sync.
class FirebaseService {
  static const String adminEmail = 'admin@subanen.app';
  static const String adminPassword = 'Admin@Subanen2026';

  static bool _initialized = false;
  static bool get isAvailable => _initialized && Firebase.apps.isNotEmpty;
  static bool get hasSignedInUser => isAvailable && _auth.currentUser != null;

  static Future<FirebaseAuthResult?> restoreCurrentSession() async {
    if (!isAvailable) return null;
    final user = _auth.currentUser;
    if (user == null) return null;
    final email = user.email ?? '';
    UserRole role = _parseRole(null, email);
    String name = user.displayName?.trim().isNotEmpty == true
        ? user.displayName!.trim()
        : (role == UserRole.admin
            ? 'Subanen Admin'
            : (email.contains('@') ? email.split('@').first : 'Subanen Learner'));
    try {
      final snap = await _db.collection('users').doc(user.uid).get();
      final data = snap.data();
      if (data != null) {
        role = _parseRole(data['role'] as String?, email);
        final dbName = (data['name'] as String?)?.trim();
        if (dbName != null && dbName.isNotEmpty) {
          name = dbName;
        }
      }
    } catch (_) {}
    return FirebaseAuthResult(
      uid: user.uid,
      name: name,
      email: email,
      role: role,
    );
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

  static UserRole _parseRole(String? raw, String email) {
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

  static Future<FirebaseAuthResult?> signInWithEmail({
    required String email,
    required String password,
  }) async {
    if (!isAvailable) return null;
    final cleanEmail = email.trim();
    UserCredential cred;
    try {
      cred = await _auth.signInWithEmailAndPassword(
        email: cleanEmail,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      // Auto-provision the built-in admin account on first admin login
      if (cleanEmail.toLowerCase() == adminEmail &&
          password == adminPassword &&
          (e.code == 'user-not-found' || e.code == 'invalid-credential')) {
        cred = await _auth.createUserWithEmailAndPassword(
          email: cleanEmail,
          password: password,
        );
        await cred.user?.updateDisplayName('Subanen Admin');
      } else {
        rethrow;
      }
    }

    final user = cred.user;
    if (user == null) return null;

    final docRef = _db.collection('users').doc(user.uid);
    final snap = await docRef.get();
    final data = snap.data();
    final role = _parseRole(data?['role'] as String?, cleanEmail);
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
      'lastLoginAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    return FirebaseAuthResult(
      uid: user.uid,
      name: name,
      email: cleanEmail,
      role: role,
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
    final cred = await _auth.createUserWithEmailAndPassword(
      email: cleanEmail,
      password: password,
    );
    final user = cred.user;
    if (user == null) return null;
    await user.updateDisplayName(cleanName);

    final role = _parseRole(null, cleanEmail);
    await _db.collection('users').doc(user.uid).set({
      'uid': user.uid,
      'name': cleanName,
      'email': cleanEmail,
      'role': role.name,
      'provider': 'email',
      'savedCount': 0,
      'entriesCount': 0,
      'verifiedCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
      'lastLoginAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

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
    final role = _parseRole(data?['role'] as String?, email);
    final name = (user.displayName?.trim().isNotEmpty == true)
        ? user.displayName!.trim()
        : (googleUser.displayName?.trim().isNotEmpty == true
            ? googleUser.displayName!.trim()
            : email.split('@').first);

    await docRef.set({
      'uid': user.uid,
      'name': name,
      'email': email,
      'role': role.name,
      'provider': 'google',
      'photoUrl': user.photoURL ?? googleUser.photoUrl ?? '',
      'lastLoginAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    return FirebaseAuthResult(
      uid: user.uid,
      name: name,
      email: email,
      role: role,
    );
  }

  static Future<void> signOut() async {
    if (!isAvailable) return;
    try {
      await GoogleSignIn().signOut();
    } catch (_) {}
    await _auth.signOut();
  }

  static Future<void> saveCommunityEntry(LexiconEntry entry) async {
    if (!isAvailable) return;
    await _db.collection('community_entries').doc(entry.id).set({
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
      'isVerified': entry.isVerified,
      'isAiSuggestion': entry.isAiSuggestion,
      'hasAudio': entry.hasAudio,
      'category': entry.category,
      'submittedBy': entry.submittedBy,
      'reviewerNotes': entry.reviewerNotes ?? '',
      'status': entry.status.name,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<List<LexiconEntry>> fetchCommunityEntries() async {
    if (!isAvailable) return const [];
    final snap = await _db
        .collection('community_entries')
        .orderBy('updatedAt', descending: true)
        .limit(150)
        .get();
    return snap.docs.map((doc) {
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
        isVerified: (d['isVerified'] as bool?) ?? (status == EntryStatus.verified),
        isAiSuggestion: (d['isAiSuggestion'] as bool?) ?? false,
        hasAudio: (d['hasAudio'] as bool?) ?? false,
        category: (d['category'] as String?) ?? 'General',
        submittedBy: (d['submittedBy'] as String?) ?? 'Community Member',
        reviewerNotes: (d['reviewerNotes'] as String?)?.isNotEmpty == true
            ? d['reviewerNotes'] as String
            : null,
        status: status,
      );
    }).toList();
  }

  static Future<void> saveTranslationHistory({
    required String sourceText,
    required String translatedText,
    required String direction,
  }) async {
    if (!isAvailable) return;
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    await _db.collection('users').doc(uid).collection('history').add({
      'sourceText': sourceText,
      'translatedText': translatedText,
      'direction': direction,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  static Future<void> saveBookmark({
    required LexiconEntry entry,
    required bool isSaved,
  }) async {
    if (!isAvailable) return;
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    final ref =
        _db.collection('users').doc(uid).collection('saved_words').doc(entry.id);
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
}
