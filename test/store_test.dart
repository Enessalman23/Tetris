import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kum_seli/game/economy.dart';
import 'package:kum_seli/game/levels.dart';
import 'package:kum_seli/game/pieces.dart';
import 'package:kum_seli/game/reminders.dart';
import 'package:kum_seli/game/session.dart';
import 'package:kum_seli/main.dart';
import 'package:kum_seli/services/ads.dart';
import 'package:kum_seli/services/notifier.dart';
import 'package:kum_seli/services/storage.dart';
import 'package:kum_seli/ui/board.dart';
import 'package:kum_seli/ui/game_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeAds extends Ads {
  bool earns = true;
  int rewarded = 0;
  int between = 0;

  @override
  bool get rewardedReady => true;

  @override
  Future<bool> showRewarded() async {
    rewarded++;
    return earns;
  }

  @override
  Future<void> betweenGames() async => between++;
}

class FakeNotifier extends Notifier {
  bool grant = true;
  int asked = 0;
  List<Reminder> planned = const [];

  @override
  Future<bool> requestPermission() async {
    asked++;
    return grant;
  }

  @override
  Future<bool> allowed() async => grant;

  @override
  Future<void> schedule(List<Reminder> reminders) async => planned = reminders;

  @override
  Future<void> cancelAll() async => planned = const [];
}

Future<Storage> load([Map<String, Object> saved = const {}]) async {
  SharedPreferences.setMockInitialValues(saved);
  return Storage.load();
}

Future<void> frames(WidgetTester tester, [int n = 30]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 17));
  }
}

Future<Storage> start(
  WidgetTester tester, [
  Map<String, Object> saved = const {},
  Size size = const Size(400, 850),
]) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final storage = await load(saved);
  await tester.pumpWidget(KumSeliApp(storage: storage));
  await frames(tester);
  return storage;
}

Future<void> press(WidgetTester tester, String label) async {
  // Lists build their rows lazily, so what is far down has to be scrolled to.
  if (find.bySemanticsLabel(label).evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      find.bySemanticsLabel(label),
      150,
      scrollable: find.byType(Scrollable).last,
    );
  }
  await tester.ensureVisible(find.bySemanticsLabel(label));
  await frames(tester, 5);
  await tester.tap(find.bySemanticsLabel(label));
  await frames(tester, 40);
}

GameSession sessionOf(WidgetTester tester) =>
    tester.state<GameScreenState>(find.byType(GameScreen)).session;

/// Fills the board up to the danger line in a pattern that never matches.
void flood(GameSession game) {
  for (var y = kDangerRow; y < kBoardHeight; y++) {
    for (var x = 0; x < kBoardWidth; x++) {
      game.world.put(x, y, 1 + (x ~/ kBlockSize) % 2);
    }
  }
}

