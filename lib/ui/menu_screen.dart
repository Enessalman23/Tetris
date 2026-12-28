import 'dart:async';

import 'package:flutter/material.dart';

import '../game/session.dart';
import '../l10n.dart';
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
    unawaited(
      showDialog<void>(
        context: context,
        builder: (context) => GamePanel(
          children: [
            OutlineText(
              say('NASIL OYNANIR', 'HOW TO PLAY'),
              size: 22,
              color: kGold,
            ),
            const SizedBox(height: 12),
            OutlineText(
              say(
                'Bloğu parmağınla sürükle, bırakınca kuma dönüşür.\n\n'
                    'Sıradaki 3 bloğa bakıp yerini planla.\n\n'
                    'Art arda patlatırsan kombo puanı katlanır.\n\n'
                    'BOMBA uçurur, SU düzleştirir, GÖKKUŞAĞI her renge uyar.\n\n'
                    'BUZ sonradan çözülür, ASİT kumu ve tahtayı eritir.\n\n'
                    'Aynı renk kum sol duvardan sağ duvara ulaşınca patlar.\n\n'
                    'Kum kırmızı çizgiyi geçerse oyun biter.\n\n'
                    'Güçlendiricileri mağazadan altınla alırsın.',
                'Drag a block with your finger; let go and it turns to sand.\n\n'
                    'Plan with the next 3 blocks.\n\n'
                    'Blasts in a row multiply your points.\n\n'
                    'BOMB blows up, WATER levels, RAINBOW matches every colour.\n\n'
                    'ICE melts later, ACID eats sand and wood.\n\n'
                    'One colour from the left wall to the right blows up.\n\n'
                    'Sand above the red line ends the game.\n\n'
                    'Buy boosters with coins in the shop.',
              ),
              size: 16,
            ),
            const SizedBox(height: 16),
            GameButton(
              label: say('ANLADIM', 'GOT IT'),
              onTap: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gifts = widget.storage.hasGifts(dayNumber(DateTime.now()));
    return Scaffold(
      body: Background(
        'bg_menu',
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Short phones get a smaller head, so every mode stays in view.
            final short = constraints.maxHeight < 720;
            final title = short ? 34.0 : 52.0;
            final gap = short ? 8.0 : 14.0;
            return SingleChildScrollView(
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
                          child: Art(
                            'emblem',
                            width: short ? 72 : 150,
                            height: short ? 72 : 150,
                          ),
                        ),
                        OutlineText('DUNE DROP', size: title, color: kGold),
                        OutlineText('PUZZLE', size: title, color: kGold),
                        SizedBox(height: short ? 10 : 28),
                        GameButton(
                          label: say('KLASİK', 'CLASSIC'),
                          icon: 'ic_play',
                          width: 290,
                          height: short ? 68 : 88,
                          fontSize: short ? 26 : 30,
                          onTap: () => _go(GameScreen(storage: widget.storage)),
                        ),
                        SizedBox(height: gap),
                        GameButton(
                          label: 'CHALLENGE',
                          icon: 'ic_trophy',
                          onTap: () =>
                              _go(LevelScreen(storage: widget.storage)),
                        ),
                        SizedBox(height: gap),
                        GameButton(
                          label: say('MODLAR', 'MODES'),
                          onTap: () =>
                              _go(ModesScreen(storage: widget.storage)),
                        ),
                        SizedBox(height: gap),
                        OutlineText(
                          say(
                            'En iyi: ${widget.storage.bestScore}',
                            'Best: ${widget.storage.bestScore}',
                          ),
                          size: 18,
                        ),
                      ],
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(12, short ? 8 : 20, 12, 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _MenuTile(
                            label: say('MAĞAZA', 'SHOP'),
                            icon: 'ic_shop',
                            onTap: () =>
                                _go(ShopScreen(storage: widget.storage)),
                          ),
                          _MenuTile(
                            label: say('GÖREVLER', 'MISSIONS'),
                            icon: 'ic_star',
                            // A dot when a reward is waiting to be picked up.
                            marked: gifts,
                            onTap: () =>
                                _go(RewardsScreen(storage: widget.storage)),
                          ),
                          _MenuTile(
                            label: say('BAŞARIMLAR', 'AWARDS'),
                            icon: 'ic_medal',
                            onTap: () => _go(
                              AchievementsScreen(storage: widget.storage),
                            ),
                          ),
                          _MenuTile(
                            label: say('AYARLAR', 'SETTINGS'),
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
            );
          },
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
    label: say('NASIL OYNANIR', 'HOW TO PLAY'),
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
