import 'dart:math';

import 'level.dart';
import 'pieces.dart';
import 'sand_world.dart';

const int kBoardWidth = 160;
const int kBoardHeight = 304;

/// Simulation steps per 1/60 s frame.
const int kSandSteps = 5;

/// How many coming pieces the player can see.
const int kPreviewCount = 3;

/// Rows above this line are the drop zone. Sand resting there ends the game.
const int kDangerRow = 64;

/// How long (in steps) a group flashes before it explodes.
const int kFlashSteps = 24;

/// A dig level is won when at most this many marked grains are left, so a
/// stray speck never blocks the player.
const int kDigTolerance = 48;

enum GameStatus { playing, won, lost }

/// Something classic mode unlocks when the score gets there.
class ClassicStage {
  const ClassicStage(this.score, this.message, {this.colors, this.special,
      this.mixed = false});
  final int score;
  final String message;
  final int? colors;
  final Special? special;
  final bool mixed;
}

const List<ClassicStage> kClassicStages = [
  ClassicStage(300, 'YENİ: BOMBA', special: Special.bomb),
  ClassicStage(700, 'YENİ: SU', special: Special.water),
  ClassicStage(1000, 'YENİ RENK: MOR', colors: 5),
  ClassicStage(1500, 'YENİ: GÖKKUŞAĞI', special: Special.rainbow),
  ClassicStage(2500, 'KARIŞIK BLOKLAR', mixed: true),
];

/// Side of a bomb, and how far its blast reaches, in grains.
const int kBombSize = 2 * kBlockSize;
const int kBombRadius = 44;

/// A bomb on its way down. It is solid until it hits something.
class FallingBomb {
  FallingBomb(this.x);
  final int x;
  int y = 0;
  double speed = 2;
}

/// The cheer for a run of [combo] explosions, or null for a single one.
String? praiseFor(int combo) => switch (combo) {
      < 2 => null,
      2 => 'GÜZEL!',
      3 => 'HARİKA!',
      4 => 'MUHTEŞEM!',
      5 => 'İNANILMAZ!',
      _ => 'EFSANE!',
    };

/// Things that happened during an update, consumed by sound and effects.
sealed class GameEvent {
  const GameEvent();
}

class DropEvent extends GameEvent {
  const DropEvent([this.color = 1]);

  /// Colour number of the piece that was let go.
  final int color;
}

class BombEvent extends GameEvent {
  const BombEvent(this.grains, this.x, this.y, this.points);
  final List<ClearedGrain> grains;

  /// Centre of the blast, in grains.
  final int x;
  final int y;
  final int points;
}

class MatchEvent extends GameEvent {
  const MatchEvent();
}

class ExplodeEvent extends GameEvent {
  const ExplodeEvent(this.grains, this.points, this.combo);
  final List<ClearedGrain> grains;
  final int points;
  final int combo;
}

class UnlockEvent extends GameEvent {
  const UnlockEvent(this.message);
  final String message;
}

class EndEvent extends GameEvent {
  const EndEvent(this.won);
  final bool won;
}

/// Rules of one game on top of [SandWorld]. Runs one fixed step per [tick].
class GameSession {
  GameSession({this.level, int? seed})
      : seed = seed ?? (level != null ? 7919 * level.id : 1),
        colorCount = level?.colors ?? 4 {
    world = SandWorld(kBoardWidth, kBoardHeight, seed: this.seed);
    specials = List.of(level?.specials ?? const []);
    _bag = _newBag(this.seed);
    _applyLayout();
    current = _bag.next();
    upcoming = [for (var i = 0; i < kPreviewCount; i++) _bag.next()];
    final intro = level?.intro;
    if (intro != null) upcoming[0] = Piece.special(intro);
    pieceX = (kBoardWidth - current.widthInGrains) ~/ 2;
    _resetAimTimer();
  }

  final LevelDef? level;
  final int seed;

