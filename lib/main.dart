import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'services/ads.dart';
import 'services/notifier.dart';
import 'services/sfx.dart';
import 'services/storage.dart';
import 'ui/menu_screen.dart';
import 'ui/themes.dart';
import 'ui/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final android = defaultTargetPlatform == TargetPlatform.android && !kIsWeb;
  if (android) {
    Ads.instance = AdMobAds();
    Notifier.instance = LocalNotifier();
  }
  await start();
}

/// Runs the game with whatever ads and notifications are set; the device
/// test calls this so no system dialog gets in its way.
Future<void> start() async {
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky));
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      ['Jersey 10'],
      await rootBundle.loadString('assets/fonts/OFL.txt'),
    );
  });
  final storage = await Storage.load();
  Sfx.enabled = storage.soundOn;
  Sfx.vibration = storage.vibrationOn;
  Sfx.musicOn = storage.musicOn;
  unawaited(Sfx.init());
  runApp(KumSeliApp(storage: storage));
  unawaited(_askPermissions(storage));
}

/// One dialog after the other: notifications first, then ad consent.
Future<void> _askPermissions(Storage storage) async {
  await Notifier.instance.start(storage);
  try {
    await Ads.instance.init();
  } catch (error) {
    debugPrint('Ads: $error');
  }
}

class KumSeliApp extends StatefulWidget {
  const KumSeliApp({super.key, required this.storage});

  final Storage storage;

  @override
  State<KumSeliApp> createState() => _KumSeliAppState();
}

class _KumSeliAppState extends State<KumSeliApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    applyTheme(kThemes.firstWhere(
      (theme) => theme.id == widget.storage.themeId,
      orElse: () => kThemes.first,
    ));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    Sfx.foreground = state == AppLifecycleState.resumed;
    // Leaving the game: count the week of reminders from now.
    if (state == AppLifecycleState.paused) {
      unawaited(Notifier.instance.refresh(widget.storage));
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Dune Drop Puzzle',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          fontFamily: 'Pixel',
          scaffoldBackgroundColor: const Color(0xFF171020),
        ),
        home: MenuScreen(storage: widget.storage),
      );
}
