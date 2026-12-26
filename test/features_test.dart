import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kum_seli/game/achievements.dart';
import 'package:kum_seli/game/level.dart';
import 'package:kum_seli/game/pieces.dart';
import 'package:kum_seli/game/sand_world.dart';
import 'package:kum_seli/game/session.dart';
import 'package:kum_seli/main.dart';
import 'package:kum_seli/services/storage.dart';
import 'package:kum_seli/ui/game_screen.dart';
import 'package:kum_seli/ui/themes.dart';
import 'package:kum_seli/ui/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

void fill(SandWorld w, int x0, int y0, int x1, int y1, int color) {
  for (var y = y0; y < y1; y++) {
    for (var x = x0; x < x1; x++) {
      w.put(x, y, color);
    }
  }
}

int count(SandWorld w, bool Function(int) match) => w.cells.where(match).length;

Future<void> frames(WidgetTester tester, [int n = 30]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 17));
  }
}

Future<Storage> start(
  WidgetTester tester, [
  Map<String, Object> saved = const {},
]) async {
  tester.view.physicalSize = const Size(400, 850);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(saved);
  final storage = await Storage.load();
  await tester.pumpWidget(KumSeliApp(storage: storage));
  await frames(tester);
  return storage;
}

void main() {
  group('acid', () {
    test('eats sand and wood but not stone', () {
      final w = SandWorld(40, 40);
      fill(w, 0, 30, 20, 40, 1);
      fill(w, 20, 30, 40, 34, kWood);
      fill(w, 20, 34, 40, 40, kStone);
      fill(w, 0, 10, 40, 24, kAcid);
      for (var i = 0; i < 1500; i++) {
        w.step();
      }
      expect(w.grainCount, lessThan(100));
      expect(count(w, (c) => c == kWood), lessThan(40));
      expect(count(w, (c) => c == kStone), 120);
      expect(count(w, (c) => c == kAcid), 0, reason: 'used up or dried');
      expect(w.dissolved, isNotEmpty);
    });

    test('counts towards a collect goal', () {
      const level = LevelDef(
        id: 99,
        name: 'x',
        goal: GoalType.collect,
        color: 1,
        amount: 50,
      );
      final game = GameSession(level: level);
      fill(game.world, 0, 280, kBoardWidth ~/ 2, kBoardHeight, 1);
      game
        ..current = Piece.special(Special.acid)
        ..moveTo(16)
        ..drop();
      game.runUntilSettled();
      expect(game.status, GameStatus.won);
    });
  });

  group('ice', () {
    test('keeps its shape, joins no row and thaws two pieces later', () {
      final game = GameSession(seed: 3);
      game
        ..current = Piece.special(Special.ice, 1, 0, 2)
        ..moveTo(0)
        ..drop();
      game.runUntilSettled();
      final w = game.world;
      expect(count(w, isFrozen), 4 * kBlockSize * kBlockSize);
      expect(w.topSandRow, kBoardHeight - 2 * kBlockSize, reason: 'a block');
      expect(w.findSpans(), isEmpty);

      game
        ..current = const Piece(1, 1)
        ..moveTo(80)
        ..drop();
      game.runUntilSettled();
      expect(count(w, isFrozen), greaterThan(0));
      game
        ..current = const Piece(1, 3)
        ..moveTo(128)
        ..drop();
      game.runUntilSettled();
      expect(count(w, isFrozen), 0);
      expect(count(w, (c) => c == 2), 4 * kBlockSize * kBlockSize);
    });

    test('piled into the drop zone ends the game', () {
      final w = SandWorld(10, 100);
      fill(w, 0, 20, 10, 100, kIce + 1);
      expect(w.topSandRow, 20);
    });
  });

  test('an explosion next to a platform breaks all of it', () {
    final w = SandWorld(40, 20);
    fill(w, 0, 10, 40, 11, kWood);
    fill(w, 0, 19, 40, 20, kWood);
    fill(w, 0, 11, 40, 13, 1);
    w.explode(w.findSpans());
    expect(w.cells.sublist(10 * 40, 11 * 40), everyElement(kEmpty));
    expect(w.broken, hasLength(40));
    expect(w.cellAt(0, 19), kWood, reason: 'not touched');
  });

  test('wind carries falling sand sideways', () {
    double centre(int wind) {
      final w = SandWorld(160, 200)..wind = wind;
      fill(w, 70, 0, 90, 10, 1);
      w.settle(maxSteps: 3000);
      var sum = 0;
      for (var i = 0; i < w.cells.length; i++) {
        if (w.cells[i] == 1) sum += i % 160;
      }
      return sum / w.grainCount;
    }

    expect(centre(1), greaterThan(centre(0) + 8));
    expect(centre(-1), lessThan(centre(0) - 8));
  });

  group('levels with conditions', () {
    test('the wind turns round on schedule', () {
      const level = LevelDef(
        id: 99,
        name: 'x',
        goal: GoalType.clears,
        amount: 9,
        wind: 1,
        windFlips: 2,
      );
      final game = GameSession(level: level);
      final seen = <int>[];
      for (var i = 0; i < 6; i++) {
        seen.add(game.wind);
        game.piecesUsed++;
      }
      expect(seen, [1, 1, -1, -1, 1, 1]);
    });

    test('the floor rises without making a row of its own', () {
      const level = LevelDef(
        id: 99,
        name: 'x',
        goal: GoalType.clears,
        amount: 9,
        rise: 1,
      );
      final game = GameSession(level: level);
      expect(game.risingIn, 1);
      game.drop();
      final events = game.runUntilSettled();
      expect(events.whereType<RiseEvent>(), hasLength(1));
      expect(events.whereType<ExplodeEvent>(), isEmpty);
      expect(game.risingIn, 1);
      expect(
        game.world.grainCount,
        4 * kBlockSize * kBlockSize + kRiseRows * kBoardWidth,
      );
    });
  });

  group('modes', () {
    test('time attack ends when the clock runs out', () {
      final game = GameSession(mode: GameMode.timeAttack, seed: 1);
      expect(game.aimLeft, 0, reason: 'no per-piece timer');
      var events = <GameEvent>[];
      for (var i = 0; i < kTimeAttackSteps; i++) {
        events = game.tick();
      }
      expect(game.endReason, EndReason.outOfTime);
      expect(events.whereType<EndEvent>(), hasLength(1));
    });

    test('the daily puzzle is the same all day and changes the next', () {
      List<int> pieces(DateTime date) {
        final game = GameSession(mode: GameMode.daily, date: date);
        return [
          for (final p in [game.current, ...game.upcoming])
            p.shape * 1000 + p.color * 10 + p.rotation,
        ];
      }

      final morning = pieces(DateTime(2026, 12, 27, 8));
      expect(pieces(DateTime(2026, 12, 27, 22)), morning);
      expect(pieces(DateTime(2026, 12, 28)), isNot(morning));
      expect(GameSession(mode: GameMode.daily).piecesLeft, kDailyPieces);
    });

    test('relax mode opens the floor and carries on', () {
      final game = GameSession(mode: GameMode.relax, seed: 4);
      for (var y = kDangerRow - 4; y < kBoardHeight; y++) {
        for (var x = 0; x < kBoardWidth; x++) {
          game.world.put(x, y, 1 + (x ~/ 16) % 2);
        }
      }
      game.drop();
      final events = game.runUntilSettled();
      expect(events.whereType<DrainEvent>(), isNotEmpty);
      expect(game.status, GameStatus.playing);
      expect(game.world.topSandRow, greaterThan(kDangerRow));
    });
  });

  group('achievements and storage', () {
    test('are claimed once', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await Storage.load();
      expect(storage.claimAchievements(), isEmpty);
      await storage.addClears(1);
      expect(storage.claimAchievements(combo: 3).map((a) => a.id),
          ['first', 'combo3']);
      expect(storage.claimAchievements(combo: 3), isEmpty);
    });

    test('ids are unique', () {
      expect(
        kAchievements.map((a) => a.id).toSet(),
        hasLength(kAchievements.length),
      );
    });

    test('the daily score belongs to its day', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await Storage.load();
      await storage.saveDaily(20261227, 500);
      await storage.saveDaily(20261227, 300);
      expect(storage.dailyScore(20261227), 500);
      expect(storage.dailyScore(20261228), isNull);
    });

    test('themes keep the five sand colours', () {
      for (final theme in kThemes) {
        expect(theme.sand, hasLength(kColorCount));
        applyTheme(theme);
        expect(kSandColors, hasLength(kWood + 1));
      }
      applyTheme(kThemes.first);
    });
  });

  group('screens', () {
    testWidgets('each extra mode opens and can be left', (tester) async {
      await start(tester);
      await tester.tap(find.bySemanticsLabel('MODLAR'));
      await frames(tester, 40);
      for (final (label, mode) in [
        ('ZAMANA KARŞI', GameMode.timeAttack),
        ('GÜNLÜK GÖREV', GameMode.daily),
        ('RAHAT MOD', GameMode.relax),
      ]) {
        await tester.ensureVisible(find.bySemanticsLabel(label));
        await frames(tester, 5);
        await tester.tap(find.bySemanticsLabel(label));
        await frames(tester, 40);
        final state = tester.state<GameScreenState>(find.byType(GameScreen));
        expect(state.session.mode, mode);
        await tester.tap(find.bySemanticsLabel('BIRAK'));
        await frames(tester, 10);
        expect(state.session.piecesUsed, 1);
        await tester.tap(find.bySemanticsLabel('Duraklat'));
        await frames(tester, 5);
        await tester.tap(find.bySemanticsLabel('ÇIKIŞ'));
        await frames(tester, 40);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('time attack shows its own end screen', (tester) async {
      await start(tester);
      await tester.tap(find.bySemanticsLabel('MODLAR'));
      await frames(tester, 40);
      await tester.tap(find.bySemanticsLabel('ZAMANA KARŞI'));
      await frames(tester, 40);
      final state = tester.state<GameScreenState>(find.byType(GameScreen));
      state.session.timeLeft = 2;
      await frames(tester, kEndDelaySteps + 20);
      expect(find.text('SÜRE DOLDU'), findsWidgets);
    });

    testWidgets('settings are saved and locked themes stay locked', (
      tester,
    ) async {
      final storage = await start(tester, {'stars_1': 3});
      await tester.ensureVisible(find.bySemanticsLabel('AYARLAR'));
      await frames(tester, 5);
      await tester.tap(find.bySemanticsLabel('AYARLAR'));
      await frames(tester, 40);
      await tester.tap(find.bySemanticsLabel('MÜZİK: AÇIK'));
      await frames(tester, 5);
      expect(storage.musicOn, isFalse);
      expect(find.bySemanticsLabel('MÜZİK: KAPALI'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('TİTREŞİM: AÇIK'));
      await frames(tester, 5);
      expect(storage.vibrationOn, isFalse);
      await tester.ensureVisible(find.bySemanticsLabel('Tema Neon'));
      await frames(tester, 5);
      await tester.tap(find.bySemanticsLabel('Tema Neon'));
      await frames(tester, 5);
      expect(storage.themeId, 'desert');
    });

    testWidgets('achievements list opens', (tester) async {
      await start(tester, {'achievements': ['first']});
      await tester.ensureVisible(find.bySemanticsLabel('BAŞARIMLAR'));
      await frames(tester, 5);
      await tester.tap(find.bySemanticsLabel('BAŞARIMLAR'));
      await frames(tester, 40);
      expect(find.text('1/${kAchievements.length}'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
}