  /// Number of colours in play; classic mode adds more as the score grows.
  int colorCount;

  /// Whether two-colour pieces are dealt.
  late bool mixed = level?.mixed ?? false;

  /// How many classic stages have been unlocked.
  int stage = 0;

  /// Special pieces that can be dealt.
  late List<Special> specials;

  /// A newly unlocked special, waiting to be dealt next.
  Special? _gift;

  /// The bomb currently falling, if any.
  FallingBomb? bomb;

  PieceBag _newBag(int bagSeed) =>
      PieceBag(bagSeed, colorCount, mixed: mixed, specials: specials);

  Piece _deal() {
    final gift = _gift;
    if (gift == null) return _bag.next();
    _gift = null;
    return Piece.special(gift);
  }

  late final SandWorld world;
  late PieceBag _bag;
  late Piece current;

  /// The next pieces in the order they will arrive.
  late List<Piece> upcoming;
  int pieceX = 0;

  GameStatus status = GameStatus.playing;
  int score = 0;
  int clears = 0;
  int collected = 0;
  int piecesUsed = 0;
  /// Explosions in a row. Chain reactions add to it, and so does every
  /// following piece that explodes something; a piece that does not, ends it.
  int combo = 0;
  int bestCombo = 0;
  bool _explodedSinceDrop = false;

  /// Steps left to aim before the piece drops by itself; 0 = no limit.
  int aimLeft = 0;

  /// Grains currently flashing, and the steps left before they explode.
  List<int> flashing = const [];
  int flashLeft = 0;

  bool _settled = true;
  int _sinceCheck = 0;
  final List<GameEvent> _events = [];

  bool get isSettled => _settled && flashing.isEmpty;

  int get piecesLeft =>
      level == null ? -1 : max(0, level!.pieces - piecesUsed);

  void _applyLayout() {
    final rows = level?.layout ?? const <String>[];
    for (var r = 0; r < rows.length; r++) {
      final top = kBoardHeight - (rows.length - r) * kBlockSize;
      for (var c = 0; c < rows[r].length; c++) {
        final ch = rows[r][c];
        if (ch == '.') continue;
        final stone = ch == '#';
        final color =
            stone ? kStone : kColorLetters.indexOf(ch.toUpperCase()) + 1;
        final marked = !stone && ch != ch.toUpperCase();
        for (var y = 0; y < kBlockSize; y++) {
          for (var x = 0; x < kBlockSize; x++) {
            world.put(c * kBlockSize + x, top + y, color, marked: marked);
          }
        }
      }
    }
    _settled = false;
  }

  void _resetAimTimer() {
    final secs = level?.seconds ?? max(4, 10 - score ~/ 3000);
    aimLeft = secs * 60;
  }

  /// Moves the aimed piece so its left edge is at [x] grains.
  void moveTo(int x) {
    if (status != GameStatus.playing) return;
    pieceX = x.clamp(0, kBoardWidth - current.widthInGrains);
  }

  void moveBy(int dx) => moveTo(pieceX + dx);

  /// True when the drop zone under the aimed piece is free.
  bool get canDrop {
    if (status != GameStatus.playing || flashing.isNotEmpty || bomb != null) {
      return false;
    }
    if (level != null && piecesLeft == 0) return false;
    for (final (bx, by) in current.blocks) {
      for (var y = 0; y < kBlockSize; y++) {
        for (var x = 0; x < kBlockSize; x++) {
          if (world.cellAt(pieceX + bx * kBlockSize + x, by * kBlockSize + y) !=
              kEmpty) {
            return false;
          }
        }
      }
    }
    return true;
  }

  /// Lets go of the aimed piece: sand breaks up at once, a bomb falls whole.
  bool drop() {
    if (!canDrop) return false;
    final color = current.color;
    if (current.isBomb) {
      bomb = FallingBomb(pieceX);
    } else {
      _pour(current);
    }
    piecesUsed++;
    _explodedSinceDrop = false;
    _settled = false;
    _events.add(DropEvent(color));

    current = upcoming.first;
    upcoming = [...upcoming.skip(1), _deal()];
    moveTo(pieceX);
    _resetAimTimer();
    return true;
  }

