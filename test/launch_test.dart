import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kum_seli/game/achievements.dart';
import 'package:kum_seli/game/economy.dart';
import 'package:kum_seli/game/level.dart';
import 'package:kum_seli/game/levels.dart';
import 'package:kum_seli/game/reminders.dart';
import 'package:kum_seli/game/session.dart';
import 'package:kum_seli/l10n.dart';
import 'package:kum_seli/main.dart';
import 'package:kum_seli/services/purchases.dart';
import 'package:kum_seli/services/storage.dart';
import 'package:kum_seli/ui/extra_screens.dart';
import 'package:kum_seli/ui/game_screen.dart';
import 'package:kum_seli/ui/loading_screen.dart';
import 'package:kum_seli/ui/menu_screen.dart';
import 'package:kum_seli/ui/themes.dart';
import 'package:kum_seli/ui/tutorial.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeStore extends Purchases {
  FakeStore(this.storage) {
    price.value = '₺49,99';
  }

  final Storage storage;

  @override
  Future<void> buyRemoveAds() async {
    await storage.setAdsRemoved();
    changes.value++;
  }
}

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

Future<void> press(WidgetTester tester, String label) async {
  final button = find.bySemanticsLabel(label);
  await tester.ensureVisible(button);
  await frames(tester, 3);
  await tester.tap(button);
  await frames(tester);
}

void main() {
  tearDown(() {
    english = false;
    Purchases.instance = Purchases();
  });

  test('every text in the game tables has an English version', () {
    final texts = [
      ...kChapterNames,
      for (final level in kLevels) ...[level.name, ?level.hint],
      ...kColorNames.skip(1),
      for (final b in Booster.values) ...[b.label, b.description],
      for (var day = 20270101; day < 20270115; day++)
        for (final m in missionsOf(day)) m.text,
      for (final a in kAchievements) ...[a.name, a.description],
      for (final theme in kThemes) theme.name,
      for (var combo = 2; combo < 7; combo++) praiseFor(combo)!,
      for (final stage in kClassicStages) stage.message,
      for (final r in planReminders(DateTime(2027))) ...[r.title, r.body],
    ];
    expect(texts.where((t) => !kEnglish.containsKey(t)).toSet(), isEmpty);
  });

  testWidgets('the game opens on a loading screen, then the menu', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await Storage.load();
    var ready = 0;
    await tester.pumpWidget(KumSeliApp(
      storage: storage,
      loading: true,
      onReady: () => ready++,
    ));
    await frames(tester, 10);
    expect(find.byType(LoadingScreen), findsOneWidget);
    expect(find.byType(MenuScreen), findsNothing);
    expect(ready, 0);

    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(MenuScreen), findsOneWidget);
    expect(find.byType(LoadingScreen), findsNothing);
    expect(ready, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the language can be switched and is remembered', (tester) async {
    final storage = await start(tester);
    await press(tester, 'AYARLAR');
    await press(tester, 'DİL: TÜRKÇE');
    expect(storage.language, 'en');
    expect(find.bySemanticsLabel('LANGUAGE: ENGLISH'), findsOneWidget);

    await press(tester, 'Home');
    expect(find.bySemanticsLabel('CLASSIC'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the privacy policy can be read inside the game', (tester) async {
    await start(tester);
    await press(tester, 'AYARLAR');
    await press(tester, 'GİZLİLİK');
    expect(find.byType(PrivacyScreen), findsOneWidget);
    expect(find.textContaining('Google AdMob'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the first game teaches until a row is blasted', (tester) async {
    await start(tester);
    await press(tester, 'KLASİK');
    expect(
      tester.widget<TutorialOverlay>(find.byType(TutorialOverlay)).step,
      0,
    );
    await press(tester, 'BIRAK');
    await frames(tester, 90);
    expect(
      tester.widget<TutorialOverlay>(find.byType(TutorialOverlay)).step,
      1,
    );
  });

  testWidgets('someone who has played before is not taught', (tester) async {
    await start(tester, {'total_clears': 4});
    await press(tester, 'KLASİK');
    expect(find.byType(GameScreen), findsOneWidget);
    expect(find.byType(TutorialOverlay), findsNothing);
  });

  testWidgets('buying removes the offer and the ads', (tester) async {
    final storage = await start(tester);
    Purchases.instance = FakeStore(storage);
    await press(tester, 'MAĞAZA');
    expect(storage.adsRemoved, isFalse);
    await press(tester, 'KALDIR: ₺49,99');
    expect(storage.adsRemoved, isTrue);
    expect(
      find.text('Reklamlar kaldırıldı. Teşekkürler!', skipOffstage: false),
      findsWidgets,
    );
  });
}
