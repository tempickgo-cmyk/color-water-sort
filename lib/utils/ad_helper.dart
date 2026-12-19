import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

class AdHelper {
  /// false 면 광고 SDK 를 부르지 않음 (위젯 테스트, 스토어 스크린샷 빌드용: 보상은 바로 지급)
  static bool enabled = true;

  /// 광고 단위 ID. 빌드할 때 --dart-define=ADMOB_BANNER_ID=... 처럼 넘기면 실제 ID를 씀.
  /// 넘기지 않으면 구글 공식 테스트 ID (비공개 테스트까지는 테스트 ID로 충분, 프로덕션 출시 전 실제 ID로 빌드)
  static const _banner = String.fromEnvironment('ADMOB_BANNER_ID', defaultValue: 'ca-app-pub-3940256099942544/6300978111');
  static const _interstitial =
      String.fromEnvironment('ADMOB_INTERSTITIAL_ID', defaultValue: 'ca-app-pub-3940256099942544/1033173712');
  static const _rewarded = String.fromEnvironment('ADMOB_REWARDED_ID', defaultValue: 'ca-app-pub-3940256099942544/5224354917');

  static String get bannerAdUnitId => Platform.isAndroid ? _banner : 'ca-app-pub-3940256099942544/2934735716';
  static String get interstitialAdUnitId => Platform.isAndroid ? _interstitial : 'ca-app-pub-3940256099942544/4411468910';
  static String get rewardedAdUnitId => Platform.isAndroid ? _rewarded : 'ca-app-pub-3940256099942544/1712485313';

  /// 광고 동의(유럽·영국 등) 확인이 끝나 광고를 요청해도 되는지
  static bool canRequest = false;

  /// 설정 창에 '개인정보 보호 옵션' 줄을 보여야 하는지 (동의를 받은 지역에서만 true)
  static bool privacyOptionsRequired = false;
  static bool _sdkStarted = false;

  /// 앱 시작 때 한 번: 구글 동의 도구(UMP)로 필요한 지역에서만 동의 창을 띄운 뒤 광고 SDK 시작.
  /// 동의 창 문구와 대상 지역은 AdMob 콘솔의 '개인정보 보호 및 메시지'에서 정함.
  static Future<void> initWithConsent() async {
    if (!enabled) return;
    Future<void> afterConsent() async {
      try {
        privacyOptionsRequired = await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() ==
            PrivacyOptionsRequirementStatus.required;
        if (await ConsentInformation.instance.canRequestAds()) _startSdk();
      } catch (_) {}
    }

    try {
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () {
          // 예전에 이미 동의했다면 창을 기다리지 않고 바로 시작
          afterConsent();
          ConsentForm.loadAndShowConsentFormIfRequired((_) => afterConsent());
        },
        (_) => afterConsent(),
      );
    } catch (_) {
      afterConsent();
    }
  }

  static void _startSdk() {
    if (_sdkStarted) return;
    _sdkStarted = true;
    canRequest = true;
    MobileAds.instance.initialize().catchError((_) => InitializationStatus({})).then((_) {
      loadInterstitial();
      loadRewarded();
    });
  }

  /// 설정 창의 '개인정보 보호 옵션'에서 동의를 바꿀 때
  static void showPrivacyOptions() {
    try {
      ConsentForm.showPrivacyOptionsForm((_) async {
        if (await ConsentInformation.instance.canRequestAds()) _startSdk();
      });
    } catch (_) {}
  }

  static InterstitialAd? _interstitialAd;
  static RewardedAd? _rewardedAd;
  static bool _rewardedLoading = false;

  static void loadInterstitial() {
    if (!enabled || !canRequest || _interstitialAd != null) return;
    InterstitialAd.load(
      adUnitId: interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) => _interstitialAd = ad,
        onAdFailedToLoad: (_) => _interstitialAd = null,
      ),
    );
  }

  static void showInterstitial({VoidCallback? onClosed}) {
    final ad = _interstitialAd;
    if (!enabled || ad == null) {
      loadInterstitial();
      onClosed?.call();
      return;
    }
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        loadInterstitial();
        onClosed?.call();
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        loadInterstitial();
        onClosed?.call();
      },
    );
    ad.show();
    _interstitialAd = null;
  }

  static void loadRewarded() {
    if (!enabled || !canRequest || _rewardedAd != null || _rewardedLoading) return;
    _rewardedLoading = true;
    RewardedAd.load(
      adUnitId: rewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewardedAd = ad;
          _rewardedLoading = false;
        },
        onAdFailedToLoad: (_) {
          _rewardedAd = null;
          _rewardedLoading = false;
        },
      ),
    );
  }

  /// 보상형 광고. 끝까지 보면 [onRewardEarned].
  /// 광고가 아직 준비되지 않았으면 보상 없이 안내만 하고 다시 불러옴.
  static void showRewarded(
    BuildContext context, {
    required VoidCallback onRewardEarned,
    VoidCallback? onClosed,
  }) {
    if (!enabled) {
      onRewardEarned();
      onClosed?.call();
      return;
    }
    final ad = _rewardedAd;
    if (ad == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('광고를 불러오는 중이에요. 잠시 후 다시 눌러 주세요.')));
      loadRewarded();
      return;
    }
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        loadRewarded();
        onClosed?.call();
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        loadRewarded();
        onClosed?.call();
      },
    );
    _rewardedAd = null;
    ad.show(onUserEarnedReward: (_, __) => onRewardEarned());
  }
}
