import 'dart:async';

import 'package:flutter/material.dart';

import '../game/achievements.dart';
import '../game/session.dart';
import '../l10n.dart';
import '../services/ads.dart';
import '../services/notifier.dart';
import '../services/sfx.dart';
import '../services/storage.dart';
import 'game_screen.dart';
import 'widgets.dart';

/// Time attack, the daily puzzle and relax mode.
class ModesScreen extends StatefulWidget {
  const ModesScreen({super.key, required this.storage});

  final Storage storage;

  @override
  State<ModesScreen> createState() => _ModesScreenState();
}

class _ModesScreenState extends State<ModesScreen> {
  Future<void> _play(GameMode mode) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => GameScreen(storage: widget.storage, mode: mode),
    ));
    if (mounted) setState(() {});
  }

  Widget _mode(String label, String description, String note, GameMode mode) =>
      GameCard(
        child: Column(
          children: [
            GameButton(label: label, onTap: () => _play(mode)),
            const SizedBox(height: 8),
            OutlineText(description, size: 15),
            if (note.isNotEmpty) ...[
              const SizedBox(height: 4),
              OutlineText(note, size: 15, color: kGold),
            ],
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final storage = widget.storage;
    final today = storage.dailyScore(dayNumber(DateTime.now()));
    return GamePage(
      say('MODLAR', 'MODES'),
      children: [
        _mode(
          say('ZAMANA KARŞI', 'TIME ATTACK'),
          say('90 saniyede en yüksek skoru yap.',
              'Score as much as you can in 90 seconds.'),
          say('En iyi: ${storage.bestTimeScore}',
              'Best: ${storage.bestTimeScore}'),
          GameMode.timeAttack,
        ),
        _mode(
          say('GÜNLÜK GÖREV', 'DAILY PUZZLE'),
          say('Herkese aynı 40 blok. Her gün yenisi.',
              'The same 40 blocks for everyone. New every day.'),
          today == null
              ? say('Bugün henüz oynamadın', 'Not played today')
              : say('Bugün: $today', 'Today: $today'),
          GameMode.daily,
        ),
        _mode(
          say('RAHAT MOD', 'RELAX'),
          say('Süre yok, oyun bitmez. Kum dolunca taban açılır.',
              'No timer, no game over. A full floor opens.'),
          '',
          GameMode.relax,
        ),
      ],
    );
  }
}

class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key, required this.storage});

  final Storage storage;

  @override
  Widget build(BuildContext context) {
    final owned = storage.achievements;
    final progress = storage.progress();
    return GamePage(
      say('BAŞARIMLAR', 'AWARDS'),
      children: [
        OutlineText('${owned.length}/${kAchievements.length}', size: 18),
        const SizedBox(height: 10),
        for (final a in kAchievements)
          GameCard(
            highlight: owned.contains(a.id),
            child: Row(
              children: [
                Art(
                  owned.contains(a.id) ? 'ic_trophy' : 'ic_lock',
                  width: 34,
                  height: 34,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      OutlineText(
                        tr(a.name),
                        size: 18,
                        color: owned.contains(a.id) ? kGold : Colors.white,
                        align: TextAlign.left,
                      ),
                      OutlineText(
                        tr(a.description),
                        size: 14,
                        align: TextAlign.left,
                      ),
                    ],
                  ),
                ),
                // Combos are judged within one game, so they have no tally.
                if (!owned.contains(a.id) && a.target > 1 && a.of(progress) > 0)
                  OutlineText('${a.of(progress)}/${a.target}', size: 14),
              ],
            ),
          ),
      ],
    );
  }
}

