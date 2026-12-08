import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import '../models/lexicon_entry.dart';

List<LexiconEntry> _parseEntriesIsolate(String raw) {
  final decoded = jsonDecode(raw) as List<dynamic>;
  final entries = <LexiconEntry>[];

  for (var i = 0; i < decoded.length; i++) {
    final item = decoded[i] as Map<String, dynamic>;
    final subanen = (item['subanen'] as String? ?? '').trim();
    final english = (item['english'] as String? ?? '').trim();
    if (subanen.isEmpty || english.isEmpty) continue;

    final dialect = (item['dialect'] as String? ?? '').trim();
    final filipino = (item['filipino'] as String? ?? '').trim();
    final category = (item['category'] as String? ?? 'General').trim();
    final related = (item['related'] as String? ?? '').trim();
    final source = (item['source'] as String? ?? 'SIL Central Subanen Dictionary').trim();

    entries.add(
      LexiconEntry(
        id: 'dict-$i',
        subanen: subanen,
        phonetic: '',
        filipino: filipino,
        english: english,
        partOfSpeech: category,
        meaning: english,
        culturalNote: dialect.isNotEmpty ? 'Dialect: $dialect' : '',
        dialect: dialect,
        related: related,
        isVerified: true,
        hasAudio: false,
        category: category,
        submittedBy: source,
        status: EntryStatus.verified,
      ),
    );
  }

  return entries;
}

/// Loads the bundled Subanen dictionary JSON asset into [LexiconEntry] items.
class DictionaryLoader {
  static const String assetPath = 'assets/data/subanen_dictionary.json';

  static Future<List<LexiconEntry>> loadEntries() async {
    final raw = await rootBundle.loadString(assetPath);
    return compute(_parseEntriesIsolate, raw);
  }
}
