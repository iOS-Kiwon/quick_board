import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:skulking/ads/score_reveal_ad.dart';
import 'package:skulking/l10n/app_localizations.dart';
import 'package:skulking/models/player_score.dart';
import 'package:skulking/notifiers/skulking_notifier.dart';
import 'package:skulking/screens/game_screen.dart';

class _FakeRevealAd implements ScoreRevealAd {
  _FakeRevealAd({
    this.isEnabled = true,
    this.outcome = ScoreRevealOutcome.rewarded,
    this.pending,
    this.throws = false,
  });

  @override
  final bool isEnabled;
  final ScoreRevealOutcome outcome;
  final Completer<ScoreRevealOutcome>? pending;
  final bool throws;
  int preloadCount = 0;
  int showCount = 0;

  @override
  void preload() => preloadCount++;

  @override
  Future<ScoreRevealOutcome> show() async {
    showCount++;
    if (throws) throw StateError('ad presentation failed');
    return pending?.future ?? Future.value(outcome);
  }
}

Future<ProviderContainer> _pumpGame(
  WidgetTester tester,
  ScoreRevealAd ad, {
  Size size = const Size(800, 1400),
}) async {
  final container = ProviderContainer(
    overrides: [scoreRevealAdProvider.overrideWithValue(ad)],
  );
  addTearDown(container.dispose);
  container.read(skulkingProvider.notifier)
    ..startGame(['A', 'B'])
    ..updateScore(
      0,
      1,
      const PlayerScore(predictedWins: 1, actualWins: 1, bonus: 0, round: 1),
    )
    ..updateScore(
      1,
      1,
      const PlayerScore(predictedWins: 0, actualWins: 0, bonus: 0, round: 1),
    );

  final router = GoRouter(
    initialLocation: '/game',
    routes: [
      GoRoute(path: '/', builder: (_, __) => const Text('setup')),
      GoRoute(path: '/game', builder: (_, __) => const GameScreen()),
      GoRoute(path: '/result', builder: (_, __) => const Text('result')),
    ],
  );
  addTearDown(router.dispose);
  await tester.binding.setSurfaceSize(size);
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
  testWidgets('광고 OFF면 합계를 보여주고 광고 없이 결과로 이동한다', (tester) async {
    final ad = _FakeRevealAd(isEnabled: false);
    await _pumpGame(tester, ad);
    expect(find.text('?'), findsNothing);
    expect(find.text('+20'), findsWidgets);
    expect(find.text('광고를 끝까지 보면 결과를 확인할 수 있어요'), findsNothing);
    await tester.tap(find.text('점수 계산하기'));
    await tester.pumpAndSettle();
    expect(find.text('result'), findsOneWidget);
    expect(ad.showCount, 0);
  });

  testWidgets('광고 ON이면 합계만 가리고 광고를 미리 불러온다', (tester) async {
    final ad = _FakeRevealAd();
    await _pumpGame(tester, ad);
    expect(find.text('?'), findsNWidgets(2));
    expect(find.text('+20'), findsWidgets);
    expect(find.text('점수 계산하기'), findsOneWidget);
    expect(find.text('광고를 끝까지 보면 결과를 확인할 수 있어요'), findsNothing);
    expect(ad.preloadCount, 1);
    expect(ad.showCount, 0);
  });

  testWidgets('광고 시청을 완료하면 결과로 이동한다', (tester) async {
    final ad = _FakeRevealAd();
    await _pumpGame(tester, ad);
    await tester.tap(find.text('점수 계산하기'));
    await tester.pumpAndSettle();
    expect(find.text('result'), findsOneWidget);
    expect(ad.showCount, 1);
  });

  testWidgets('광고를 불러오지 못해도 결과를 공개한다', (tester) async {
    await _pumpGame(
      tester,
      _FakeRevealAd(outcome: ScoreRevealOutcome.unavailable),
    );
    await tester.tap(find.text('점수 계산하기'));
    await tester.pumpAndSettle();
    expect(find.text('result'), findsOneWidget);
  });

  testWidgets('보상 전에 닫으면 입력값을 유지하고 안내한다', (tester) async {
    final container = await _pumpGame(
      tester,
      _FakeRevealAd(outcome: ScoreRevealOutcome.dismissed),
    );
    await tester.tap(find.text('점수 계산하기'));
    await tester.pumpAndSettle();
    expect(find.text('result'), findsNothing);
    expect(find.text('광고를 끝까지 보면 점수를 확인할 수 있어요'), findsOneWidget);
    expect(find.text('점수 계산하기'), findsOneWidget);
    expect(container.read(skulkingProvider).totalScore(0), 20);
  });

  testWidgets('광고 로딩 중에는 중복 표시를 막는다', (tester) async {
    final pending = Completer<ScoreRevealOutcome>();
    final ad = _FakeRevealAd(pending: pending);
    await _pumpGame(tester, ad);
    await tester.tap(find.text('점수 계산하기'));
    await tester.pump();
    expect(find.text('광고 불러오는 중...'), findsOneWidget);
    await tester.tap(find.text('광고 불러오는 중...'));
    await tester.pump();
    expect(ad.showCount, 1);
    pending.complete(ScoreRevealOutcome.rewarded);
    await tester.pumpAndSettle();
    expect(find.text('result'), findsOneWidget);
  });

  testWidgets('SDK 표시 예외가 발생해도 결과 공개를 막지 않는다', (tester) async {
    await _pumpGame(tester, _FakeRevealAd(throws: true));
    await tester.tap(find.text('점수 계산하기'));
    await tester.pumpAndSettle();
    expect(find.text('result'), findsOneWidget);
  });

  testWidgets('좁은 화면에서도 다음 라운드와 점수 계산 버튼이 넘치지 않는다', (tester) async {
    final container = await _pumpGame(
      tester,
      _FakeRevealAd(isEnabled: false),
      size: const Size(320, 640),
    );
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('다음 라운드 ▶'));
    await tester.tap(find.text('다음 라운드 ▶'));
    await tester.pumpAndSettle();
    expect(container.read(skulkingProvider).currentRound, 2);
    expect(tester.takeException(), isNull);
  });
}
