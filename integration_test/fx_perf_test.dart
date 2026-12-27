import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kum_seli/game/sand_world.dart';
import 'package:kum_seli/game/session.dart';
import 'package:kum_seli/ui/board.dart';

// Frame times of every explosion effect on a device:
// flutter drive --profile --driver=test_driver/integration_test.dart \
//   --target=integration_test/fx_perf_test.dart
//
// An emulator's raster time often sits near one screen frame whatever is drawn,
// so compare the p95 and max of several runs rather than one average.

/// A full-width group, the size of a good clear.
List<ClearedGrain> _group() => [
      for (var y = 200; y < 224; y++)
        for (var x = 0; x < kBoardWidth; x++)
          ClearedGrain(x, y, 1 + (y ~/ 8) % 4, false),
    ];

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy =
      LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('explosion frame times', (tester) async {
    final session = GameSession(seed: 1);
    // Sand under the blast, so the board upload has its usual work.
    for (var y = 224; y < kBoardHeight; y++) {
      for (var x = 0; x < kBoardWidth; x++) {
        session.world.cells[y * kBoardWidth + x] = 1 + (x ~/ 16) % 4;
      }
    }
    final renderer = BoardRenderer(session);
    await tester.pumpWidget(MaterialApp(
      home: Center(
        child: AspectRatio(
          aspectRatio: kBoardWidth / kBoardHeight,
          child: CustomPaint(painter: BoardPainter(renderer)),
        ),
      ),
    ));
    await renderer.loadTextures();

    Future<void> measure(String name, void Function() start) async {
      final timings = <FrameTiming>[];
      void record(List<FrameTiming> list) => timings.addAll(list);
      // Let the previous report drain before listening.
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      SchedulerBinding.instance.addTimingsCallback(record);
      start();
      final done = Completer<void>();
      var steps = 0;
      final cpu = Stopwatch();
      final ticker = Ticker((_) {
        cpu.start();
        renderer
          ..tickEffects()
          ..refresh();
        cpu.stop();
        if (++steps >= 150 && !done.isCompleted) done.complete();
      })..start();
      await done.future;
      ticker.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      SchedulerBinding.instance.removeTimingsCallback(record);

      String stats(Duration Function(FrameTiming) pick) {
        final ms = [for (final t in timings) pick(t).inMicroseconds / 1000]
          ..sort();
        final average = ms.reduce((a, b) => a + b) / ms.length;
        return 'avg ${average.toStringAsFixed(1)} '
            'p95 ${ms[(ms.length * 0.95).floor()].toStringAsFixed(1)} '
            'max ${ms.last.toStringAsFixed(1)} '
            'over16=${ms.where((v) => v > 16.7).length}';
      }

      debugPrint('PERF $name frames=${timings.length} '
          'cpu=${(cpu.elapsedMicroseconds / steps / 1000).toStringAsFixed(2)}ms '
          '| build ${stats((t) => t.buildDuration)} '
          '| raster ${stats((t) => t.rasterDuration)}');
    }

    // The styles are played in turn, so the order here is the game's order.
    for (final name in [
      'blast',
      'geyser',
      'fireworks',
      'vortex',
      'lightning',
    ]) {
      await measure(
        name,
        () => renderer.explode(ExplodeEvent(_group(), 1200, 4)),
      );
    }
    await measure(
      'bomb',
      () => renderer.boom(BombEvent(_group(), 80, 212, 300)),
    );
    await measure('burn', renderer.burn);
    renderer.dispose();
  });
}
