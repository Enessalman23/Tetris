import 'dart:math';

import 'sand_world.dart';

/// Size of one block of a piece, in grains.
const int kBlockSize = 16;

/// The seven four-block shapes as (column, row) offsets for rotation 0.
const List<List<(int, int)>> _shapes = [
  [(0, 0), (1, 0), (2, 0), (3, 0)], // I
  [(0, 0), (1, 0), (0, 1), (1, 1)], // O
  [(0, 0), (1, 0), (2, 0), (1, 1)], // T
  [(1, 0), (2, 0), (0, 1), (1, 1)], // S
  [(0, 0), (1, 0), (1, 1), (2, 1)], // Z
  [(0, 0), (0, 1), (1, 1), (2, 1)], // J
  [(2, 0), (0, 1), (1, 1), (2, 1)], // L
];

int get shapeCount => _shapes.length;

/// Colour number of a bomb piece. Bombs never turn into grains.
const int kBomb = 8;

/// The pieces that do something besides being coloured sand.
enum Special {
  bomb(kBomb),
  water(kWater),
  rainbow(kRainbow),
  ice(kIce),
  acid(kAcid);

  const Special(this.color);
  final int color;
}

/// An immutable falling piece: a shape, the way it is turned and its colour.
/// The player cannot turn it; pieces arrive already turned.
class Piece {
  const Piece(this.shape, this.color, [this.rotation = 0, this.second = 0]);

  final int shape;
  final int color;
  final int rotation;

  /// Colour of the last two blocks of a mixed piece, or 0 for a plain one.
  final int second;

  bool get isMixed => second != 0;

  bool get isBomb => color == kBomb;

  bool get isIce => isFrozen(color);

  /// Which special this piece is, if any.
  Special? get special => isIce
      ? Special.ice
      : Special.values.where((s) => s.color == color).firstOrNull;

  /// A special piece. Bombs are always the square shape.
  factory Piece.special(
    Special special, [
    int shape = 1,
    int turn = 0,
    int frozen = 1,
  ]) =>
      switch (special) {
        Special.bomb => const Piece(1, kBomb),
        // Ice carries the colour it will thaw into.
        Special.ice => Piece(shape, kIce + frozen, turn),
        _ => Piece(shape, special.color, turn),
      };

  /// Colour of the block at [index] in [blocks].
  int colorOf(int index) => isMixed && index >= 2 ? second : color;

  /// Block offsets for the current rotation, normalised to start at (0, 0).
  List<(int, int)> get blocks {
    var cells = _shapes[shape];
    for (var r = 0; r < rotation; r++) {
      cells = [for (final (x, y) in cells) (-y, x)];
    }
    final minX = cells.map((c) => c.$1).reduce(min);
    final minY = cells.map((c) => c.$2).reduce(min);
    return [for (final (x, y) in cells) (x - minX, y - minY)];
  }

  int get widthInGrains =>
      (blocks.map((c) => c.$1).reduce(max) + 1) * kBlockSize;

  int get heightInGrains =>
      (blocks.map((c) => c.$2).reduce(max) + 1) * kBlockSize;
}

/// Deterministic piece sequence: the same seed gives the same game.
class PieceBag {
  PieceBag(
    int seed,
    this.colorCount, {
    this.mixed = false,
    this.specials = const [],
  }) : _rng = Random(seed);

  /// Share of special pieces once any are unlocked.
  static const double specialChance = 0.14;

  final List<Special> specials;

  /// Share of two-colour pieces once they are unlocked.
  static const double mixedChance = 0.4;

  final int colorCount;
  final bool mixed;
  final Random _rng;
  int _lastColor = 0;
  int _repeat = 0;

  Piece next() {
    // Without specials nothing extra is drawn, so those games keep their
    // sequences.
    if (specials.isNotEmpty && _rng.nextDouble() < specialChance) {
      final special = specials[_rng.nextInt(specials.length)];
      return Piece.special(
        special,
        _rng.nextInt(shapeCount),
        _rng.nextInt(4),
        special == Special.ice ? 1 + _rng.nextInt(colorCount) : 1,
      );
    }
    var color = 1 + _rng.nextInt(colorCount);
    // Never hand out the same colour three times in a row.
    if (color == _lastColor && _repeat >= 1) {
      color = 1 + (color % colorCount);
    }
    _repeat = color == _lastColor ? _repeat + 1 : 0;
    _lastColor = color;
    final shape = _rng.nextInt(shapeCount);
    final turn = _rng.nextInt(4);
    if (!mixed || _rng.nextDouble() >= mixedChance) return Piece(shape, color, turn);
    var second = 1 + _rng.nextInt(colorCount - 1);
    if (second >= color) second++;
    return Piece(shape, color, turn, second);
  }
}
