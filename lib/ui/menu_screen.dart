import 'dart:async';

import 'package:flutter/material.dart';

import '../game/session.dart';
import '../services/sfx.dart';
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
    final gifts = widget.storage.hasGifts(dayNumber(DateTime.now()));
    return Scaffold(
      body: Background(
        'bg_menu',
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _HelpButton(onTap: _howTo),
                        CoinBadge(widget.storage.coins),
                      ],
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedBuilder(
                        animation: _float,
                        builder: (_, child) => Transform.translate(
                          offset: Offset(
                            0,
                            Curves.easeInOut.transform(_float.value) * 10 - 5,
                          ),
                          child: child,
                        ),
                        child: const Art('emblem', width: 150, height: 150),
                      ),
                      const OutlineText('DUNE DROP', size: 52, color: kGold),
                      const OutlineText('PUZZLE', size: 52, color: kGold),
                      const SizedBox(height: 28),
                      GameButton(
                        label: 'KLASİK',
                        icon: 'ic_play',
                        width: 290,
                        height: 88,
                        fontSize: 30,
                        onTap: () => _go(GameScreen(storage: widget.storage)),
                      ),
                      const SizedBox(height: 14),
                      GameButton(
                        label: 'CHALLENGE',
                        icon: 'ic_trophy',
                        onTap: () => _go(LevelScreen(storage: widget.storage)),
                      ),
                      const SizedBox(height: 14),
                      GameButton(
                        label: 'MODLAR',
                        onTap: () => _go(ModesScreen(storage: widget.storage)),
                      ),
                      const SizedBox(height: 14),
                      OutlineText(
                        'En iyi: ${widget.storage.bestScore}',
                        size: 18,
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 20, 12, 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _MenuTile(
                          label: 'MAĞAZA',
                          icon: 'ic_shop',
                          onTap: () =>
                              _go(ShopScreen(storage: widget.storage)),
                        ),
                        _MenuTile(
                          label: 'GÖREVLER',
                          icon: 'ic_star',
                          // A dot when a reward is waiting to be picked up.
                          marked: gifts,
                          onTap: () =>
                              _go(RewardsScreen(storage: widget.storage)),
                        ),
                        _MenuTile(
                          label: 'BAŞARIMLAR',
                          icon: 'ic_medal',
                          onTap: () =>
                              _go(AchievementsScreen(storage: widget.storage)),
                        ),
                        _MenuTile(
                          label: 'AYARLAR',
                          icon: 'ic_gear',
                          onTap: () =>
                              _go(SettingsScreen(storage: widget.storage)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Round corner button that opens the rules.
class _HelpButton extends StatelessWidget {
  const _HelpButton({required this.onTap});

  final VoidCallback onTap;

  void _tap() {
    Sfx.play('click');
    onTap();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        label: 'NASIL OYNANIR',
        excludeSemantics: true,
        onTap: _tap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _tap,
          child: Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: kPanelFill,
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFB8863B), width: 2),
            ),
            child: const OutlineText('?', size: 24, color: kGold),
          ),
        ),
      );
}

/// One of the small shortcuts along the bottom of the menu.
class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.label,
    required this.icon,
    required this.onTap,
    this.marked = false,
  });

  final String label;
  final String icon;
  final VoidCallback onTap;
  final bool marked;

  void _tap() {
    Sfx.play('click');
    onTap();
  }

  @override
  Widget build(BuildContext context) => Flexible(
        child: Semantics(
          container: true,
          button: true,
          label: marked ? '$label (!)' : label,
          excludeSemantics: true,
          onTap: _tap,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _tap,
            child: Container(
              width: 86,
              height: 78,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: kPanelFill,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFB8863B), width: 2),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Art(icon, width: 36, height: 36),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: OutlineText(label, size: 13),
                        ),
                      ],
                    ),
                  ),
                  if (marked)
                    Positioned(
                      top: -10,
                      right: -10,
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE5484D),
                          shape: BoxShape.circle,
                          border: Border.all(color: kInk, width: 2),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
}
