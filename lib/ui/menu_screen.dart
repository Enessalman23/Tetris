import 'dart:async';

import 'package:flutter/material.dart';

import '../game/session.dart';
import '../services/storage.dart';
import 'extra_screens.dart';
import 'game_screen.dart';
import 'level_screen.dart';
import 'rewards_screen.dart';
import 'shop_screen.dart';
import 'widgets.dart';

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key, required this.storage});

  final Storage storage;

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  Future<void> _go(Widget screen) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => screen));
    if (mounted) setState(() {});
  }

  void _howTo() {
    unawaited(showDialog<void>(
      context: context,
      builder: (context) => GamePanel(
        children: [
          const OutlineText('NASIL OYNANIR', size: 22, color: kGold),
          const SizedBox(height: 12),
          const OutlineText(
            'Bloğu parmağınla sürükle, bırakınca kuma dönüşür.\n\n'
            'Sıradaki 3 bloğa bakıp yerini planla.\n\n'
            'Art arda patlatırsan kombo puanı katlanır.\n\n'
            'BOMBA uçurur, SU düzleştirir, GÖKKUŞAĞI her renge uyar.\n\n'
            'BUZ sonradan çözülür, ASİT kumu ve tahtayı eritir.\n\n'
            'Aynı renk kum sol duvardan sağ duvara ulaşınca patlar.\n\n'
            'Kum kırmızı çizgiyi geçerse oyun biter.\n\n'
            'Güçlendiricileri mağazadan altınla alırsın.',
            size: 16,
          ),
          const SizedBox(height: 16),
          GameButton(
            label: 'ANLADIM',
            onTap: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Background(
        'bg_menu',
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: CoinBadge(widget.storage.coins),
                    ),
                  ),
                  AnimatedBuilder(
                    animation: _float,
                    builder: (_, child) => Transform.translate(
                      offset: Offset(
                        0,
                        Curves.easeInOut.transform(_float.value) * 10 - 5,
                      ),
                      child: child,
                    ),
                    child: const Art('emblem', width: 120, height: 120),
                  ),
                  const OutlineText('KUM SELİ', size: 52, color: kGold),
                  const SizedBox(height: 16),
                  GameButton(
                    label: 'KLASİK',
                    icon: 'ic_play',
                    onTap: () => _go(GameScreen(storage: widget.storage)),
                  ),
                  const SizedBox(height: 10),
                  GameButton(
                    label: 'CHALLENGE',
                    icon: 'ic_trophy',
                    onTap: () => _go(LevelScreen(storage: widget.storage)),
                  ),
                  const SizedBox(height: 10),
                  GameButton(
                    label: 'MODLAR',
                    onTap: () => _go(ModesScreen(storage: widget.storage)),
                  ),
                  const SizedBox(height: 10),
                  GameButton(
                    label: 'MAĞAZA',
                    icon: 'ic_shop',
                    onTap: () => _go(ShopScreen(storage: widget.storage)),
                  ),
                  const SizedBox(height: 10),
                  GameButton(
                    // A mark when a reward is waiting to be picked up.
                    label: widget.storage.hasGifts(dayNumber(DateTime.now()))
                        ? 'GÖREVLER (!)'
                        : 'GÖREVLER',
                    icon: 'ic_star',
                    onTap: () => _go(RewardsScreen(storage: widget.storage)),
                  ),
                  const SizedBox(height: 10),
                  GameButton(
                    label: 'BAŞARIMLAR',
                    onTap: () => _go(AchievementsScreen(storage: widget.storage)),
                  ),
                  const SizedBox(height: 10),
                  GameButton(
                    label: 'AYARLAR',
                    icon: 'ic_sound',
                    onTap: () => _go(SettingsScreen(storage: widget.storage)),
                  ),
                  const SizedBox(height: 10),
                  GameButton(label: 'NASIL OYNANIR', onTap: _howTo),
                  const SizedBox(height: 18),
                  OutlineText('En iyi: ${widget.storage.bestScore}', size: 18),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
