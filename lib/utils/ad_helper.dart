import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

class AdHelper {
  /// false 면 광고 SDK 를 부르지 않음 (위젯 테스트용: 보상은 바로 지급)
  static bool enabled = true;

  // 구글 공식 테스트 ID (스토어 출시 전 본인 AdMob ID로 교체)
  static String get bannerAdUnitId =>
      Platform.isAndroid ? 'ca-app-pub-3940256099942544/6300978111' : 'ca-app-pub-3940256099942544/2934735716';

  static String get interstitialAdUnitId =>
      Platform.isAndroid ? 'ca-app-pub-3940256099942544/1033173712' : 'ca-app-pub-3940256099942544/4411468910';

  static String get rewardedAdUnitId =>
      Platform.isAndroid ? 'ca-app-pub-3940256099942544/5224354917' : 'ca-app-pub-3940256099942544/1712485313';

  static InterstitialAd? _interstitialAd;
  static RewardedAd? _rewardedAd;
  static bool _rewardedLoading = false;

  static void loadInterstitial() {
    if (!enabled || _interstitialAd != null) return;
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
    if (!enabled || _rewardedAd != null || _rewardedLoading) return;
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
