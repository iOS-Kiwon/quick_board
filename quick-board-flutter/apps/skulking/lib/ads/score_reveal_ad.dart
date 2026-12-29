import 'package:flutter_riverpod/flutter_riverpod.dart';

enum ScoreRevealOutcome {
  rewarded,

  /// 광고를 끝까지 보지 않고 닫음
  dismissed,

  /// 광고를 불러오지 못했거나 띄우지 못함. 점수 공개를 막지 않음
  unavailable,
}

/// 최종 점수를 보여주기 전에 띄우는 리워드 광고
abstract interface class ScoreRevealAd {
  /// 꺼져 있으면 광고 없이 바로 점수 공개, 진행 중 총점도 가리지 않음
  bool get isEnabled;

  void preload();

  Future<ScoreRevealOutcome> show();
}

class DisabledScoreRevealAd implements ScoreRevealAd {
  const DisabledScoreRevealAd();

  @override
  bool get isEnabled => false;

  @override
  void preload() {}

  @override
  Future<ScoreRevealOutcome> show() async => ScoreRevealOutcome.unavailable;
}

final scoreRevealAdProvider = Provider<ScoreRevealAd>(
  (ref) => const DisabledScoreRevealAd(),
);
