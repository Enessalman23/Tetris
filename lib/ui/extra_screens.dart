import 'dart:async';

import 'package:flutter/material.dart';

import '../game/achievements.dart';
import '../game/session.dart';
import '../services/sfx.dart';
import '../services/storage.dart';
import 'game_screen.dart';
import 'themes.dart';
import 'widgets.dart';

/// A screen with a title, a way back and scrolling content.
class _Page extends StatelessWidget {
  const _Page(this.title, {required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Background(
          'bg_map',
          dim: 0.55,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    IconArtButton(
                      icon: 'ic_home',
                      label: 'Ana menü',
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    Expanded(
                      child: OutlineText(title, size: 26, color: kGold),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  children: children,
                ),
              ),
            ],
          ),
        ),
      );
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.highlight = false});

  final Widget child;
  final bool highlight;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: kPanelFill,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: highlight ? kGold : const Color(0xFF6B4A33),
            width: 3,
          ),
        ),
        child: child,
      );
}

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
      _Card(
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
    return _Page(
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
    return _Page(
      'BAŞARIMLAR',
      children: [
        OutlineText('${owned.length}/${kAchievements.length}', size: 18),
        const SizedBox(height: 10),
        for (final a in kAchievements)
          _Card(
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

/// Sound, music, vibration and the colour theme.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.storage});

  final Storage storage;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Widget _switch(String name, bool on, void Function(bool) set) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Center(
          child: GameButton(
            label: '$name: ${on ? 'AÇIK' : 'KAPALI'}',
            onTap: () => setState(() => set(!on)),
          ),
        ),
      );

  Widget _theme(GameTheme theme) {
    final storage = widget.storage;
    final open = storage.totalStars >= theme.stars;
    final chosen = storage.themeId == theme.id;
    void choose() {
      Sfx.play('click');
      setState(() {
        applyTheme(theme);
        unawaited(storage.setTheme(theme.id));
      });
    }

    return Semantics(
      button: true,
      enabled: open,
      selected: chosen,
      label: 'Tema ${theme.name}',
      excludeSemantics: true,
      onTap: open ? choose : null,
      child: GestureDetector(
        onTap: open ? choose : null,
        child: _Card(
          highlight: chosen,
          child: Row(
            children: [
              Expanded(
                child: OutlineText(
                  open ? theme.name : '${theme.name} (${theme.stars} yıldız)',
                  size: 18,
                  align: TextAlign.left,
                ),
              ),
              if (!open) const Art('ic_lock', width: 22, height: 22),
              for (final color in theme.sand)
                Container(
                  width: 18,
                  height: 18,
                  margin: const EdgeInsets.only(left: 4),
                  color: color.withValues(alpha: open ? 1 : 0.35),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final storage = widget.storage;
    return _Page(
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
        const SizedBox(height: 12),
        const OutlineText('TEMA', size: 20, color: kGold),
        const SizedBox(height: 8),
        for (final theme in kThemes) _theme(theme),
      ],
    );
  }
}
