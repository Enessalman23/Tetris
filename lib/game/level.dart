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
  });

  final int id;
  final String name;
  final GoalType goal;

  /// Clears, score or grains needed, depending on [goal].
  final int amount;

  /// Colour index for [GoalType.collect].
  final int color;

  /// Number of sand colours in this level (4 to 7).
  final int colors;

  /// Whether two-colour pieces can appear.
  final bool mixed;

  /// How many pieces the player may drop.
  final int pieces;

  /// Time to aim before the piece drops by itself; 0 means no limit.
  final int seconds;

  /// Bottom-aligned rows of 10 blocks. `.` empty, `#` stone,
  /// `R B G Y P W O` sand, lower case = marked sand that must be destroyed.
  final List<String> layout;

  final String? hint;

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
  'Beyaz',
  'Turuncu',
];

/// Layout letters, in colour index order.
const String kColorLetters = 'RBGYPWO';
