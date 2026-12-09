import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:subanen_translator/models/subanen_variety.dart';
import 'package:subanen_translator/screens/learner/translate_screen.dart';
import 'package:subanen_translator/state/app_state.dart';

void main() {
  test('matches the exact app greeting before calling AI', () async {
    final appState = AppState();

    final result = await appState.searchWithAi('Good day');

    expect(result?.subanen, 'Gompia gendaw');
    expect(result?.english, 'Good day / Good morning');
    expect(result?.isAiSuggestion, isFalse);
    appState.dispose();
  });

  testWidgets('selecting a Subanen variety updates the translation target', (
    tester,
  ) async {
    final appState = AppState();
    await tester.pumpWidget(
      MaterialApp(home: TranslateScreen(appState: appState)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Subanen variety'), findsOneWidget);
    expect(appState.selectedSubanenVariety, SubanenVariety.central);

    await tester.enterText(find.byType(TextField), 'hello');
    await tester.pump();
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text(SubanenVariety.northern).last);
    await tester.pumpAndSettle();

    expect(appState.selectedSubanenVariety, SubanenVariety.northern);
    expect(
      find.text(
        'No verified dictionary match for Northern Subanen. Tap "Ask AI" for a best-effort translation.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    appState.dispose();
  });
}
