// End-to-end run on a device:
// flutter drive --profile --driver=test_driver/integration_test.dart \
//   --target=integration_test/app_test.dart
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kum_seli/game/pieces.dart';
import 'package:kum_seli/game/session.dart';
import 'package:kum_seli/main.dart' as app;
import 'package:kum_seli/ui/game_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> wait(WidgetTester tester, int milliseconds) async {
  final end = DateTime.now().add(Duration(milliseconds: milliseconds));
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

GameSession session(WidgetTester tester) =>
    tester.state<GameScreenState>(find.byType(GameScreen)).session;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy =
      LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('menu, classic game and winning level 1', (tester) async {
    // The buttons are looked up by their Turkish names.
    await (await SharedPreferences.getInstance()).setString('language', 'tr');
    // No ads or notification dialog: nothing may cover the game here.
    await app.start();
    // The loading screen comes first.
    await wait(tester, 4000);

    // Classic: play several pieces while recording frame times.
    await tester.tap(find.bySemanticsLabel('KLASİK'));
    await wait(tester, 1500);
    final timings = <FrameTiming>[];
    void record(List<FrameTiming> list) => timings.addAll(list);
    SchedulerBinding.instance.addTimingsCallback(record);
    for (var i = 0; i < 8; i++) {
      await tester.drag(
        find.byKey(const Key('board')),
        Offset(i.isEven ? -70.0 : 60.0 + i * 4, 0),
      );
      await wait(tester, 900);

    }
    SchedulerBinding.instance.removeTimingsCallback(record);
    expect(session(tester).piecesUsed, greaterThanOrEqualTo(8));
    expect(session(tester).world.grainCount, greaterThan(0));

    double average(Duration Function(FrameTiming) pick) =>
        timings.fold<int>(0, (s, t) => s + pick(t).inMicroseconds) /
        timings.length /
        1000;
    final slow = timings
        .where((t) => t.buildDuration.inMilliseconds > 16)
        .length;
    debugPrint('PERF frames=${timings.length} '
        'build=${average((t) => t.buildDuration).toStringAsFixed(2)}ms '
        'raster=${average((t) => t.rasterDuration).toStringAsFixed(2)}ms '
        'slowBuilds=$slow');

    await tester.tap(find.bySemanticsLabel('Duraklat'));
    await wait(tester, 500);
    await tester.tap(find.bySemanticsLabel('ÇIKIŞ'));
    await wait(tester, 1000);

    // Challenge: finish the red row of level 1.
    await tester.tap(find.bySemanticsLabel('CHALLENGE'));
    await wait(tester, 1000);
    await tester.tap(find.byKey(const Key('level_1')));
    await wait(tester, 2000);
    final game = session(tester);
    game
      ..current = const Piece(0, 1)
      ..moveTo(6 * kBlockSize);
    await tester.tap(find.bySemanticsLabel('BIRAK'));
    await wait(tester, 4000);
    expect(game.status, GameStatus.won);
    expect(find.bySemanticsLabel('SONRAKİ'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('SONRAKİ'));
    await wait(tester, 1500);
    expect(session(tester).level!.id, 2);
  });
}
