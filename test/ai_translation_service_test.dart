import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:subanen_translator/models/lexicon_entry.dart';
import 'package:subanen_translator/models/subanen_variety.dart';
import 'package:subanen_translator/services/ai_translation_service.dart';

void main() {
  test('tries the fallback model when Gemini reports high demand', () async {
    final requestedModels = <String>[];
    final client = MockClient((request) async {
      requestedModels.add(request.url.path.split('/').last.split(':').first);
      if (requestedModels.length == 1) {
        return http.Response(
          jsonEncode({
            'error': {'message': 'Model is experiencing high demand.'},
          }),
          503,
        );
      }

      return http.Response(
        jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {
                    'text': jsonEncode({
                      'subanen': 'gompia',
                      'english': 'good',
                    }),
                  },
                ],
              },
            },
          ],
        }),
        200,
      );
    });

    final result = await AiTranslationService.translate(
      query: 'good',
      direction: 'English → Subanen',
      apiKey: 'test-key',
      dictionaryContext: const [],
      submittedBy: 'test-user',
      client: client,
    );

    expect(requestedModels, ['gemini-3.5-flash-lite', 'gemini-3.1-flash-lite']);
    expect(result.subanen, 'gompia');
    expect(result.english, 'good');
  });

  test('does not retry a non-retryable API error', () async {
    var requestCount = 0;
    final client = MockClient((_) async {
      requestCount++;
      return http.Response(
        jsonEncode({
          'error': {'message': 'API key is invalid.'},
        }),
        400,
      );
    });

    await expectLater(
      AiTranslationService.translate(
        query: 'good',
        direction: 'English → Subanen',
        apiKey: 'invalid-key',
        dictionaryContext: const [],
        submittedBy: 'test-user',
        client: client,
      ),
      throwsA(isA<AiServiceException>()),
    );

    expect(requestCount, 1);
  });

  test('keeps dictionary references for long sentence inputs', () async {
    late String promptText;
    final client = MockClient((request) async {
      final requestBody = jsonDecode(request.body) as Map<String, dynamic>;
      final prompt =
          (requestBody['contents'] as List<dynamic>).first
              as Map<String, dynamic>;
      promptText =
          ((prompt['parts'] as List<dynamic>).first
                  as Map<String, dynamic>)['text']
              as String;
      return http.Response(
        jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {
                    'text': jsonEncode({
                      'subanen': 'translated sentence',
                      'english': 'sample sentence',
                    }),
                  },
                ],
              },
            },
          ],
        }),
        200,
      );
    });

    final dictionaryContext = List.generate(
      32,
      (index) => LexiconEntry(
        id: 'word-$index',
        subanen: 'subanen-$index',
        english: 'gloss-$index',
        filipino: '',
        phonetic: '',
      ),
    );
    const sentence = 'The first source word joins many words in this sentence.';

    await AiTranslationService.translate(
      query: sentence,
      direction: 'English → Subanen',
      apiKey: 'test-key',
      dictionaryContext: dictionaryContext,
      submittedBy: 'test-user',
      client: client,
    );

    expect(promptText, contains('<input_text>\n$sentence\n</input_text>'));
    expect(promptText, contains('Subanen: subanen-31'));
  });

  test('asks Gemini not to invent unsupported Subanen vocabulary', () async {
    late Map<String, dynamic> requestBody;
    final client = MockClient((request) async {
      requestBody = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {
                    'text': jsonEncode({
                      'subanen': 'gompia',
                      'filipino': 'mabuti',
                      'english': 'good',
                    }),
                  },
                ],
              },
            },
          ],
        }),
        200,
      );
    });

    await AiTranslationService.translate(
      query: 'good',
      direction: 'English → Subanen',
      apiKey: 'test-key',
      dictionaryContext: [
        LexiconEntry(
          id: 'dict-good',
          subanen: 'gompia',
          english: 'good',
          filipino: 'mabuti',
          phonetic: '',
          dialect: 'Central Subanen',
        ),
      ],
      submittedBy: 'test-user',
      client: client,
    );

    final instruction =
        ((requestBody['systemInstruction'] as Map<String, dynamic>)['parts']
                    as List<dynamic>)
                .first
            as Map<String, dynamic>;
    final prompt =
        (requestBody['contents'] as List<dynamic>).first
            as Map<String, dynamic>;
    final promptText =
        ((prompt['parts'] as List<dynamic>).first
                as Map<String, dynamic>)['text']
            as String;

    expect(
      instruction['text'],
      contains('Never present an inferred form as dictionary-verified'),
    );
    expect(
      instruction['text'],
      contains('never turn "good day" into "good evening"'),
    );
    expect(promptText, contains('Dialect: Central Subanen'));
    expect(promptText, contains('Subanen: gompia'));
  });

  test(
    'targets the selected variety without reusing Central references',
    () async {
      late Map<String, dynamic> requestBody;
      final client = MockClient((request) async {
        requestBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {
                      'text': jsonEncode({
                        'subanen': 'tentative text',
                        'english': 'hello',
                        'meaning': 'Tentative; no verified Northern reference.',
                      }),
                    },
                  ],
                },
              },
            ],
          }),
          200,
        );
      });

      final result = await AiTranslationService.translate(
        query: 'hello',
        direction: 'English → Subanen',
        dialect: SubanenVariety.northern,
        apiKey: 'test-key',
        dictionaryContext: [
          LexiconEntry(
            id: 'central-hello',
            subanen: 'central form',
            english: 'hello',
            filipino: '',
            phonetic: '',
            dialect: SubanenVariety.central,
          ),
        ],
        submittedBy: 'test-user',
        client: client,
      );

      final prompt =
          (requestBody['contents'] as List<dynamic>).first
              as Map<String, dynamic>;
      final promptText =
          ((prompt['parts'] as List<dynamic>).first
                  as Map<String, dynamic>)['text']
              as String;

      expect(promptText, contains('Target variety: Northern Subanen'));
      expect(promptText, contains('Do not substitute Central Subanen forms'));
      expect(promptText, isNot(contains('central form')));
      expect(result.subanen, 'tentative text');
      expect(result.dialect, SubanenVariety.northern);
    },
  );

  test(
    'sends a complete paragraph and the requested reverse direction',
    () async {
      const paragraph = 'Aku migangay sog balay.\nIlan mig kan.';
      late Map<String, dynamic> requestBody;
      final client = MockClient((request) async {
        requestBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {
                      'text': jsonEncode({
                        'subanen': paragraph,
                        'english': 'I went home.\nThey ate.',
                      }),
                    },
                  ],
                },
              },
            ],
          }),
          200,
        );
      });

      final result = await AiTranslationService.translate(
        query: paragraph,
        direction: 'Subanen → English',
        apiKey: 'test-key',
        dictionaryContext: const [],
        submittedBy: 'test-user',
        client: client,
      );

      final instruction =
          ((requestBody['systemInstruction'] as Map<String, dynamic>)['parts']
                      as List<dynamic>)
                  .first
              as Map<String, dynamic>;
      final prompt =
          (requestBody['contents'] as List<dynamic>).first
              as Map<String, dynamic>;
      final promptText =
          ((prompt['parts'] as List<dynamic>).first
                  as Map<String, dynamic>)['text']
              as String;

      expect(promptText, contains('Translation direction: Subanen → English'));
      expect(promptText, contains('<input_text>\n$paragraph\n</input_text>'));
      expect(
        instruction['text'],
        contains(
          'Translate the entire input, including a multi-sentence paragraph',
        ),
      );
      expect(result.english, 'I went home.\nThey ate.');
    },
  );

  test('rejects a response with no translation in the requested direction', () {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {
                    'text': jsonEncode({
                      'subanen': '',
                      'filipino': 'mabuti',
                      'english': 'good',
                    }),
                  },
                ],
              },
            },
          ],
        }),
        200,
      ),
    );

    expect(
      AiTranslationService.translate(
        query: 'something not in the dictionary',
        direction: 'English → Subanen',
        apiKey: 'test-key',
        dictionaryContext: const [],
        submittedBy: 'test-user',
        client: client,
      ),
      throwsA(
        isA<AiServiceException>().having(
          (error) => error.message,
          'message',
          contains('could not generate a translation'),
        ),
      ),
    );
  });
}
