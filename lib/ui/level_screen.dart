import 'package:flutter/material.dart';

import '../game/level.dart';
import '../game/levels.dart';
import '../l10n.dart';
import '../services/sfx.dart';
import '../services/storage.dart';
import 'game_screen.dart';
import 'widgets.dart';

/// The challenge map.
class LevelScreen extends StatefulWidget {
  const LevelScreen({super.key, required this.storage});

  final Storage storage;

  @override
  State<LevelScreen> createState() => _LevelScreenState();
}

class _LevelScreenState extends State<LevelScreen> {
  Future<void> _open(LevelDef level) async {
    Sfx.play('click');
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => GameScreen(storage: widget.storage, level: level),
    ));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final total = kLevels.fold<int>(
      0,
      (sum, l) => sum + widget.storage.starsOf(l.id),
    );
    return Scaffold(
      body: Background(
        'bg_map',
        dim: 0.45,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  IconArtButton(
                    icon: 'ic_home',
                    label: say('Ana menü', 'Home'),
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const Expanded(
                    child: OutlineText('CHALLENGE', size: 28, color: kGold),
                  ),
                  const Art('ic_star', width: 24, height: 24),
                  const SizedBox(width: 4),
                  OutlineText('$total/${kLevels.length * 3}', size: 16),
                ],
              ),
            ),
            Expanded(
              child: CustomScrollView(
                slivers: [
                  for (var c = 0; c < kChapterNames.length; c++) ...[
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                        child: OutlineText(
                          say('${c + 1}. Bölüm: ${kChapterNames[c]}',
                              'Chapter ${c + 1}: ${tr(kChapterNames[c])}'),
                          size: 20,
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      sliver: SliverGrid.count(
                        crossAxisCount: 5,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        childAspectRatio: 0.8,
                        children: [
                          for (final level
                              in kLevels.skip(c * 10).take(10))
                            _node(level),
                        ],
                      ),
                    ),
                  ],
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _node(LevelDef level) {
    final open = widget.storage.isUnlocked(level.id);
    final stars = widget.storage.starsOf(level.id);
    return Semantics(
      button: true,
      enabled: open,
      label: say('Seviye ${level.id}: ${level.name}',
          'Level ${level.id}: ${tr(level.name)}'),
      excludeSemantics: true,
      onTap: open ? () => _open(level) : null,
      child: GestureDetector(
        key: Key('level_${level.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: open ? () => _open(level) : null,
        child: Container(
          decoration: BoxDecoration(
            color: open ? const Color(0xF0A8652C) : kPanelFill,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: stars > 0 ? kGold : const Color(0xFF6B4A33),
              width: 3,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (open)
                OutlineText('${level.id}', size: 24)
              else
                const Art('ic_lock', width: 30, height: 30),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < 3; i++)
                    Opacity(
                      opacity: i < stars ? 1 : 0.2,
                      child: const Art('ic_star', width: 14, height: 14),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
