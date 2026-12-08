import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/lexicon_entry.dart';

class AiServiceException implements Exception {
  final String message;
  const AiServiceException(this.message);

  @override
  String toString() => message;
}

/// Calls the Gemini API with Subanen dictionary context to translate or look up words.
class AiTranslationService {
  static const List<String> _models = [
    'gemini-3-flash-preview',
    'gemini-3.5-flash-lite',
    'gemini-3.1-flash-lite',
    'gemini-flash-latest',
  ];

  static Future<LexiconEntry> translate({
    required String query,
    required String direction,
    String dialect = 'All',
    required String apiKey,
    required List<LexiconEntry> dictionaryContext,
    required String submittedBy,
  }) async {
    final trimmedKey = apiKey.trim();
    if (trimmedKey.isEmpty) {
      throw const AiServiceException('No Gemini API key configured.');
    }

    final contextLines = dictionaryContext
        .take(24)
        .map((e) {
          final pos = e.partOfSpeech.isNotEmpty ? ' [${e.partOfSpeech}]' : '';
          final fil = e.filipino.isNotEmpty ? ' | Tagalog: ${e.filipino}' : '';
          return '- ${e.subanen}$pos | English: ${e.english}$fil';
        })
        .join('\n');

    final dialectLine = dialect == 'All'
        ? 'Target variety: Central Subanen (SIL syb, Sindangan / Zamboanga del Norte)'
        : 'Target variety / filter: Central Subanen ($dialect)';

    const systemInstruction = '''
You are an expert Central Subanen (SIL ISO 639-3: syb) linguist and translator.
Rules for accurate translation:
1. Ground every translation in the provided SIL Central Subanen Dictionary entries whenever a matching word or root exists. Do not invent Subanen words when an attested SIL word is provided.
2. Distinguish Central Subanen (syb) from Cebuano/Visayan and Tagalog. Use authentic Central Subanen vocabulary (e.g., gompia "good", gendaw "day", tubig "water", balay "house", kan "eat", inum "drink", angay "go", dini "here", ditu "there", enda "no/not", aku "I", ika "you", ita "we incl.", ami "we excl.", ilan "they", yen "he/she").
3. Account for Central Subanen affixes when analyzing or inflecting verbs: mig-/min- (completed), mog-/m- (non-past), peg- (progressive/gerund), ki-/ka- (stative), -en/-an (patient/locative focus).
4. Always provide natural, idiomatic translations across all three fields: "subanen", "filipino" (Tagalog), and "english".
5. Respond ONLY with valid JSON matching the requested schema.
''';

    final prompt = '''
Translation direction: $direction
$dialectLine
User input: "$query"

SIL Central Subanen Dictionary reference entries:
${contextLines.isEmpty ? '(No direct matches in local SIL dictionary; translate using Central Subanen grammar and vocabulary.)' : contextLines}

Respond ONLY with valid JSON matching this exact schema:
{
  "subanen": "Accurate Central Subanen word or sentence",
  "phonetic": "/syllabic·pronunciation/",
  "filipino": "Accurate Tagalog/Filipino translation",
  "english": "Accurate English translation",
  "partOfSpeech": "Noun | Verb | Adjective | Adverb | Pronoun | Phrase | Expression",
  "meaning": "Concise definition, root breakdown if affixed, and usage note",
  "exampleSubanen": "Natural example sentence in Central Subanen",
  "exampleFilipino": "Tagalog translation of the example",
  "exampleEnglish": "English translation of the example",
  "culturalNote": "Brief Central Subanen (syb) usage or dialect note"
}
''';

    http.Response? successResponse;
    String? lastError;

    for (final model in _models) {
      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent',
      );

      final response = await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': trimmedKey,
            },
            body: jsonEncode({
              'systemInstruction': {
                'parts': [
                  {'text': systemInstruction},
                ],
              },
              'contents': [
                {
                  'parts': [
                    {'text': prompt},
                  ],
                },
              ],
              'generationConfig': {
                'temperature': 0.0,
                'responseMimeType': 'application/json',
              },
            }),
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        successResponse = response;
        break;
      }

      final errBody = utf8.decode(response.bodyBytes);
      String detail = 'HTTP ${response.statusCode}';
      try {
        final errJson = jsonDecode(errBody) as Map<String, dynamic>;
        final msg = (errJson['error'] as Map<String, dynamic>?)?['message'];
        if (msg is String && msg.isNotEmpty) {
          detail = msg;
        }
      } catch (_) {}
      lastError = 'AI request failed: $detail';

      // Retry with next model only if model is unavailable/not found
      if (response.statusCode != 404) {
        throw AiServiceException(lastError);
      }
    }

    if (successResponse == null) {
      throw AiServiceException(lastError ?? 'AI request failed.');
    }

    final responseBody = utf8.decode(successResponse.bodyBytes);

    final body = jsonDecode(responseBody) as Map<String, dynamic>;
    final candidates = body['candidates'] as List<dynamic>?;
    if (candidates == null || candidates.isEmpty) {
      throw const AiServiceException('AI returned no candidates.');
    }

    final content =
        (candidates.first as Map<String, dynamic>)['content'] as Map<String, dynamic>?;
    final parts = content?['parts'] as List<dynamic>?;
    final rawText =
        (parts != null && parts.isNotEmpty) ? (parts.first as Map<String, dynamic>)['text'] as String? : null;

    if (rawText == null || rawText.trim().isEmpty) {
      throw const AiServiceException('AI returned an empty response.');
    }

    final cleanedJson = rawText
        .trim()
        .replaceFirst(RegExp(r'^```json\s*'), '')
        .replaceFirst(RegExp(r'^```\s*'), '')
        .replaceFirst(RegExp(r'\s*```$'), '')
        .trim();

    final parsed = jsonDecode(cleanedJson) as Map<String, dynamic>;

    String field(String key, [String fallback = '']) {
      final v = parsed[key];
      return v is String && v.trim().isNotEmpty ? v.trim() : fallback;
    }

    return LexiconEntry(
      id: 'ai-${DateTime.now().millisecondsSinceEpoch}',
      subanen: field('subanen', query),
      phonetic: field('phonetic', '/un·ve·ri·fied/'),
      filipino: field('filipino', 'Salin sa Filipino (AI)'),
      english: field('english', 'English translation (AI)'),
      partOfSpeech: field('partOfSpeech', 'Word'),
      meaning: field(
        'meaning',
        'Generated by Gemini AI using local Subanen dictionary context.',
      ),
      exampleSubanen: field('exampleSubanen'),
      exampleFilipino: field('exampleFilipino'),
      exampleEnglish: field('exampleEnglish'),
      culturalNote: field('culturalNote'),
      isVerified: false,
      isAiSuggestion: true,
      hasAudio: false,
      status: EntryStatus.pending,
      submittedBy: submittedBy,
    );
  }
}
