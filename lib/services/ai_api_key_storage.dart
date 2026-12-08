import 'package:firebase_core/firebase_core.dart';

import 'firebase_service.dart';

class AiApiKeyStorageException implements Exception {
  final String message;

  const AiApiKeyStorageException(this.message);

  @override
  String toString() => message;
}

abstract interface class AiApiKeyStorage {
  Future<String?> readForUser(String email);
  Future<void> writeForUser(String email, String value);
  Future<void> deleteForUser(String email);
}

class FirestoreAiApiKeyStorage implements AiApiKeyStorage {
  Future<T> _run<T>(Future<T> Function() operation, String action) async {
    try {
      return await operation();
    } on FirebaseException catch (error) {
      throw AiApiKeyStorageException(
        'Could not $action the Gemini API key: '
        '${error.message ?? error.code}',
      );
    }
  }

  @override
  Future<String?> readForUser(String email) =>
      _run(() => FirebaseService.readGeminiApiKey(email), 'load');

  @override
  Future<void> writeForUser(String email, String value) =>
      _run(() => FirebaseService.writeGeminiApiKey(email, value), 'save');

  @override
  Future<void> deleteForUser(String email) =>
      _run(() => FirebaseService.deleteGeminiApiKey(email), 'remove');
}
