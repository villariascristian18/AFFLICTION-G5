import 'package:flutter_test/flutter_test.dart';
import 'package:subanen_translator/data/tagalog_bridge.dart';
import 'package:subanen_translator/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Dictionary search finds verified sample entry and prevents exact duplicates', () async {
    final appState = AppState(
      communityEntrySaver: (_, {audioBytes}) async {},
    );

    final match = appState.findVerifiedEntry('Good day');
    expect(match, isNotNull);
    expect(match!.subanen, 'Gompia gendaw');

    final duplicate = await appState.submitContribution(
      subanen: 'Gompia gendaw',
      filipino: 'Magandang araw',
      english: 'Good day / Good morning',
      consentGiven: true,
    );
    expect(duplicate, isFalse);
    expect(
      appState.toastStack.first,
      contains('already exists'),
    );
    appState.dispose();
  });

  test('Tagalog bridge expands Filipino terms to English glosses', () {
    final glosses = TagalogBridge.expandToEnglish('bahay');
    expect(glosses, isNotEmpty);
    expect(glosses.any((g) => g.contains('house') || g.contains('home')), isTrue);
  });
}