void main() {
  late FakeAds ads;
  late FakeNotifier notifier;

  setUp(() {
    Ads.instance = ads = FakeAds();
    Notifier.instance = notifier = FakeNotifier();
  });

  group('coins', () {
    test('spending needs enough coins', () async {
      final storage = await load();
      expect(storage.coins, kStartCoins);
      expect(storage.buyBooster(Booster.rainbow), isTrue);
      expect(storage.coins, kStartCoins - Booster.rainbow.price);
      expect(storage.boosters(Booster.rainbow), Booster.rainbow.gift + 1);
      expect(storage.buyBooster(Booster.rainbow), isFalse);
      expect(storage.coins, kStartCoins - Booster.rainbow.price);
    });

    test('a level pays for new stars only', () {
      expect(levelCoins(3, 0), 80);
      expect(levelCoins(3, 2), 30);
      expect(levelCoins(1, 3), 5);
    });

    test('the daily reward grows with every day in a row', () async {
      final storage = await load();
      expect(storage.claimReward(20261230), kDailyRewards[0]);
      expect(storage.claimReward(20261230), 0);
      expect(storage.claimReward(20261231), kDailyRewards[1]);
      expect(storage.claimReward(20270101), kDailyRewards[2]);
      // A missed day starts over.
      expect(storage.claimReward(20270103), kDailyRewards[0]);
    });

    test('missions count one day and pay once', () async {
      final storage = await load();
      const day = 20261227;
      final mission = missionsOf(day).first;
      expect(missionsOf(day).map((m) => m.tally).toSet(), hasLength(3));
      storage.addTally(mission.tally, mission.target - 1, day);
      expect(storage.claimMission(mission, day), 0);
      storage.addTally(mission.tally, 1, day);
      expect(storage.claimMission(mission, day), mission.reward);
      expect(storage.claimMission(mission, day), 0);
      expect(storage.tally(mission.tally, day + 1), 0);
      storage.addTally(mission.tally, mission.target, day + 1);
      expect(storage.missionReady(mission, day + 1), isTrue);
    });
  });

  group('boosters and revive', () {
    test('a booster changes the aimed piece without using a drop', () {
      final game = GameSession(level: kLevels[0]);
      final next = game.upcoming.first;
      expect(game.useBooster(Booster.swap), isTrue);
      expect(game.current, same(next));
      expect(game.useBooster(Booster.bomb), isTrue);
      expect(game.current.special, Special.bomb);
      expect(game.useBooster(Booster.bomb), isFalse);
      expect(game.piecesUsed, 0);
    });

    test('the daily puzzle allows no boosters', () {
      final game = GameSession(mode: GameMode.daily);
      expect(game.useBooster(Booster.swap), isFalse);
    });

    test('revive clears the top once', () {
      final game = GameSession(seed: 3);
      flood(game);
      game.current = const Piece(1, 3);
      game.drop();
      game.runUntilSettled();
      expect(game.status, GameStatus.lost);
      game.revive();
      expect(game.status, GameStatus.playing);
      game.runUntilSettled();
      expect(game.world.topSandRow, greaterThanOrEqualTo(kReviveRow));
      expect(game.canDrop, isTrue);
      flood(game);
      game.drop();
      game.runUntilSettled();
      expect(game.status, GameStatus.lost);
      expect(game.canRevive, isFalse);
    });

    test('revive hands out pieces when a level ran out', () {
      final game = GameSession(level: kLevels[0]);
      game.piecesUsed = kLevels[0].pieces - 1;
      game.moveTo(0);
      game.current = const Piece(1, 2);
      game.drop();
      game.runUntilSettled();
      expect(game.endReason, EndReason.outOfPieces);
      game.revive();
      expect(game.piecesLeft, kRevivePieces);
    });
  });

  test('ads are spaced out', () {
    final pacer = AdPacer(every: 2);
    final noon = DateTime(2026, 12, 27, 12);
    pacer.gameFinished();
    expect(pacer.due(noon), isFalse);
    pacer.gameFinished();
    expect(pacer.due(noon), isTrue);
    pacer.shown(noon);
    pacer
      ..gameFinished()
      ..gameFinished();
    expect(pacer.due(noon.add(const Duration(minutes: 1))), isFalse);
    expect(pacer.due(noon.add(const Duration(minutes: 3))), isTrue);
  });

  group('reminders', () {
    test('one each evening for a week, none today', () {
      final list = planReminders(DateTime(2026, 12, 29, 8));
      expect(list, hasLength(7));
      expect(list.first.at, DateTime(2026, 12, 30, kReminderHour));
      expect(list.last.at, DateTime(2027, 1, 5, kReminderHour));
      expect(list.map((r) => r.id).toSet(), hasLength(7));
    });

    test('permission is asked only on the first launch', () async {
      final storage = await load();
      await notifier.start(storage);
      await notifier.start(storage);
      expect(notifier.asked, 1);
      expect(notifier.planned, hasLength(7));
      await storage.setNotify(false);
      await notifier.refresh(storage);
      expect(notifier.planned, isEmpty);
    });

    test('nothing is planned without permission', () async {
      notifier.grant = false;
      final storage = await load();
      await notifier.start(storage);
      expect(notifier.planned, isEmpty);
    });
  });

  group('screens', () {
    testWidgets('shop sells boosters and themes', (tester) async {
      final storage = await start(tester, {'coins': 400});
      await press(tester, 'MAĞAZA');
      await press(tester, 'REKLAM İZLE');
      expect(storage.coins, 400 + kAdCoins);
      expect(storage.adsLeft(dayNumber(DateTime.now())), kAdsPerDay - 1);
      await press(tester, 'BOMBA satın al');
      expect(storage.boosters(Booster.bomb), Booster.bomb.gift + 1);
      await press(tester, 'Neon temasını satın al');
      expect(storage.themeId, 'neon');
      expect(storage.coins, 400 + kAdCoins - Booster.bomb.price - 300);
      expect(tester.takeException(), isNull);
    });

    testWidgets('stars still open their themes', (tester) async {
      final storage = await start(
        tester,
        {for (var i = 1; i <= 5; i++) 'stars_$i': 3},
      );
      await press(tester, 'MAĞAZA');
      await press(tester, 'Tema Neon');
      expect(storage.themeId, 'neon');
    });

    testWidgets('the daily reward is claimed in the missions screen', (
      tester,
    ) async {
      final storage = await start(tester);
      await press(tester, 'GÖREVLER (!)');
      await press(tester, 'ÖDÜLÜ AL');
      expect(storage.coins, kStartCoins + kDailyRewards[0]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('boosters are used in a game and bought when out', (
      tester,
    ) async {
      final storage = await start(tester, {'booster_bomb': 0});
      await press(tester, 'KLASİK');
      await tester.tap(find.byKey(const Key('booster_swap')));
      await frames(tester, 5);
      expect(storage.boosters(Booster.swap), Booster.swap.gift - 1);
      await tester.tap(find.byKey(const Key('booster_bomb')));
      await frames(tester, 5);
      await press(tester, 'AL: ${Booster.bomb.price} ALTIN');
      expect(sessionOf(tester).current.special, Special.bomb);
      expect(storage.coins, kStartCoins - Booster.bomb.price);
      expect(storage.boosters(Booster.bomb), 0);
    });

    testWidgets('an ad gives a second chance and coins are paid once', (
      tester,
    ) async {
      final storage = await start(tester);
      await press(tester, 'KLASİK');
      final game = sessionOf(tester)..score = 400;
      flood(game);
      game.current = const Piece(1, 3);
      await tester.tap(find.bySemanticsLabel('BIRAK'));
      await frames(tester, kBurnSteps + 80);
      final paid = storage.coins - kStartCoins;
      expect(paid, greaterThanOrEqualTo(10));

      await press(tester, 'DEVAM ET (REKLAM)');
      expect(game.status, GameStatus.playing);
      expect(find.bySemanticsLabel('YENİDEN OYNA'), findsNothing);
      await frames(tester, 200);

      flood(game);
      // The dealt piece differs from run to run and so would the time it pours.
      game.current = const Piece(1, 3);
      await tester.tap(find.bySemanticsLabel('BIRAK'));
      await frames(tester, kBurnSteps + 80);
      expect(game.status, GameStatus.lost);
      expect(find.bySemanticsLabel('DEVAM ET (REKLAM)'), findsNothing);
      final total = storage.coins - kStartCoins;
      expect(total, scoreCoins(game.score));

      await press(tester, '2 KAT ALTIN (REKLAM)');
      expect(storage.coins - kStartCoins, total * 2);
      await press(tester, 'MENÜ');
      expect(ads.between, 1);
      expect(storage.tally(Tally.games, dayNumber(DateTime.now())), 1);
    });

    testWidgets('new screens fit a small phone', (tester) async {
      await start(tester, const {}, const Size(320, 560));
      for (final label in ['MAĞAZA', 'GÖREVLER (!)']) {
        await press(tester, label);
        expect(tester.takeException(), isNull);
        await press(tester, 'Ana menü');
      }
      await press(tester, 'KLASİK');
      expect(tester.takeException(), isNull);
    });
  });
}
