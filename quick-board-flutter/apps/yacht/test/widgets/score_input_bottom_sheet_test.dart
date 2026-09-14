import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yacht/l10n/app_localizations.dart';
import 'package:yacht/models/yacht_category.dart';
import 'package:yacht/models/yacht_state.dart';
import 'package:yacht/widgets/score_sheet_table.dart';
import 'package:yacht/widgets/score_input_bottom_sheet.dart';

void main() {
  Future<void> pumpScoreSheet(
    WidgetTester tester,
    YachtCategory category,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ScoreInputBottomSheet(
            category: category,
            categoryName: 'Test category',
            currentScore: null,
            onConfirm: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('upper category sheet shows only valid score buttons', (
    tester,
  ) async {
    await pumpScoreSheet(tester, YachtCategory.aces);

    for (final score in [0, 1, 2, 3, 4, 5]) {
      expect(find.text('$score pts'), findsOneWidget);
    }
    expect(find.text('Max 5 pts'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(ElevatedButton), findsOneWidget);
  });

  testWidgets('selecting an upper score saves immediately', (tester) async {
    final selectedScores = <int>[];

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ScoreInputBottomSheet(
            category: YachtCategory.aces,
            categoryName: 'Test category',
            currentScore: null,
            onConfirm: selectedScores.add,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('4 pts'));
    expect(selectedScores, equals([4]));
  });

  testWidgets('choice sheet keeps the maximum hint and free input', (
    tester,
  ) async {
    await pumpScoreSheet(tester, YachtCategory.choice);

    expect(find.text('Max 30 pts'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('full house sheet keeps the maximum hint and free input', (
    tester,
  ) async {
    await pumpScoreSheet(tester, YachtCategory.fullHouse);

    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Max 28 pts'), findsOneWidget);
    expect(find.byType(ElevatedButton), findsNWidgets(2));
  });

  testWidgets('poker sheet shows score options without free input', (
    tester,
  ) async {
    await pumpScoreSheet(tester, YachtCategory.poker);

    expect(find.byType(TextField), findsNothing);
    expect(find.text('Max 24 pts'), findsNothing);
    expect(find.text('0 pts'), findsOneWidget);
    expect(find.text('5 Poker'), findsOneWidget);
  });

  testWidgets('score table hides the running total during the game', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ScoreSheetTable(
            state: const YachtState(players: ['Alice'], scores: {}),
            onCategoryTap: (_, __) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Total'), findsNothing);
    expect(find.text('Subtotal'), findsOneWidget);
  });
}