/// Sound, music, vibration, reminders and ad consent.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.storage});

  final Storage storage;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Future<void> _setNotify(bool on) async {
    await widget.storage.setNotify(on);
    // Switching on asks again in case the first answer was no.
    if (on) await Notifier.instance.requestPermission();
    await Notifier.instance.refresh(widget.storage);
  }

  Widget _switch(String name, bool on, void Function(bool) set) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Center(
          child: GameButton(
            label:
                '$name: ${on ? say('AÇIK', 'ON') : say('KAPALI', 'OFF')}',
            onTap: () => setState(() => set(!on)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final storage = widget.storage;
    return GamePage(
      say('AYARLAR', 'SETTINGS'),
      children: [
        _switch(say('SES', 'SOUND'), storage.soundOn, (on) {
          Sfx.enabled = on;
          unawaited(storage.setSound(on));
        }),
        _switch(say('MÜZİK', 'MUSIC'), storage.musicOn, (on) {
          Sfx.musicOn = on;
          unawaited(storage.setMusic(on));
        }),
        _switch(say('TİTREŞİM', 'VIBRATION'), storage.vibrationOn, (on) {
          Sfx.vibration = on;
          unawaited(storage.setVibration(on));
        }),
        _switch(say('BİLDİRİM', 'REMINDERS'), storage.notifyOn, (on) {
          unawaited(_setNotify(on));
        }),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Center(
            child: GameButton(
              label: say('DİL: TÜRKÇE', 'LANGUAGE: ENGLISH'),
              onTap: () {
                setState(() => english = !english);
                unawaited(storage.setLanguage(english ? 'en' : 'tr'));
                // Planned reminders are rewritten in the new language.
                unawaited(Notifier.instance.refresh(storage));
              },
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Center(
            child: GameButton(
              label: say('GİZLİLİK', 'PRIVACY'),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const PrivacyScreen(),
              )),
            ),
          ),
        ),
        if (Ads.instance.hasPrivacyOptions)
          Center(
            child: GameButton(
              label: say('REKLAM İZNİ', 'AD CONSENT'),
              onTap: () => unawaited(Ads.instance.showPrivacyOptions()),
            ),
          ),
      ],
    );
  }
}

/// The privacy policy, readable without leaving the game. Google Play asks for
/// it inside the app; keep it in step with docs/gizlilik.md.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  Widget _part(String title, String body) => GameCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OutlineText(title, size: 18, color: kGold),
            const SizedBox(height: 8),
            Text(
              body,
              style: const TextStyle(color: Colors.white, fontSize: 15),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => GamePage(
        say('GİZLİLİK', 'PRIVACY'),
        children: [
          _part(
            'DUNE DROP PUZZLE',
            say(
                'Oyun hesap açtırmaz. Skorların, altınların ve ayarların yalnızca '
                    'cihazında tutulur ve uygulamayı kaldırınca silinir. '
                    'Android yedeklemesi açıksa cihaz yedeğine girebilir.',
                'The game needs no account. Scores, coins and settings are kept '
                    'on your device only and are deleted when you uninstall. '
                    'They may be part of your device backup if Android backup '
                    'is on.'),
          ),
          _part(
            say('REKLAMLAR', 'ADS'),
            say(
                'Reklamları Google AdMob gösterir. AdMob reklam kimliği, IP '
                    'adresi, cihaz bilgisi ve reklamla etkileşim gibi verileri '
                    'toplayıp işleyebilir. Gereken bölgelerde izin sorulur. '
                    'Reklam kimliğini Android ayarlarından silebilirsin.\n'
                    'policies.google.com/technologies/partner-sites',
                'Ads are shown by Google AdMob, which may collect and process '
                    'data such as the advertising ID, IP address, device '
                    'information and ad interactions. Consent is asked where '
                    'required. You can delete the advertising ID in Android '
                    'settings.\n'
                    'policies.google.com/technologies/partner-sites'),
          ),
          _part(
            say('SATIN ALMA VE BİLDİRİM', 'PURCHASES AND REMINDERS'),
            say(
                'Satın alımı Google Play yürütür; ödeme bilgilerin uygulamaya '
                    'gelmez. Hatırlatmalar cihazında planlanır ve veri '
                    'göndermez.',
                'Purchases are handled by Google Play; the app never sees '
                    'payment details. Reminders are planned on your device and '
                    'send no data.'),
          ),
          _part(
            say('İLETİŞİM', 'CONTACT'),
            'github.com/Enessalman23/Tetris/issues',
          ),
        ],
      );
}
