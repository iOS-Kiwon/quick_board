import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:yacht/ads/score_reveal_ad.dart';
import 'package:yacht/l10n/app_localizations.dart';
import 'package:yacht/models/yacht_category.dart';
import 'package:yacht/notifiers/yacht_notifier.dart';
import 'package:yacht/screens/score_screen.dart';

class _FakeRevealAd implements ScoreRevealAd {
  _FakeRevealAd({required this.isEnabled, required this.outcome});

  @override
  final bool isEnabled;
  final ScoreRevealOutcome outcome;
  int preloadCount = 0;
  int showCount = 0;

  @override
  void preload() => preloadCount++;

  @override
  Future<ScoreRevealOutcome> show() async {
    showCount++;
    return outcome;
  }
}

Future<ProviderContainer> _pumpScoreScreen(
  WidgetTester tester,
  ScoreRevealAd ad,
) async {
  final container = ProviderContainer(
    overrides: [scoreRevealAdProvider.overrideWithValue(ad)],
  );
  addTearDown(container.dispose);
  container.read(yachtProvider.notifier)
    ..startGame(['A', 'B'])
    ..enterScore(0, YachtCategory.yacht, 50);

  final router = GoRouter(
    initialLocation: '/score',
    routes: [
      GoRoute(path: '/', builder: (_, __) => const Text('setup')),
      GoRoute(path: '/score', builder: (_, __) => const ScoreScreen()),
      GoRoute(path: '/result', builder: (_, __) => const Text('result')),
    ],
  );

  await tester.binding.setSurfaceSize(const Size(800, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        routerConfig: router,
        locale: const Locale('ko'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets('광고가 꺼져 있으면 바로 결과로 간다', (tester) async {
    final ad = _FakeRevealAd(
      isEnabled: false,
      outcome: ScoreRevealOutcome.rewarded,
    );
    await _pumpScoreScreen(tester, ad);

    expect(find.text('50'), findsOneWidget);
    expect(find.text('총점'), findsNothing);
    expect(find.text('?'), findsNothing);

    await tester.tap(find.text('점수 계산하기'));
    await tester.pumpAndSettle();

    expect(find.text('result'), findsOneWidget);
    expect(ad.showCount, 0);
    expect(find.text('광고를 끝까지 보면 결과를 확인할 수 있어요'), findsNothing);
  });

  testWidgets('광고가 켜져 있으면 총점을 가리고 화면에 들어올 때 광고를 미리 불러온다',
      (tester) async {
    final ad = _FakeRevealAd(
      isEnabled: true,
      outcome: ScoreRevealOutcome.rewarded,
    );
    await _pumpScoreScreen(tester, ad);

    expect(find.text('총점'), findsNothing);
    expect(find.text('?'), findsNothing);
    expect(find.text('점수 계산하기'), findsOneWidget);
    expect(find.text('광고를 끝까지 보면 결과를 확인할 수 있어요'), findsNothing);
    expect(ad.preloadCount, 1);
  });

  testWidgets('태블릿 점수 화면에서 새 점수 선택 UI로 저장해도 광고 공개 흐름이 유지된다',
      (tester) async {
    final ad = _FakeRevealAd(
      isEnabled: true,
      outcome: ScoreRevealOutcome.rewarded,
    );
    final container = await _pumpScoreScreen(tester, ad);

    await tester.tap(find.text('—').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('4점'));
    await tester.pumpAndSettle();

    expect(container.read(yachtProvider).scores[0]?[YachtCategory.aces], 4);
    expect(find.text('총점'), findsNothing);
    expect(ad.showCount, 0);

    await tester.tap(find.text('점수 계산하기'));
    await tester.pumpAndSettle();

    expect(find.text('result'), findsOneWidget);
    expect(ad.showCount, 1);
  });

  testWidgets('광고를 끝까지 보면 결과로 간다', (tester) async {
    final ad = _FakeRevealAd(
      isEnabled: true,
      outcome: ScoreRevealOutcome.rewarded,
    );
    await _pumpScoreScreen(tester, ad);

    await tester.tap(find.text('점수 계산하기'));
    await tester.pumpAndSettle();

    expect(find.text('result'), findsOneWidget);
    expect(ad.showCount, 1);
  });

  testWidgets('광고를 불러오지 못하면 결과 공개를 막지 않는다', (tester) async {
    final ad = _FakeRevealAd(
      isEnabled: true,
      outcome: ScoreRevealOutcome.unavailable,
    );
    await _pumpScoreScreen(tester, ad);

    await tester.tap(find.text('점수 계산하기'));
    await tester.pumpAndSettle();

    expect(find.text('result'), findsOneWidget);
  });

  testWidgets('광고를 중간에 닫으면 점수 화면에 남고 안내한다', (tester) async {
    final ad = _FakeRevealAd(
      isEnabled: true,
      outcome: ScoreRevealOutcome.dismissed,
    );
    await _pumpScoreScreen(tester, ad);

    await tester.tap(find.text('점수 계산하기'));
    await tester.pumpAndSettle();

    expect(find.text('result'), findsNothing);
    expect(find.text('광고를 끝까지 보면 점수를 확인할 수 있어요'), findsOneWidget);
    expect(find.text('점수 계산하기'), findsOneWidget);
  });
}
