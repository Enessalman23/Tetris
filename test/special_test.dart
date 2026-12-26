import 'package:flutter_test/flutter_test.dart';
import 'package:kum_seli/game/levels.dart';
import 'package:kum_seli/game/pieces.dart';
import 'package:kum_seli/game/sand_world.dart';
import 'package:kum_seli/game/session.dart';

void fill(SandWorld w, int x0, int y0, int x1, int y1, int color) {
  for (var y = y0; y < y1; y++) {
    for (var x = x0; x < x1; x++) {
      w.put(x, y, color);
    }
  }
}

int count(SandWorld w, int value) => w.cells.where((c) => c == value).length;

void main() {
  group('rainbow sand', () {
    test('completes a row of any colour', () {
      for (var color = 1; color <= kColorCount; color++) {
        final w = SandWorld(12, 3);
        fill(w, 0, 2, 5, 3, color);
        fill(w, 5, 2, 7, 3, kRainbow);
        fill(w, 7, 2, 12, 3, color);
        expect(w.findSpans().length, 12);
      }
    });

    test('does not join two different colours into one row', () {
      final w = SandWorld(12, 3);
      fill(w, 0, 2, 5, 3, 1);
      fill(w, 5, 2, 7, 3, kRainbow);
      fill(w, 7, 2, 12, 3, 2);
      expect(w.findSpans(), isEmpty);
    });

    test('shared by two rows is removed only once', () {
      final w = SandWorld(8, 4);
      fill(w, 0, 1, 8, 2, 1);
      fill(w, 0, 2, 8, 3, kRainbow);
      fill(w, 0, 3, 8, 4, 2);
      final spans = w.findSpans();
      expect(spans.length, spans.toSet().length);
      expect(spans.length, 24);
    });
  });

  group('water', () {
    test('spreads out flat and then soaks away', () {
      final w = SandWorld(60, 40);
      fill(w, 25, 0, 35, 20, kWater);
      for (var i = 0; i < 150; i++) {
        w.step();
      }
      final rows = {
        for (var i = 0; i < w.cells.length; i++)
          if (w.cells[i] == kWater) i ~/ 60,
      };
      expect(rows.length, lessThan(8), reason: 'a flat puddle');
      expect(w.settle(maxSteps: 3000), lessThan(3000));
      expect(count(w, kWater), 0);
    });

    test('lets sand sink and never destroys it', () {
      final w = SandWorld(30, 40);
      fill(w, 0, 25, 30, 40, kWater);
      fill(w, 10, 0, 20, 10, 2);
      w.settle(maxSteps: 3000);
      expect(w.grainCount, 100);
      expect(w.topSandRow, greaterThan(30));
    });

    test('washes a heap flatter than dry sand lies', () {
      int heightAfter({required bool wet}) {
        final w = SandWorld(120, 60);
        fill(w, 50, 20, 70, 60, 1);
        w.settle();
        if (wet) fill(w, 30, 0, 90, 8, kWater);
        w.settle(maxSteps: 3000);
        expect(w.grainCount, 800);
        return 60 - w.topSandRow;
      }

      expect(heightAfter(wet: true), lessThan(heightAfter(wet: false)));
    });

    test('is held back by stones', () {
      final w = SandWorld(20, 20);
      fill(w, 0, 10, 20, 11, kStone);
      fill(w, 5, 0, 15, 5, kWater);
      for (var i = 0; i < 100; i++) {
        w.step();
      }
      for (var i = 11 * 20; i < w.cells.length; i++) {
        expect(w.cells[i], kEmpty);
      }
    });
  });

  group('bomb', () {
    test('falls in one piece and blows a hole where it lands', () {
      final game = GameSession(seed: 2);
      // Two halves, so that neither colour spans the board.
      fill(game.world, 0, 240, kBoardWidth ~/ 2, kBoardHeight, 2);
      fill(game.world, kBoardWidth ~/ 2, 240, kBoardWidth, kBoardHeight, 3);
      final before = game.world.grainCount;
      game
        ..current = Piece.special(Special.bomb)
        ..moveTo(64);
      expect(game.drop(), isTrue);
      expect(game.world.grainCount, before, reason: 'no grains are poured');
      game.tick();
      expect(game.bomb, isNotNull);
      expect(game.canDrop, isFalse);
      final events = game.runUntilSettled();
      expect(events.whereType<BombEvent>(), hasLength(1));
      expect(game.bomb, isNull);
      expect(game.world.grainCount, lessThan(before - 1000));
      expect(game.score, greaterThan(0));
      expect(game.world.cellAt(0, kBoardHeight - 1), 2, reason: 'far away');
    });

    test('a release while it falls is kept for afterwards', () {
      final game = GameSession(seed: 2)..current = Piece.special(Special.bomb);
      game
        ..drop()
        ..requestDrop();
      expect(game.piecesUsed, 1);
      for (var i = 0; i < 200 && game.piecesUsed == 1; i++) {
        game.tick();
      }
      expect(game.piecesUsed, 2);
    });

    test('also breaks stones', () {
      final w = SandWorld(40, 40);
      fill(w, 0, 20, 40, 24, kStone);
      expect(w.blast(20, 22, 10), isEmpty);
      expect(w.cellAt(20, 22), kEmpty);
      expect(w.cellAt(0, 22), kStone);
    });
  });

  group('unlocking', () {
    test('early levels deal only plain sand', () {
      for (final level in kLevels.take(5)) {
        final bag = PieceBag(1, 4, specials: level.specials);
        for (var i = 0; i < 100; i++) {
          final p = bag.next();
          expect(p.color, inInclusiveRange(1, kColorCount));
        }
      }
    });

    test('each special is introduced as the second piece of its level', () {
      for (final (id, special) in [
        (6, Special.bomb),
        (12, Special.water),
        (18, Special.rainbow),
        (41, Special.ice),
        (46, Special.acid),
      ]) {
        final game = GameSession(level: kLevels[id - 1]);
        expect(game.upcoming.first.special, special);
        expect(game.specials, contains(special));
      }
    });

    test('a special shows up right after classic mode unlocks it', () {
      final game = GameSession(seed: 9);
      fill(game.world, 0, kBoardHeight - 1, kBoardWidth, kBoardHeight, 1);
      game.score = 295;
      game
        ..current = const Piece(1, 2)
        ..drop();
      game.runUntilSettled();
      expect(game.specials, [Special.bomb]);
      game
        ..current = const Piece(1, 3)
        ..drop();
      expect(game.upcoming.last.isBomb, isTrue);
    });
  });
}
