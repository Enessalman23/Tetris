// ignore_for_file: avoid_print
// Prints how the solver does on each level: dart run tool/solve_all.dart [ids]
import 'package:kum_seli/game/levels.dart';
import 'package:kum_seli/game/session.dart';

import '../test/solver.dart';

void main(List<String> args) {
  final ids = args.map(int.parse).toSet();
  for (final level in kLevels) {
    if (ids.isNotEmpty && !ids.contains(level.id)) continue;
    final watch = Stopwatch()..start();
    final game = solve(GameSession(level: level));
    final (done, need) = game.progress;
    print('L${level.id} ${game.status.name} used=${game.piecesUsed}/'
        '${level.pieces} goal=$done/$need clears=${game.clears} '
        'score=${game.score} ${watch.elapsedMilliseconds}ms');
  }
}
