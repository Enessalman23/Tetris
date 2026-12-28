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
  test('pieces arrive already turned, always as four blocks', () {
    for (var shape = 0; shape < shapeCount; shape++) {
      for (var turn = 0; turn < 4; turn++) {
        final blocks = Piece(shape, 1, turn).blocks;
        expect(blocks.toSet().length, 4);
        expect(blocks.every((b) => b.$1 >= 0 && b.$2 >= 0), isTrue);
      }
    }
    final bag = PieceBag(1, 4);
    expect({for (var i = 0; i < 100; i++) bag.next().rotation}, {0, 1, 2, 3});
  });

  test('dropping turns the block into sand grains at once', () {
    final game = GameSession(seed: 3);
    expect(game.drop(), isTrue);
    expect(game.world.grainCount, 4 * kBlockSize * kBlockSize);
    expect(game.piecesUsed, 1);
  });

  test('the piece cannot leave the board', () {
    final game = GameSession(seed: 3)
      ..current = const Piece(0, 1) // I, lying flat
      ..moveTo(999);
    expect(game.pieceX, kBoardWidth - 4 * kBlockSize);
    game.moveTo(-50);
    expect(game.pieceX, 0);
  });

  test('completing a colour row explodes it and wins the level', () {
    final game = GameSession(level: _oneRow)..runUntilSettled();
    game
      ..current = const Piece(0, 1) // red I over the gap
      ..moveTo(6 * kBlockSize);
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
      ..moveTo(6 * kBlockSize)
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

  test('a mixed piece pours two colours', () {
    final game = GameSession(seed: 2)
      ..current = const Piece(0, 1, 1, 5)
      ..drop();
    int count(int color) => game.world.cells.where((c) => c == color).length;
    expect(count(1), 2 * kBlockSize * kBlockSize);
    expect(count(5), 2 * kBlockSize * kBlockSize);
  });

  test('mixed pieces only appear once unlocked, with two different colours', () {
    final plain = PieceBag(1, 4);
    expect(List.generate(100, (_) => plain.next()).any((p) => p.isMixed),
        isFalse);
    final bag = PieceBag(1, 5, mixed: true);
    final mixed = List.generate(200, (_) => bag.next()).where((p) => p.isMixed);
    expect(mixed, isNotEmpty);
    for (final p in mixed) {
      expect(p.second, isNot(p.color));
      expect(p.second, inInclusiveRange(1, 5));
    }
  });

  test('classic mode unlocks colours and mixed pieces with the score', () {
    final game = GameSession(seed: 4);
    for (var x = 0; x < kBoardWidth; x++) {
      game.world.put(x, kBoardHeight - 1, 1);
    }
    game.score = 9000;
    final shown = List.of(game.upcoming);
    game.drop();
    final events = game.runUntilSettled();
    expect(events.whereType<UnlockEvent>(), hasLength(kClassicStages.length));
    expect(game.specials, Special.values);
    expect(game.colorCount, 5);
    expect(game.mixed, isTrue);
    expect(game.upcoming.first, same(shown[1]));
  });

  /// Lays a red floor that explodes on the next drop.
  void redFloor(GameSession game) {
    for (var x = 0; x < kBoardWidth; x++) {
      game.world.put(x, kBoardHeight - 1, 1);
    }
  }

  test('explosions from pieces in a row build a combo', () {
    final game = GameSession(seed: 4);
    final combos = <int>[];
    for (var turn = 0; turn < 3; turn++) {
      redFloor(game);
      game
        ..current = const Piece(1, 2)
        ..drop();
      combos.addAll(
        game.runUntilSettled().whereType<ExplodeEvent>().map((e) => e.combo),
      );
    }
    expect(combos, [1, 2, 3]);

    // A lone green block cannot span the board, so it ends the run.
    game.world.clearAll();
    game
      ..current = const Piece(1, 3)
      ..drop();
    game.runUntilSettled();
    expect(game.combo, 0);
    expect(game.bestCombo, 3);
  });

  test('longer runs get louder cheers', () {
    expect(praiseFor(1), isNull);
    expect({for (var c = 2; c <= 6; c++) praiseFor(c)}, hasLength(5));
    expect(praiseFor(20), praiseFor(6));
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

  test('a released block eases into its fall', () {
    final game = GameSession(seed: 1);
    game.drop();
    int lowest() {
      final cells = game.world.cells;
      return cells.lastIndexWhere((c) => c != kEmpty) ~/ kBoardWidth;
    }

    var frames = 0;
    while (lowest() < kBoardHeight - 1) {
      game.tick();
      frames++;
    }
    // About half a second from the top to the floor, not a blink.
    expect(frames, inInclusiveRange(20, 45));
  });

  test('a release while the last block pours is not lost', () {
    final game = GameSession(seed: 1);
    game
      ..drop()
      ..requestDrop();
    expect(game.piecesUsed, 1);
    for (var i = 0; i < 60 && game.piecesUsed == 1; i++) {
      game.tick();
    }
    expect(game.piecesUsed, 2);
  });

  test('sand still falling after a bomb is never called settled', () {
    // Stacks of different heights, so the blast comes on different frames.
    for (var height = 40; height < 120; height += 4) {
      final game = GameSession(seed: 2)..current = Piece.special(Special.bomb);
      for (var y = kBoardHeight - height; y < kBoardHeight; y++) {
        for (var x = 0; x < kBoardWidth; x++) {
          game.world.put(x, y, 1 + x ~/ 8 % 2);
        }
      }
      game.drop();
      for (var i = 0; i < 590 && !game.isSettled; i++) {
        game.tick();
      }
      final probe = SandWorld(kBoardWidth, kBoardHeight)..copyFrom(game.world);
      expect(probe.step(), isFalse, reason: 'height $height');
    }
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
      ..moveTo(4 * kBlockSize);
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
    expect(game.progress, (0, 8 * kBlockSize * kBlockSize));
    game
      ..current = const Piece(1, 1) // red O fills the gap
      ..moveTo(8 * kBlockSize)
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
