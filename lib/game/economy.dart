/// Coins, boosters, daily rewards and daily missions. Pure rules, no storage.
library;

/// Coins a new player starts with.
const int kStartCoins = 100;

/// Helpers that can be used in the middle of a game.
enum Booster {
  swap('DEĞİŞTİR', 'Eldeki bloğu atar, sıradakini getirir.', 30, 3),
  water('SU', 'Eldeki bloğu suya çevirir.', 50, 1),
  bomb('BOMBA', 'Eldeki bloğu bombaya çevirir.', 70, 2),
  rainbow('GÖKKUŞAĞI', 'Eldeki blok her renge uyar.', 90, 1);

  const Booster(this.label, this.description, this.price, this.gift);

  final String label;
  final String description;
  final int price;

  /// How many a new player gets for free.
  final int gift;
}

/// Login rewards for one week of playing every day; then it starts again.
const List<int> kDailyRewards = [50, 60, 80, 100, 120, 150, 250];

/// Coins for watching an ad from the shop, and how often a day.
const int kAdCoins = 60;
const int kAdsPerDay = 5;

/// Coins for winning a level: more for every star not earned before.
int levelCoins(int stars, int before) =>
    5 + 25 * (stars > before ? stars - before : 0);

/// Coins for a game that is judged by its score.
int scoreCoins(int score) => (score ~/ 40).clamp(0, 150);

/// What the daily missions count.
enum Tally { drops, clears, bombs, games, wins }

class Mission {
  const Mission(this.tally, this.target, this.reward, this.text);

  final Tally tally;
  final int target;
  final int reward;
  final String text;

  String get id => '${tally.name}_$target';
}

/// One row per kind of mission, so a day never asks the same thing twice.
const List<List<Mission>> _missionPool = [
  [
    Mission(Tally.drops, 60, 40, '60 blok bırak'),
    Mission(Tally.drops, 120, 70, '120 blok bırak'),
  ],
  [
    Mission(Tally.clears, 15, 50, '15 sıra patlat'),
    Mission(Tally.clears, 30, 100, '30 sıra patlat'),
  ],
  [
    Mission(Tally.games, 5, 40, '5 oyun bitir'),
    Mission(Tally.wins, 3, 80, '3 seviye kazan'),
    Mission(Tally.bombs, 4, 60, '4 bomba kullan'),
  ],
];

/// The three missions of [day] (yyyymmdd), the same all day long.
List<Mission> missionsOf(int day) => [
      for (var i = 0; i < _missionPool.length; i++)
        _missionPool[i][(day ~/ (i + 1) + day ~/ 100) % _missionPool[i].length],
    ];
