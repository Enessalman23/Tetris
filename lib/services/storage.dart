import 'package:shared_preferences/shared_preferences.dart';

import '../game/achievements.dart';
import '../game/economy.dart';
import '../game/levels.dart';
import '../game/session.dart';

/// Saved progress and settings.
class Storage {
  Storage(this._prefs);

  static Future<Storage> load() async =>
      Storage(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;

  int get bestScore => _prefs.getInt('best') ?? 0;

  Future<void> saveScore(int score) async {
    if (score > bestScore) await _prefs.setInt('best', score);
  }

  int get bestTimeScore => _prefs.getInt('best_time') ?? 0;

  Future<void> saveTimeScore(int score) async {
    if (score > bestTimeScore) await _prefs.setInt('best_time', score);
  }

  /// Best score of the daily puzzle of [day], or null when not played yet.
  int? dailyScore(int day) =>
      _prefs.getInt('daily_day') == day ? _prefs.getInt('daily_score') : null;

  Future<void> saveDaily(int day, int score) async {
    if (score <= (dailyScore(day) ?? -1)) return;
    await _prefs.setInt('daily_day', day);
    await _prefs.setInt('daily_score', score);
    await _prefs.setBool('daily_done', true);
  }

  int starsOf(int level) => _prefs.getInt('stars_$level') ?? 0;

  /// Keeps the best result of a level.
  Future<void> saveStars(int level, int stars) async {
    if (stars > starsOf(level)) await _prefs.setInt('stars_$level', stars);
  }

  bool isUnlocked(int level) => level <= 1 || starsOf(level - 1) > 0;

  int get totalStars =>
      kLevels.fold(0, (sum, level) => sum + starsOf(level.id));

  int get levelsWon => kLevels.where((level) => starsOf(level.id) > 0).length;

  bool get soundOn => _prefs.getBool('sound') ?? true;

  Future<void> setSound(bool value) => _prefs.setBool('sound', value);

  bool get musicOn => _prefs.getBool('music') ?? true;

  Future<void> setMusic(bool value) => _prefs.setBool('music', value);

  bool get vibrationOn => _prefs.getBool('vibration') ?? true;

  Future<void> setVibration(bool value) => _prefs.setBool('vibration', value);

  bool get notifyOn => _prefs.getBool('notify') ?? true;

  Future<void> setNotify(bool value) => _prefs.setBool('notify', value);

  /// Whether the player has already been asked about notifications.
  bool get askedNotify => _prefs.getBool('asked_notify') ?? false;

  Future<void> setAskedNotify() => _prefs.setBool('asked_notify', true);

  /// 'tr' or 'en' once chosen; null follows the phone.
  String? get language => _prefs.getString('language');

  Future<void> setLanguage(String code) => _prefs.setString('language', code);

  /// Bought once: no ads between games.
  bool get adsRemoved => _prefs.getBool('ads_removed') ?? false;

  Future<void> setAdsRemoved() => _prefs.setBool('ads_removed', true);

  bool get tutorialDone => _prefs.getBool('tutorial_done') ?? false;

  Future<void> setTutorialDone() => _prefs.setBool('tutorial_done', true);

  String get themeId => _prefs.getString('theme') ?? 'desert';

  Future<void> setTheme(String id) => _prefs.setString('theme', id);

  // Coins and what they buy.

  int get coins => _prefs.getInt('coins') ?? kStartCoins;

  Future<void> addCoins(int amount) => _prefs.setInt('coins', coins + amount);

  /// Pays [price], or does nothing and returns false when it is too much.
  bool spend(int price) {
    if (coins < price) return false;
    _prefs.setInt('coins', coins - price);
    return true;
  }

  int boosters(Booster booster) =>
      _prefs.getInt('booster_${booster.name}') ?? booster.gift;

  void _setBoosters(Booster booster, int count) =>
      _prefs.setInt('booster_${booster.name}', count);

  bool buyBooster(Booster booster) {
    if (!spend(booster.price)) return false;
    _setBoosters(booster, boosters(booster) + 1);
    return true;
  }

  void takeBooster(Booster booster) {
    final count = boosters(booster);
    if (count > 0) _setBoosters(booster, count - 1);
  }

  Set<String> get boughtThemes =>
      (_prefs.getStringList('themes') ?? const []).toSet();

  bool buyTheme(String id, int price) {
    if (boughtThemes.contains(id) || !spend(price)) return false;
    _prefs.setStringList('themes', [...boughtThemes, id]);
    return true;
  }

  // Daily login reward.

  static DateTime _dateOf(int day) =>
      DateTime.utc(day ~/ 10000, day ~/ 100 % 100, day % 100);

  bool rewardReady(int day) => (_prefs.getInt('reward_day') ?? 0) < day;

  /// Position in the week of the reward that can be claimed on [day].
  int rewardStep(int day) {
    final last = _prefs.getInt('reward_day');
    if (last == null) return 0;
    final streak = _prefs.getInt('reward_streak') ?? 0;
    final gap = _dateOf(day).difference(_dateOf(last)).inDays;
    if (gap == 0) return (streak - 1) % kDailyRewards.length;
    // A day without playing starts the week over.
    return gap == 1 ? streak % kDailyRewards.length : 0;
  }

  /// Pays today's reward and returns it, or 0 when already claimed.
  int claimReward(int day) {
    if (!rewardReady(day)) return 0;
    final step = rewardStep(day);
    _prefs.setInt('reward_day', day);
    _prefs.setInt('reward_streak', step + 1);
    addCoins(kDailyRewards[step]);
    return kDailyRewards[step];
  }

  // Daily missions.

  int tally(Tally kind, int day) => _prefs.getInt('tally_day') == day
      ? _prefs.getInt('tally_${kind.name}') ?? 0
      : 0;

  void addTally(Tally kind, int count, [int? day]) {
    if (count <= 0) return;
    final today = day ?? dayNumber(DateTime.now());
    if (_prefs.getInt('tally_day') != today) {
      _prefs.setInt('tally_day', today);
      for (final other in Tally.values) {
        _prefs.remove('tally_${other.name}');
      }
      _prefs.remove('tally_claimed');
    }
    _prefs.setInt('tally_${kind.name}', tally(kind, today) + count);
  }

  bool missionClaimed(Mission mission, int day) =>
      _prefs.getInt('tally_day') == day &&
      (_prefs.getStringList('tally_claimed') ?? const []).contains(mission.id);

  bool missionReady(Mission mission, int day) =>
      tally(mission.tally, day) >= mission.target &&
      !missionClaimed(mission, day);

  int claimMission(Mission mission, int day) {
    if (!missionReady(mission, day)) return 0;
    _prefs.setStringList('tally_claimed', [
      ...?_prefs.getStringList('tally_claimed'),
      mission.id,
    ]);
    addCoins(mission.reward);
    return mission.reward;
  }

  /// Whether a reward or a finished mission is waiting.
  bool hasGifts(int day) =>
      rewardReady(day) || missionsOf(day).any((m) => missionReady(m, day));

  // Rewarded ads for coins.

  int adsLeft(int day) =>
      kAdsPerDay -
      (_prefs.getInt('ad_day') == day ? _prefs.getInt('ad_count') ?? 0 : 0);

  void countAd(int day) {
    final used = kAdsPerDay - adsLeft(day);
    _prefs.setInt('ad_day', day);
    _prefs.setInt('ad_count', used + 1);
  }

  // Lifetime totals and achievements.

  int get totalClears => _prefs.getInt('total_clears') ?? 0;

  Future<void> addClears(int count) =>
      _prefs.setInt('total_clears', totalClears + count);

  int get totalBombs => _prefs.getInt('total_bombs') ?? 0;

  Future<void> addBombs(int count) =>
      _prefs.setInt('total_bombs', totalBombs + count);

  Set<String> get achievements =>
      (_prefs.getStringList('achievements') ?? const []).toSet();

  Progress progress({int combo = 0}) => Progress(
        totalClears: totalClears,
        totalBombs: totalBombs,
        combo: combo,
        classicBest: bestScore,
        timeBest: bestTimeScore,
        dailyFinished: _prefs.getBool('daily_done') ?? false,
        levelsWon: levelsWon,
        stars: totalStars,
      );

  /// Records every achievement that is earned now and returns the new ones.
  List<Achievement> claimAchievements({int combo = 0}) {
    final now = progress(combo: combo);
    final owned = achievements;
    final fresh = [
      for (final a in kAchievements)
        if (!owned.contains(a.id) && a.earnedBy(now)) a,
    ];
    if (fresh.isNotEmpty) {
      _prefs.setStringList(
        'achievements',
        [...owned, for (final a in fresh) a.id],
      );
    }
    return fresh;
  }
}
