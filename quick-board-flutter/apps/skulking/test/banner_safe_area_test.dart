import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quick_board_core/quick_board_core.dart';
import 'package:skulking/main.dart';
import 'package:skulking/screens/setup_screen.dart';

const bannerKey = ValueKey('test-banner');

void main() {
  Future<void> pumpApp(
    WidgetTester tester, {
    bool ads = true,
    Size size = const Size(390, 844),
    FakeViewPadding padding = const FakeViewPadding(top: 47, bottom: 34),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = padding;
    tester.view.viewPadding = padding;
    final originalBuilder = AdBannerWidget.mobileAdBuilder;
    AdBannerWidget.mobileAdBuilder = ads
        ? () => const SizedBox(key: bannerKey, width: 320, height: 50)
        : null;
    addTearDown(() {
      tester.view.resetDevicePixelRatio();
      tester.view.resetPhysicalSize();
      tester.view.resetPadding();
      tester.view.resetViewPadding();
      AdBannerWidget.mobileAdBuilder = originalBuilder;
    });
    await tester.pumpWidget(const ProviderScope(child: SkulkingApp()));
    await tester.pumpAndSettle();
  }

  testWidgets('배너 전체가 상태바 47pt 아래에 표시된다', (tester) async {
    await pumpApp(tester);
    expect(tester.getTopLeft(find.byKey(bannerKey)).dy, 47);
    expect(tester.getSize(find.byKey(bannerKey)).height, 50);
    expect(tester.getTopLeft(find.byType(SetupScreen)).dy, 102);
  });

  testWidgets('Dynamic Island 59pt 여백도 보호한다', (tester) async {
    await pumpApp(tester, padding: const FakeViewPadding(top: 59, bottom: 34));
    expect(tester.getTopLeft(find.byKey(bannerKey)).dy, 59);
  });

  testWidgets('가로 모드 배너 영역은 좌우 노치를 피한다', (tester) async {
    await pumpApp(
      tester,
      size: const Size(844, 390),
      padding: const FakeViewPadding(left: 47, right: 47, bottom: 21),
    );
    final rect = tester.getRect(find.byType(AdBannerWidget));
    expect(rect.left, 47);
    expect(rect.right, 797);
  });

  testWidgets('광고 OFF에서도 상태바 여백은 유지된다', (tester) async {
    await pumpApp(tester, ads: false);
    expect(find.byKey(bannerKey), findsNothing);
    expect(tester.getTopLeft(find.byType(SetupScreen)).dy, 47);
  });
}
