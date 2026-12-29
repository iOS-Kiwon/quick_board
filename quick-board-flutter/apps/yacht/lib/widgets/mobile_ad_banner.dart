import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../utils/tracking.dart';

/// AdMob 배너 위젯 (iOS/Android 전용)
/// main.dart에서 AdBannerWidget.mobileAdBuilder = () => const MobileAdBanner(); 로 등록
class MobileAdBanner extends StatefulWidget {
  const MobileAdBanner({super.key});

  @override
  State<MobileAdBanner> createState() => _MobileAdBannerState();
}

class _MobileAdBannerState extends State<MobileAdBanner> {
  BannerAd? _bannerAd;
  bool _isLoaded = false;

  static const bool _isRelease = bool.fromEnvironment('dart.vm.product');

  static String get _adUnitId {
    if (!_isRelease) {
      // 테스트 광고 ID (개발/디버그 빌드 전용)
      return Platform.isAndroid
          ? 'ca-app-pub-3940256099942544/6300978111'
          : 'ca-app-pub-3940256099942544/2934735716';
    }
    return Platform.isAndroid
        ? 'ca-app-pub-5980133283002959/6201932527'
        : 'ca-app-pub-5980133283002959/2905596050';
  }

  @override
  void initState() {
    super.initState();
    _loadAd();
  }

  Future<void> _loadAd() async {
    final authorized = await isTrackingAuthorized();
    if (!mounted) return;
    debugPrint(
      '[AdMob] 배너 로드 시작: unitId=$_adUnitId, release=$_isRelease, '
      'trackingAuthorized=$authorized',
    );
    _bannerAd = BannerAd(
      adUnitId: _adUnitId,
      request: AdRequest(nonPersonalizedAds: !authorized),
      size: AdSize.banner,
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!mounted) return;
          debugPrint(
            '[AdMob] 배너 로드 성공: '
            'adapter=${ad.responseInfo?.mediationAdapterClassName}, '
            'responseId=${ad.responseInfo?.responseId}',
          );
          setState(() => _isLoaded = true);
        },
        onAdImpression: (_) => debugPrint('[AdMob] 배너 노출 기록'),
        onPaidEvent: (_, valueMicros, precision, currencyCode) {
          debugPrint(
            '[AdMob] 배너 수익 콜백: valueMicros=$valueMicros, '
            'currency=$currencyCode, precision=${precision.name}',
          );
        },
        onAdFailedToLoad: (ad, error) {
          debugPrint(
            '[AdMob] 배너 로드 실패: code=${error.code}, domain=${error.domain}, '
            'message=${error.message}, responseInfo=${error.responseInfo}',
          );
          ad.dispose();
          if (mounted) setState(() => _bannerAd = null);
        },
      ),
    )..load();
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _bannerAd;
    if (ad == null || !_isLoaded) {
      return const SizedBox(height: 60);
    }
    return SizedBox(
      width: ad.size.width.toDouble(),
      height: ad.size.height.toDouble(),
      child: AdWidget(ad: ad),
    );
  }
}
