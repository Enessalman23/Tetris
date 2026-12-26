import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kum_seli/game/pieces.dart';
import 'package:kum_seli/game/session.dart';
import 'package:kum_seli/main.dart';
import 'package:kum_seli/services/storage.dart';
import 'package:kum_seli/ui/board.dart';
import 'package:kum_seli/ui/game_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The menu and the game animate forever, so pumpAndSettle cannot be used.
Future<void> frames(WidgetTester tester, [int count = 30]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 17));
  }
}

Future<Storage> start(
  WidgetTester tester, {
  Map<String, Object> saved = const {},
  Size size = const Size(400, 850),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(saved);
  final storage = await Storage.load();
  await tester.pumpWidget(KumSeliApp(storage: storage));
  await frames(tester);
  return storage;
}

GameScreenState game(WidgetTester tester) =>
    tester.state<GameScreenState>(find.byType(GameScreen));

void main() {
  testWidgets('menu shows both game modes', (tester) async {
    await start(tester);
    expect(find.bySemanticsLabel('KLASİK'), findsOneWidget);
    expect(find.bySemanticsLabel('CHALLENGE'), findsOneWidget);
  });

  testWidgets('classic: drag and release drops sand', (tester) async {
    await start(tester);
    await tester.tap(find.bySemanticsLabel('KLASİK'));
    await frames(tester, 40);
    expect(game(tester).session.piecesUsed, 0);
    for (var i = 0; i < 3; i++) {
      expect(find.byKey(Key('next_$i')), findsOneWidget);
    }

    await tester.drag(find.byKey(const Key('board')), const Offset(60, 0));
    await frames(tester, 10);
    expect(game(tester).session.piecesUsed, 1);
    expect(game(tester).session.world.grainCount, 4 * kBlockSize * kBlockSize);
  });

  testWidgets('the drop button is the only control', (tester) async {
    await start(tester);
    await tester.tap(find.bySemanticsLabel('KLASİK'));
    await frames(tester, 40);
    expect(find.bySemanticsLabel('SAKLA'), findsNothing);
    await tester.tap(find.bySemanticsLabel('BIRAK'));
    await frames(tester, 5);
    expect(game(tester).session.piecesUsed, 1);
  });

  testWidgets('pause freezes the sand', (tester) async {
    await start(tester);
    await tester.tap(find.bySemanticsLabel('KLASİK'));
    await frames(tester, 40);
    await tester.tap(find.bySemanticsLabel('BIRAK'));
    await frames(tester, 2);
    await tester.tap(find.bySemanticsLabel('Duraklat'));
    await frames(tester, 2);
    final frozen = List<int>.of(game(tester).session.world.cells);
    await frames(tester, 30);
    expect(game(tester).session.world.cells, frozen);
    await tester.tap(find.bySemanticsLabel('DEVAM'));
    await frames(tester, 30);
    expect(game(tester).session.world.cells, isNot(frozen));
  });

  testWidgets('challenge map locks levels until the previous one is won', (
    tester,
  ) async {
    await start(tester, saved: {'stars_1': 2});
    await tester.tap(find.bySemanticsLabel('CHALLENGE'));
    await frames(tester, 40);
    await tester.tap(find.byKey(const Key('level_3')));
    await frames(tester, 20);
    expect(find.byType(GameScreen), findsNothing);
    await tester.tap(find.byKey(const Key('level_2')));
    await frames(tester, 40);
    expect(game(tester).session.level!.id, 2);
  });

  testWidgets('the explosion plays before the win screen', (tester) async {
    await start(tester);
    await tester.tap(find.bySemanticsLabel('CHALLENGE'));
    await frames(tester, 40);
    await tester.tap(find.byKey(const Key('level_1')));
    await frames(tester, 60);
    final session = game(tester).session
      ..current = const Piece(0, 1) // red I over the gap
      ..moveTo(6 * kBlockSize);
    await tester.tap(find.bySemanticsLabel('BIRAK'));
    for (var i = 0; i < 600 && session.status == GameStatus.playing; i++) {
      await frames(tester, 1);
    }
    expect(session.status, GameStatus.won);
    await frames(tester, 20);
    expect(find.bySemanticsLabel('SONRAKİ'), findsNothing);
    await frames(tester, kEndDelaySteps);
    expect(find.bySemanticsLabel('SONRAKİ'), findsOneWidget);
  });

  testWidgets('a lost game burns before offering a new one', (tester) async {
    await start(tester);
    await tester.tap(find.bySemanticsLabel('KLASİK'));
    await frames(tester, 40);
    final session = game(tester).session;
    for (var y = kDangerRow; y < kBoardHeight; y++) {
      for (var x = 0; x < kBoardWidth; x++) {
        session.world.put(x, y, 1 + (x ~/ kBlockSize) % 2);
      }
    }
    session.current = const Piece(1, 3);
    await tester.tap(find.bySemanticsLabel('BIRAK'));
    for (var i = 0; i < 600 && session.status == GameStatus.playing; i++) {
      await frames(tester, 1);
    }
    expect(session.status, GameStatus.lost);
    await frames(tester, 60);
    expect(find.bySemanticsLabel('YENİDEN OYNA'), findsNothing);
    await frames(tester, kBurnSteps);
    await tester.tap(find.bySemanticsLabel('YENİDEN OYNA'));
    await frames(tester, 40);
    expect(game(tester).session.status, GameStatus.playing);
    expect(game(tester).session.piecesUsed, 0);
  });

  testWidgets('screens fit a small phone without overflow', (tester) async {
    await start(tester, size: const Size(320, 560));
    await tester.tap(find.bySemanticsLabel('KLASİK'));
    await frames(tester, 40);
    await tester.tap(find.bySemanticsLabel('Duraklat'));
    await frames(tester, 5);
    await tester.tap(find.bySemanticsLabel('ÇIKIŞ'));
    await frames(tester, 40);
    await tester.tap(find.bySemanticsLabel('CHALLENGE'));
    await frames(tester, 40);
    expect(tester.takeException(), isNull);
  });
}
