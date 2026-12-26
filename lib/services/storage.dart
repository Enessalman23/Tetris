import 'package:shared_preferences/shared_preferences.dart';

import '../game/achievements.dart';
import '../game/levels.dart';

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

  String get themeId => _prefs.getString('theme') ?? 'desert';

  Future<void> setTheme(String id) => _prefs.setString('theme', id);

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