  void _pour(Piece piece) {
    for (final (n, (bx, by)) in piece.blocks.indexed) {
      for (var y = 0; y < kBlockSize; y++) {
        for (var x = 0; x < kBlockSize; x++) {
          // Each grain gets its own push, so the block breaks up into a
          // loose cloud and not into stripes.
          world.put(
            pieceX + bx * kBlockSize + x,
            by * kBlockSize + y,
            piece.colorOf(n),
            speed: 10 + ((x * 37 + y * 91 + x * y * 17) ^ piecesUsed) % 17,
          );
        }
      }
    }
  }

  bool _bombBlocked(FallingBomb b) {
    final below = b.y + kBombSize;
    if (below >= kBoardHeight) return true;
    for (var x = b.x; x < b.x + kBombSize; x++) {
      if (world.cellAt(x, below) != kEmpty) return true;
    }
    return false;
  }

  void _moveBomb() {
    final b = bomb!;
    b.speed = min(b.speed + 0.5, 12);
    for (var i = 0; i < b.speed; i++) {
      if (_bombBlocked(b)) {
        _detonate(b);
        return;
      }
      b.y++;
    }
  }

  void _detonate(FallingBomb b) {
    bomb = null;
    final x = b.x + kBombSize ~/ 2;
    final y = b.y + kBombSize ~/ 2;
    final grains = world.blast(x, y, kBombRadius);
    final points = grains.length ~/ 32;
    score += points;
    // A bomb keeps a run of explosions going without adding to it.
    if (grains.isNotEmpty) _explodedSinceDrop = true;
    _countCollected(grains);
    _events.add(BombEvent(grains, x, y, points));
    _afterDestroying();
  }

  void _countCollected(List<ClearedGrain> grains) {
    if (level?.goal != GoalType.collect) return;
    collected += grains.where((g) => g.color == level!.color).length;
  }

  void _afterDestroying() {
    if (level == null) _unlockStages();
    if (goalReached) _finish(true);
  }

  bool _dropQueued = false;

  /// What the player's release does: drop now, or right after the explosion
  /// that is playing, so the input is never lost.
  void requestDrop() {
    if (flashing.isNotEmpty || bomb != null) {
      _dropQueued = true;
    } else {
      drop();
    }
  }

  /// Advances the game by one 1/60 s step and returns what happened.
  List<GameEvent> tick() {
    if (status != GameStatus.playing) {
      // Let the remaining sand finish falling behind the end screen.
      for (var i = 0; i < kSandSteps; i++) {
        world.step();
      }
    } else if (flashing.isNotEmpty) {
      if (--flashLeft <= 0) _explode();
    } else {
      _simulate();
      _updateAim();
    }
    if (_dropQueued && flashing.isEmpty && bomb == null) {
      _dropQueued = false;
      drop();
    }
    final out = List<GameEvent>.of(_events);
    _events.clear();
    return out;
  }

  void _updateAim() {
    if (aimLeft <= 0 || flashing.isNotEmpty || bomb != null) return;
    if (level != null && piecesLeft == 0) return;
    aimLeft--;
    if (aimLeft == 0 && !drop()) aimLeft = 30;
  }

  void _simulate() {
    if (_settled) return;
    // Several sand steps per frame make the sand pour quickly.
    var moved = false;
    for (var i = 0; i < kSandSteps; i++) {
      if (world.step()) moved = true;
    }
    if (bomb != null) {
      _moveBomb();
      if (bomb == null) return;
      moved = true;
    }
    _settled = !moved;
    if (++_sinceCheck >= 4 || _settled) {
      _sinceCheck = 0;
      final spans = world.findSpans();
      if (spans.isNotEmpty) {
        flashing = spans;
        flashLeft = kFlashSteps;
        _events.add(const MatchEvent());
        return;
      }
    }
    if (_settled) {
      if (!_explodedSinceDrop) combo = 0;
      _checkEnd();
    }
  }

