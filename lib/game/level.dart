import 'pieces.dart';

/// What the player has to do to win a challenge level.
enum GoalType {
  /// Explode a number of wall-to-wall colour groups.
  clears,

  /// Reach a score.
  score,

  /// Destroy a number of grains of one colour.
  collect,

  /// Destroy every marked grain placed by the level.
  dig,
}

class LevelDef {
  const LevelDef({
    required this.id,
    required this.name,
    required this.goal,
    this.amount = 0,
    this.color = 0,
    this.colors = 4,
    this.mixed = false,
    this.pieces = 30,
    this.seconds = 0,
    this.layout = const [],
    this.hint,
    this.wind = 0,
    this.windFlips = 0,
    this.rise = 0,
  });

  final int id;
  final String name;
  final GoalType goal;

  /// Clears, score or grains needed, depending on [goal].
  final int amount;

  /// Colour index for [GoalType.collect].
  final int color;

  /// Number of sand colours in this level (4 or 5).
  final int colors;

  /// Whether two-colour pieces can appear.
  final bool mixed;

  /// How many pieces the player may drop.
  final int pieces;

  /// Time to aim before the piece drops by itself; 0 means no limit.
  final int seconds;

  /// Bottom-aligned rows of 10 blocks. `.` empty, `#` stone,
  /// `W` wood, `R B G Y P` sand, lower case = marked sand to destroy.
  final List<String> layout;

  final String? hint;

  /// Wind pushing the falling sand: -1 left, 1 right, 0 none.
  final int wind;

  /// The wind turns around every this many pieces; 0 = never.
  final int windFlips;

  /// The sand rises from below every this many pieces; 0 = never.
  final int rise;

  /// Special pieces join the campaign one at a time.
  List<Special> get specials => [
        if (id >= 6) Special.bomb,
        if (id >= 12) Special.water,
        if (id >= 18) Special.rainbow,
        if (id >= 41) Special.ice,
        if (id >= 46) Special.acid,
      ];

  /// The special this level introduces; it is dealt as the second piece.
  Special? get intro => switch (id) {
        6 => Special.bomb,
        12 => Special.water,
        18 => Special.rainbow,
        41 => Special.ice,
        46 => Special.acid,
        _ => null,
      };

  /// Stars earned for winning after using [used] pieces.
  int starsFor(int used) {
    if (used <= (pieces * 0.5).ceil()) return 3;
    if (used <= (pieces * 0.75).ceil()) return 2;
    return 1;
  }
}

const List<String> kColorNames = [
  '',
  'Kırmızı',
  'Mavi',
  'Yeşil',
  'Sarı',
  'Mor',
];

/// Layout letters, in colour index order.
const String kColorLetters = 'RBGYP';
