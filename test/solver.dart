// A greedy player used to prove that every level can actually be won.
import 'package:kum_seli/game/level.dart';
import 'package:kum_seli/game/sand_world.dart';
import 'package:kum_seli/game/session.dart';

/// How promising a settled board is for the level goal.
double _score(GameSession before, GameSession after) {
  if (after.status == GameStatus.won) return 1e12;
  if (after.status == GameStatus.lost && after.piecesLeft != 0) return -1e12;
  final level = after.level!;
  final world = after.world;
  var value = 0.0;

  value += (after.clears - before.clears) * 4000;
  value += (after.score - before.score) * 2;
  if (level.goal == GoalType.collect) {
    value += (after.collected - before.collected) * 30;
  }
  if (level.goal == GoalType.dig) {
    value -= world.targetCount * 60;
  }

  // Reward wide connected groups: they are close to exploding.
  final seen = List<bool>.filled(world.cells.length, false);
  final stack = <int>[];
  for (var start = 0; start < world.cells.length; start++) {
    final color = world.cells[start];
    if (seen[start] || !SandWorld.isSand(color)) continue;
    seen[start] = true;
    stack.add(start);
    var minX = world.width, maxX = 0, size = 0;
    var marked = false;
    while (stack.isNotEmpty) {
      final i = stack.removeLast();
      final x = i % world.width, y = i ~/ world.width;
      size++;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (world.target[i] == 1) marked = true;
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final nx = x + dx, ny = y + dy;
          if (!world.inside(nx, ny)) continue;
          final j = world.index(nx, ny);
          if (seen[j] || world.cells[j] != color) continue;
          seen[j] = true;
          stack.add(j);
        }
      }
    }
    var span = (maxX - minX + 1).toDouble();
    if (minX == 0) span += 10;
    if (maxX == world.width - 1) span += 10;
    var weight = span * span * (size > 400 ? 400 : size) / 2000;
    if (level.goal == GoalType.collect && color == level.color) weight *= 3;
    if (marked) weight *= 3;
    value += weight;
  }
  final top = world.topSandRow;
  value -= (world.height - top) * (world.height - top) / 4;
  return value;
}

/// Plays the best-looking move until the game ends.
GameSession solve(GameSession game) {
  game.runUntilSettled();
  while (game.status == GameStatus.playing) {
    GameSession? best;
    var bestValue = double.negativeInfinity;
    var piece = game.current;
    for (var r = 0; r < 4; r++) {
      final max = game.world.width - piece.widthInGrains;
      for (var x = 0; x <= max; x += 8) {
        final trial = game.fork()
          ..current = piece
          ..pieceX = x;
        if (!trial.drop()) continue;
        trial.runUntilSettled();
        final value = _score(game, trial);
        if (value > bestValue) {
          bestValue = value;
          best = game.fork()
            ..current = piece
            ..pieceX = x;
        }
      }
      piece = piece.rotated();
    }
    if (best == null) break;
    game
      ..current = best.current
      ..pieceX = best.pieceX;
    if (!game.drop()) break;
    game.runUntilSettled();
  }
  return game;
}