  void _explode() {
    final grains = world.explode(flashing);
    flashing = const [];
    _settled = false;
    combo++;
    _explodedSinceDrop = true;
    bestCombo = max(bestCombo, combo);
    clears++;
    final points = grains.length * combo ~/ 16;
    score += points;
    _countCollected(grains);
    _events.add(ExplodeEvent(grains, points, combo));
    _afterDestroying();
  }

  void _unlockStages() {
    while (stage < kClassicStages.length &&
        score >= kClassicStages[stage].score) {
      final next = kClassicStages[stage++];
      colorCount = next.colors ?? colorCount;
      mixed = mixed || next.mixed;
      final special = next.special;
      if (special != null) {
        specials = [...specials, special];
        _gift = special;
      }
      // Pieces already on show stay as they are.
      _bag = _newBag(seed + piecesUsed + stage);
      _events.add(UnlockEvent(next.message));
    }
  }

  bool get goalReached {
    final l = level;
    if (l == null) return false;
    return switch (l.goal) {
      GoalType.clears => clears >= l.amount,
      GoalType.score => score >= l.amount,
      GoalType.collect => collected >= l.amount,
      GoalType.dig => world.targetCount <= kDigTolerance,
    };
  }

  /// Progress towards the level goal as (done, needed).
  (int, int) get progress {
    final l = level!;
    return switch (l.goal) {
      GoalType.clears => (min(clears, l.amount), l.amount),
      GoalType.score => (min(score, l.amount), l.amount),
      GoalType.collect => (min(collected, l.amount), l.amount),
      GoalType.dig => (
          world.targetCount <= kDigTolerance
              ? _targetTotal
              : _targetTotal - world.targetCount,
          _targetTotal,
        ),
    };
  }

  late final int _targetTotal = () {
    var blocks = 0;
    for (final row in level?.layout ?? const <String>[]) {
      for (final ch in row.split('')) {
        if ('rbgyp'.contains(ch)) blocks++;
      }
    }
    return blocks * kBlockSize * kBlockSize;
  }();

  void _checkEnd() {
    if (world.topSandRow < kDangerRow) {
      _finish(false);
    } else if (level != null && piecesLeft == 0) {
      _finish(false);
    }
  }

  void _finish(bool won) {
    if (status != GameStatus.playing) return;
    status = won ? GameStatus.won : GameStatus.lost;
    _events.add(EndEvent(won));
  }

  /// Runs until the board is at rest and nothing is flashing (for tests/bot).
  List<GameEvent> runUntilSettled({int maxTicks = 3000}) {
    final events = <GameEvent>[..._events];
    _events.clear();
    for (var i = 0; i < maxTicks; i++) {
      if (status != GameStatus.playing || isSettled) break;
      if (flashing.isNotEmpty) {
        if (--flashLeft <= 0) _explode();
      } else {
        _simulate();
      }
      events.addAll(_events);
      _events.clear();
    }
    return events;
  }

  /// A detached copy used to try moves without touching this game.
  GameSession fork() {
    final copy = GameSession(level: level, seed: seed);
    copy.world.clearAll();
    copy.world.copyFrom(world);
    copy
      ..current = current
      ..upcoming = List.of(upcoming)
      ..pieceX = pieceX
      ..colorCount = colorCount
      ..mixed = mixed
      ..stage = stage
      ..specials = specials
      .._gift = _gift
      ..status = status
      ..score = score
      ..clears = clears
      ..collected = collected
      ..piecesUsed = piecesUsed
      ..combo = combo
      ..flashing = List.of(flashing)
      ..flashLeft = flashLeft
      .._settled = _settled
      .._explodedSinceDrop = _explodedSinceDrop;
    return copy;
  }
}
