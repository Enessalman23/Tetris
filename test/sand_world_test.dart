import 'package:flutter_test/flutter_test.dart';
import 'package:kum_seli/game/sand_world.dart';

void fill(SandWorld w, int x0, int y0, int x1, int y1, int color) {
  for (var y = y0; y < y1; y++) {
    for (var x = x0; x < x1; x++) {
      w.put(x, y, color);
    }
  }
}

void main() {
  group('physics', () {
    test('a single grain falls to the floor and accelerates', () {
      final w = SandWorld(5, 60)..put(2, 0, 1);
      final rows = <int>[];
      for (var i = 0; i < 8; i++) {
        w.step();
        rows.add(w.cells.indexWhere((c) => c != 0) ~/ 5);
      }
      expect(rows[1] - rows[0], lessThan(rows[7] - rows[6]));
      w.settle();
      expect(w.cellAt(2, 59), 1);
      expect(w.grainCount, 1);
    });

    test('grains are never created or lost', () {
      final w = SandWorld(40, 60);
      fill(w, 10, 0, 26, 16, 2);
      for (var i = 0; i < 200; i++) {
        w.step();
        expect(w.grainCount, 256);
      }
    });

    test('a block crumbles into a pile with slopes', () {
      final w = SandWorld(40, 40);
      fill(w, 16, 0, 24, 24, 1);
      w.settle();
      final bottom = [for (var x = 0; x < 40; x++) w.cellAt(x, 39)];
      expect(bottom.where((c) => c == 1).length, greaterThan(16),
          reason: 'the column must spread out');
      // No grain is left hanging over an empty cell or a free diagonal.
      for (var y = 0; y < 39; y++) {
        for (var x = 1; x < 39; x++) {
          if (w.cellAt(x, y) == 0) continue;
          expect(w.cellAt(x, y + 1), isNot(0));
          expect(w.cellAt(x - 1, y + 1), isNot(0));
          expect(w.cellAt(x + 1, y + 1), isNot(0));
        }
      }
    });

    test('sand is runny: piles end up flatter than 45 degrees', () {
      final w = SandWorld(60, 60);
      fill(w, 26, 0, 34, 40, 1);
      w.settle();
      var left = 59, right = 0;
      for (var x = 0; x < 60; x++) {
        if (w.cellAt(x, 59) == 0) continue;
        if (x < left) left = x;
        if (x > right) right = x;
      }
      final height = 60 - w.topSandRow;
      expect(right - left + 1, greaterThan(height * 2.8));
      expect(w.grainCount, 320);
    });

    test('stones stay put and hold sand up', () {
      final w = SandWorld(11, 20);
      for (var x = 3; x < 8; x++) {
        w.put(x, 10, kStone);
      }
      w.put(5, 0, 1);
      w.settle();
      expect(w.cellAt(5, 9), 1);
      expect(w.cellAt(3, 10), kStone);
    });

    test('the same seed gives the same result', () {
      SandWorld run() {
        final w = SandWorld(30, 40, seed: 42);
        fill(w, 8, 0, 20, 12, 3);
        w.settle();
        return w;
      }

      expect(run().cells, run().cells);
    });
  });

  group('matching', () {
    test('a colour that reaches both walls is found and removed', () {
      final w = SandWorld(10, 5);
      fill(w, 0, 4, 10, 5, 1);
      final span = w.findSpans();
      expect(span.length, 10);
      expect(w.explode(span).length, 10);
      expect(w.grainCount, 0);
    });

    test('diagonal neighbours count as connected', () {
      final w = SandWorld(6, 6);
      for (var i = 0; i < 6; i++) {
        w.put(i, i, 2);
      }
      expect(w.findSpans().length, 6);
    });

    test('a gap or another colour breaks the line', () {
      final w = SandWorld(10, 3);
      fill(w, 0, 2, 4, 3, 1);
      fill(w, 4, 2, 6, 3, 2);
      fill(w, 6, 2, 10, 3, 1);
      expect(w.findSpans(), isEmpty);
    });

    test('grains that are still falling do not match', () {
      final w = SandWorld(8, 8);
      for (var x = 0; x < 8; x++) {
        w.put(x, 0, 1, speed: 8);
      }
      expect(w.findSpans(), isEmpty);
    });

    test('stones never match', () {
      final w = SandWorld(8, 2);
      fill(w, 0, 1, 8, 2, kStone);
      expect(w.findSpans(), isEmpty);
    });
  });
}
