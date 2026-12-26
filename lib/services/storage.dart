import 'package:shared_preferences/shared_preferences.dart';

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

  int starsOf(int level) => _prefs.getInt('stars_$level') ?? 0;

  /// Keeps the best result of a level.
  Future<void> saveStars(int level, int stars) async {
    if (stars > starsOf(level)) await _prefs.setInt('stars_$level', stars);
  }

  bool isUnlocked(int level) => level <= 1 || starsOf(level - 1) > 0;

  bool get soundOn => _prefs.getBool('sound') ?? true;

  Future<void> setSound(bool value) => _prefs.setBool('sound', value);
}
