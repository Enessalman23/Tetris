import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'services/sfx.dart';
import 'services/storage.dart';
import 'ui/menu_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
  unawaited(Sfx.init());
  runApp(KumSeliApp(storage: storage));
}

class KumSeliApp extends StatelessWidget {
  const KumSeliApp({super.key, required this.storage});

  final Storage storage;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Kum Seli',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          fontFamily: 'Pixel',
          scaffoldBackgroundColor: const Color(0xFF171020),
        ),
        home: MenuScreen(storage: storage),
      );
}
