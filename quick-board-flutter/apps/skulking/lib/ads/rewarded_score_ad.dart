import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../utils/tracking.dart';
import 'score_reveal_ad.dart';

class RewardedScoreAd implements ScoreRevealAd {
  RewardedScoreAd();

  static const bool _isRelease = bool.fromEnvironment('dart.vm.product');

  // 플랫폼별 출시용 리워드 광고 ID. debug/profile에서는 Google 테스트 광고를 쓴다.
  static const String _releaseUnitIdAndroid =
      'ca-app-pub-5980133283002959/5400521822';
  static const String _releaseUnitIdIos =
      'ca-app-pub-5980133283002959/9890643205';

  static const Duration _loadWaitOnTap = Duration(seconds: 5);

  RewardedAd? _ad;
  Completer<void>? _loading;

  static String get _unitId {
    if (!_isRelease) {
      return Platform.isAndroid
          ? 'ca-app-pub-3940256099942544/5224354917'
          : 'ca-app-pub-3940256099942544/1712485313';
    }
    return Platform.isAndroid ? _releaseUnitIdAndroid : _releaseUnitIdIos;
  }

  @override
  bool get isEnabled => _unitId.isNotEmpty;

  @override
  void preload() {
    if (!isEnabled || _ad != null || _loading != null) return;
    _loading = Completer<void>();
    _load();
  }

  Future<void> _load() async {
    final authorized = await isTrackingAuthorized();
    debugPrint(
      '[AdMob] 리워드 로드 시작: unitId=$_unitId, release=$_isRelease, '
      'trackingAuthorized=$authorized',
    );
    await RewardedAd.load(
      adUnitId: _unitId,
      request: AdRequest(nonPersonalizedAds: !authorized),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          debugPrint(
            '[AdMob] 리워드 로드 성공: '
            'adapter=${ad.responseInfo?.mediationAdapterClassName}, '
            'responseId=${ad.responseInfo?.responseId}',
          );
          _ad = ad;
          _finishLoading();
        },
        onAdFailedToLoad: (error) {
          debugPrint(
            '[AdMob] 리워드 로드 실패: code=${error.code}, domain=${error.domain}, '
            'message=${error.message}, responseInfo=${error.responseInfo}',
          );
          _finishLoading();
        },
      ),
    );
  }

  void _finishLoading() {
    final loading = _loading;
    _loading = null;
    if (loading != null && !loading.isCompleted) loading.complete();
  }

  @override
  Future<ScoreRevealOutcome> show() async {
    if (!isEnabled) return ScoreRevealOutcome.unavailable;

    preload();
    final loading = _loading;
    if (_ad == null && loading != null) {
      await loading.future.timeout(_loadWaitOnTap, onTimeout: () {});
    }

    final ad = _ad;
    if (ad == null) return ScoreRevealOutcome.unavailable;
    _ad = null;

    final outcome = Completer<ScoreRevealOutcome>();
    var earned = false;

    void finish(ScoreRevealOutcome value) {
      if (!outcome.isCompleted) outcome.complete(value);
      preload();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (_) {
        debugPrint(
          '[AdMob] 리워드 전체 화면 표시: responseId=${ad.responseInfo?.responseId}',
        );
      },
      onAdImpression: (_) => debugPrint('[AdMob] 리워드 노출 기록'),
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        finish(
          earned ? ScoreRevealOutcome.rewarded : ScoreRevealOutcome.dismissed,
        );
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint(
          '[AdMob] 리워드 표시 실패: code=${error.code}, message=${error.message}',
        );
        ad.dispose();
        finish(ScoreRevealOutcome.unavailable);
      },
    );

    await ad.show(
      onUserEarnedReward: (_, reward) {
        debugPrint('[AdMob] 리워드 지급: ${reward.amount} ${reward.type}');
        earned = true;
      },
    );
    return outcome.future;
  }
}
