import 'package:flutter_test/flutter_test.dart';
import 'package:kum_seli/game/levels.dart';
import 'package:kum_seli/game/session.dart';

import 'solver.dart';

void main() {
  test('levels are numbered in order and well formed', () {
    expect(kLevels.length, kChapterNames.length * 10);
    for (var i = 0; i < kLevels.length; i++) {
      final level = kLevels[i];
      expect(level.id, i + 1);
      expect(level.colors, inInclusiveRange(4, 5));
      for (final row in level.layout) {
        expect(row.length, 10, reason: 'level ${level.id}');
        expect(RegExp(r'^[.#WRBGYPrbgyp]+$').hasMatch(row), isTrue);
      }
    }
  });

  test('no level explodes or ends before the first move', () {
    for (final level in kLevels) {
      final game = GameSession(level: level);
      final events = game.runUntilSettled();
      expect(events, isEmpty, reason: 'level ${level.id}');
      expect(game.status, GameStatus.playing);
    }
  });

  group('every level can be won', () {
    for (final level in kLevels) {
      test('level ${level.id} ${level.name}', () {
        final game = solve(GameSession(level: level));
        expect(game.status, GameStatus.won,
            reason: 'progress ${game.progress}');
      }, timeout: const Timeout(Duration(minutes: 4)));
    }
  });
}
