import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:kum_seli/game/sand_world.dart';
import 'package:kum_seli/game/session.dart';
import 'package:kum_seli/ui/explosion_fx.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final grains = [
    for (var x = 0; x < kBoardWidth; x++)
      for (var y = 280; y < kBoardHeight; y++) ClearedGrain(x, y, 1, false),
  ];

  for (final style in ExplosionStyle.values) {
    test('${style.name} draws every step and then dies out', () {
      final fx = ExplosionFx()..burst(ExplodeEvent(grains, 100, 3), style);
      expect(fx.isActive, isTrue);
      var steps = 0;
      while (fx.isActive && steps < 400) {
        final recorder = PictureRecorder();
        fx.paint(Canvas(recorder), 2);
        recorder.endRecording().dispose();
        fx.tick();
        steps++;
      }
      expect(steps, lessThan(150));
      fx.dispose();
    });
  }
}
