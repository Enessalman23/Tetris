import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Debug and profile builds, and copies built for trying out with
/// `--dart-define=TEST_ADS=true`, use Google's public test units. Tapping your
/// own real ads can get the AdMob account suspended.
const bool kTestAds = !kReleaseMode || bool.fromEnvironment('TEST_ADS');

/// Ad unit numbers. The app id that goes with the real ones is in
/// `android/app/src/main/AndroidManifest.xml`.
const String kInterstitialUnit = kTestAds
    ? 'ca-app-pub-3940256099942544/1033173712'
    : 'ca-app-pub-1867985956294802/7871235513';
const String kRewardedUnit = kTestAds
    ? 'ca-app-pub-3940256099942544/5224354917'
    : 'ca-app-pub-1867985956294802/7084767452';

/// Decides when a full-screen ad may come between two games.
class AdPacer {
  AdPacer({this.every = 3, this.gap = const Duration(minutes: 2)});

  /// Finished games needed for one ad.
  final int every;

  /// Time that has to pass after any full-screen ad.
  final Duration gap;

  int _games = 0;
  DateTime? _last;

  void gameFinished() => _games++;

  bool due(DateTime now) =>
      _games >= every && (_last == null || now.difference(_last!) >= gap);

  void shown(DateTime now) {
    _games = 0;
    _last = now;
  }
}

/// What the game needs from an ad network. This one shows nothing, which is
/// what tests and unsupported platforms get.
class Ads {
  static Ads instance = Ads();

  final AdPacer pacer = AdPacer();

  Future<void> init() async {}

  /// Turns true when an ad that pays a reward has loaded; screens listen to
  /// it so their buttons light up without being reopened.
  final ValueNotifier<bool> loaded = ValueNotifier(false);

  bool get rewardedReady => loaded.value;

  /// Shows a rewarded ad. True when the reward was earned.
  Future<bool> showRewarded() async => false;

  /// Shows an ad between games, when one is due.
  Future<void> betweenGames() async {}

  /// Whether the player must be able to change their ad consent.
  bool get hasPrivacyOptions => false;

  Future<void> showPrivacyOptions() async {}
}

/// Google AdMob, with the consent form Google requires in Europe.
class AdMobAds extends Ads {
  RewardedAd? _rewarded;
  InterstitialAd? _interstitial;
  bool _privacyOptions = false;
  bool _started = false;

  @override
  Future<void> init() async {
    final asked = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () async {
        await ConsentForm.loadAndShowConsentFormIfRequired((error) {
          if (error != null) debugPrint('Consent form: ${error.message}');
        });
        asked.complete();
      },
      (error) {
        debugPrint('Consent info: ${error.message}');
        asked.complete();
      },
    );
    await asked.future;
    _privacyOptions = await ConsentInformation.instance
            .getPrivacyOptionsRequirementStatus() ==
        PrivacyOptionsRequirementStatus.required;
    await _start();
  }

  Future<void> _start() async {
    if (_started || !await ConsentInformation.instance.canRequestAds()) return;
    _started = true;
    await MobileAds.instance.initialize();
    _loadRewarded();
    _loadInterstitial();
  }

  void _loadRewarded() {
    unawaited(RewardedAd.load(
      adUnitId: kRewardedUnit,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewarded = ad;
          loaded.value = true;
        },
        onAdFailedToLoad: (error) {
          debugPrint('Rewarded ad: ${error.message}');
          Timer(const Duration(seconds: 30), _loadRewarded);
        },
      ),
    ));
  }

  void _loadInterstitial() {
    unawaited(InterstitialAd.load(
      adUnitId: kInterstitialUnit,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) => _interstitial = ad,
        onAdFailedToLoad: (error) {
          debugPrint('Interstitial ad: ${error.message}');
          Timer(const Duration(seconds: 60), _loadInterstitial);
        },
      ),
    ));
  }

  /// Full-screen ads bring the system bars back.
  void _hideBars() => unawaited(
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky));

  @override
  Future<bool> showRewarded() async {
    final ad = _rewarded;
    if (ad == null) return false;
    _rewarded = null;
    loaded.value = false;
    var earned = false;
    final closed = Completer<bool>();
    void done(Ad ad) {
      unawaited(ad.dispose());
      _hideBars();
      _loadRewarded();
      // Someone who just watched an ad is not shown another one right away.
      if (earned) pacer.shown(DateTime.now());
      if (!closed.isCompleted) closed.complete(earned);
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: done,
      onAdFailedToShowFullScreenContent: (ad, _) => done(ad),
    );
    await ad.show(onUserEarnedReward: (_, _) => earned = true);
    return closed.future;
  }

  @override
  Future<void> betweenGames() async {
    final ad = _interstitial;
    if (ad == null || !pacer.due(DateTime.now())) return;
    _interstitial = null;
    final closed = Completer<void>();
    void done(Ad ad) {
      unawaited(ad.dispose());
      _hideBars();
      _loadInterstitial();
      if (!closed.isCompleted) closed.complete();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: done,
      onAdFailedToShowFullScreenContent: (ad, _) => done(ad),
    );
    pacer.shown(DateTime.now());
    await ad.show();
    await closed.future;
  }

  @override
  bool get hasPrivacyOptions => _privacyOptions;

  @override
  Future<void> showPrivacyOptions() async {
    await ConsentForm.showPrivacyOptionsForm((error) {
      if (error != null) debugPrint('Privacy options: ${error.message}');
    });
    await _start();
  }
}
