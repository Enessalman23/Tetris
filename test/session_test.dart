import 'package:flutter_test/flutter_test.dart';
import 'package:kum_seli/game/level.dart';
import 'package:kum_seli/game/pieces.dart';
import 'package:kum_seli/game/sand_world.dart';
import 'package:kum_seli/game/session.dart';

const _oneRow = LevelDef(
  id: 1,
  name: 't',
  goal: GoalType.clears,
  amount: 1,
  pieces: 5,
  layout: ['RRRRRR....'],
);

void main() {
  test('every rotation of every shape keeps four blocks', () {
    for (var s = 0; s < shapeCount; s++) {
      var piece = Piece(s, 1);
      for (var r = 0; r < 4; r++) {
        expect(piece.blocks.toSet().length, 4);
        expect(piece.blocks.every((b) => b.$1 >= 0 && b.$2 >= 0), isTrue);
        piece = piece.rotated();
      }
    }
  });

  test('dropping turns the block into sand grains at once', () {
    final game = GameSession(seed: 3);
    expect(game.drop(), isTrue);
    expect(game.world.grainCount, 4 * kBlockSize * kBlockSize);
    expect(game.piecesUsed, 1);
  });

  test('the piece cannot leave the board, even after rotating', () {
    final game = GameSession(seed: 3)
      ..current = const Piece(0, 1) // I
      ..moveTo(999);
    expect(game.pieceX, kBoardWidth - 32);
    game
      ..rotate()
      ..moveTo(999)
      ..rotate();
    expect(game.pieceX + game.current.widthInGrains,
        lessThanOrEqualTo(kBoardWidth));
    game.moveTo(-50);
    expect(game.pieceX, 0);
  });

  test('completing a colour row explodes it and wins the level', () {
    final game = GameSession(level: _oneRow)..runUntilSettled();
    game
      ..current = const Piece(0, 1) // red I over the gap
      ..moveTo(48);
    expect(game.drop(), isTrue);
    final events = game.runUntilSettled();
    expect(events.whereType<MatchEvent>(), hasLength(1));
    expect(events.whereType<ExplodeEvent>(), hasLength(1));
    expect(game.status, GameStatus.won);
    expect(game.score, greaterThan(0));
  });

  test('a matching group flashes before it explodes', () {
    final game = GameSession(level: _oneRow)..runUntilSettled();
    game
      ..current = const Piece(0, 1)
      ..moveTo(48)
      ..drop();
    var ticks = 0;
    while (game.flashing.isEmpty && ticks++ < 500) {
      game.tick();
    }
    expect(game.flashing, isNotEmpty);
    expect(game.canDrop, isFalse);
    final before = game.world.grainCount;
    for (var i = 0; i < kFlashSteps - 1; i++) {
      game.tick();
    }
    expect(game.world.grainCount, before);
    game.tick();
    expect(game.world.grainCount, lessThan(before));
  });

  test('a release during an explosion drops right after it', () {
    final game = GameSession(seed: 4);
    for (var x = 0; x < kBoardWidth; x++) {
      game.world.put(x, kBoardHeight - 1, 1);
    }
    game.drop(); // starts the simulation, which finds the red row
    while (game.flashing.isEmpty) {
      game.tick();
    }
    game.requestDrop();
    expect(game.piecesUsed, 1);
    while (game.flashing.isNotEmpty) {
      game.tick();
    }
    expect(game.piecesUsed, 2);
  });

  test('sand above the danger line ends the game', () {
    final game = GameSession(seed: 5);
    // Fill the play area with upright stripes, which can never span the board.
    for (var y = kDangerRow; y < kBoardHeight; y++) {
      for (var x = 0; x < kBoardWidth; x++) {
        game.world.put(x, y, 1 + (x ~/ kBlockSize) % 2);
      }
    }
    game
      ..current = const Piece(1, 3)
      ..moveTo(32);
    expect(game.drop(), isTrue);
    final events = game.runUntilSettled();
    expect(game.status, GameStatus.lost);
    expect(events.whereType<EndEvent>().single.won, isFalse);
    expect(game.drop(), isFalse);
  });

  test('running out of pieces loses the level', () {
    const level = LevelDef(
      id: 99,
      name: 't',
      goal: GoalType.clears,
      amount: 5,
      pieces: 1,
    );
    final game = GameSession(level: level)..runUntilSettled();
    game.drop();
    game.runUntilSettled();
    expect(game.status, GameStatus.lost);
    expect(game.drop(), isFalse);
  });

  test('the aim timer drops the piece by itself', () {
    final game = GameSession(seed: 1);
    final limit = game.aimLeft;
    for (var i = 0; i < limit; i++) {
      game.tick();
    }
    expect(game.piecesUsed, 1);
  });

  test('dig progress counts destroyed marked grains', () {
    const level = LevelDef(
      id: 98,
      name: 't',
      goal: GoalType.dig,
      pieces: 5,
      layout: ['rrrrrrrr..'],
    );
    final game = GameSession(level: level)..runUntilSettled();
    expect(game.progress, (0, 8 * 64));
    game
      ..current = const Piece(1, 1) // red O fills the gap
      ..moveTo(64)
      ..drop();
    game.runUntilSettled();
    expect(game.status, GameStatus.won);
    expect(game.progress.$1, game.progress.$2);
    expect(game.world.cells.where((c) => c == kEmpty).length,
        greaterThan(game.world.cells.length ~/ 2));
  });

  test('the three shown pieces arrive in that order', () {
    final game = GameSession(seed: 11);
    expect(game.upcoming, hasLength(3));
    final shown = List.of(game.upcoming);
    for (final expected in shown) {
      game.drop();
      expect(game.current, same(expected));
      expect(game.upcoming, hasLength(3));
      game.runUntilSettled();
    }
  });

  test('a level always deals the same pieces', () {
    List<(int, int)> deal() {
      final game = GameSession(level: _oneRow);
      return [
        for (final p in [game.current, ...game.upcoming]) (p.shape, p.color),
      ];
    }

    expect(deal(), deal());
  });
}
