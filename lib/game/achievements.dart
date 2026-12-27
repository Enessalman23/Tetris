/// What the achievements are judged on.
class Progress {
  const Progress({
    this.totalClears = 0,
    this.totalBombs = 0,
    this.combo = 0,
    this.classicBest = 0,
    this.timeBest = 0,
    this.dailyFinished = false,
    this.levelsWon = 0,
    this.stars = 0,
  });

  final int totalClears;
  final int totalBombs;

  /// Longest run of explosions in the current game.
  final int combo;
  final int classicBest;
  final int timeBest;
  final bool dailyFinished;
  final int levelsWon;
  final int stars;
}

class Achievement {
  const Achievement(this.id, this.name, this.description, this.target, this.of);

  final String id;
  final String name;
  final String description;

  /// Value of [of] at which it is earned.
  final int target;
  final int Function(Progress) of;

  bool earnedBy(Progress p) => of(p) >= target;
}

int _clears(Progress p) => p.totalClears;
int _bombs(Progress p) => p.totalBombs;
int _combo(Progress p) => p.combo;
int _classic(Progress p) => p.classicBest;
int _time(Progress p) => p.timeBest;
int _daily(Progress p) => p.dailyFinished ? 1 : 0;
int _levels(Progress p) => p.levelsWon;
int _stars(Progress p) => p.stars;

const List<Achievement> kAchievements = [
  Achievement('first', 'İlk Patlama', 'Bir sırayı patlat', 1, _clears),
  Achievement('clears', 'Patlama Ustası', '100 sıra patlat', 100, _clears),
  Achievement('combo3', 'Seri Başladı', '3 kombo yap', 3, _combo),
  Achievement('combo5', 'Durdurulamaz', '5 kombo yap', 5, _combo),
  Achievement('bombs', 'Bombacı', '10 bomba kullan', 10, _bombs),
  Achievement('classic', 'Kum Tüccarı', 'Klasikte 3000 puan', 3000, _classic),
  Achievement('sultan', 'Kum Sultanı', 'Klasikte 10000 puan', 10000, _classic),
  Achievement('quick', 'Hızlı Eller', 'Zamana karşı 800 puan', 800, _time),
  Achievement('daily', 'Günün Kumu', 'Bir günlük görev bitir', 1, _daily),
  Achievement('dunes', 'Kumulları Aştın', '10 seviye kazan', 10, _levels),
  Achievement('storm', 'Fırtınayı Dindirdin', '50 seviye kazan', 50, _levels),
  Achievement('master', 'Altın Çölün Efendisi', '60 seviye kazan', 60, _levels),
  Achievement('stars', 'Yıldız Avcısı', '75 yıldız topla', 75, _stars),
];
