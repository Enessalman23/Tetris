import 'dart:async';

import 'package:flutter/material.dart';

import '../game/achievements.dart';
import '../game/session.dart';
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
      'MODLAR',
      children: [
        _mode(
          'ZAMANA KARŞI',
          '90 saniyede en yüksek skoru yap.',
          'En iyi: ${storage.bestTimeScore}',
          GameMode.timeAttack,
        ),
        _mode(
          'GÜNLÜK GÖREV',
          'Herkese aynı 40 blok. Her gün yenisi.',
          today == null ? 'Bugün henüz oynamadın' : 'Bugün: $today',
          GameMode.daily,
        ),
        _mode(
          'RAHAT MOD',
          'Süre yok, oyun bitmez. Kum dolunca taban açılır.',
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
      'BAŞARIMLAR',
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
                        a.name,
                        size: 18,
                        color: owned.contains(a.id) ? kGold : Colors.white,
                        align: TextAlign.left,
                      ),
                      OutlineText(
                        a.description,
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
            label: '$name: ${on ? 'AÇIK' : 'KAPALI'}',
            onTap: () => setState(() => set(!on)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final storage = widget.storage;
    return GamePage(
      'AYARLAR',
      children: [
        _switch('SES', storage.soundOn, (on) {
          Sfx.enabled = on;
          unawaited(storage.setSound(on));
        }),
        _switch('MÜZİK', storage.musicOn, (on) {
          Sfx.musicOn = on;
          unawaited(storage.setMusic(on));
        }),
        _switch('TİTREŞİM', storage.vibrationOn, (on) {
          Sfx.vibration = on;
          unawaited(storage.setVibration(on));
        }),
        _switch('BİLDİRİM', storage.notifyOn, (on) {
          unawaited(_setNotify(on));
        }),
        if (Ads.instance.hasPrivacyOptions)
          Center(
            child: GameButton(
              label: 'REKLAM İZNİ',
              onTap: () => unawaited(Ads.instance.showPrivacyOptions()),
            ),
          ),
      ],
    );
  }
}
