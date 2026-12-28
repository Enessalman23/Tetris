import 'package:flutter/material.dart';

import '../game/sand_world.dart';
import '../l10n.dart';
import '../services/sfx.dart';
import 'themes.dart';

const Color kGold = Color(0xFFFFD76A);
const Color kInk = Color(0xFF2A1610);
const Color kPanelFill = Color(0xF02B1A24);

/// Colours of every cell value; rebuilt when the theme changes.
final List<Color> kSandColors = _palette(kThemes.first);

/// The chosen theme.
GameTheme kTheme = kThemes.first;

void applyTheme(GameTheme theme) {
  kSandColors.setAll(0, _palette(theme));
  kTheme = theme;
}

List<Color> _palette(GameTheme theme) => [
      const Color(0x00000000),
      ...theme.sand,
      const Color(0xFFF4F0FF), // rainbow, see [sandColor]
      const Color(0xFF7DEBF2), // water
      const Color(0xFF9A8FB8), // bomb
      const Color(0xFF9CF23A), // acid
      const Color(0xFFD8F6FF), // ice
      // Frozen sand: its colour seen through ice.
      for (final c in theme.sand) Color.lerp(c, const Color(0xFFE4F9FF), 0.55)!,
      const Color(0xFFA56A35), // wood
    ];

/// The hues rainbow sand cycles through.
const List<Color> kRainbowColors = [
  Color(0xFFFF5C6C),
  Color(0xFFFF9E3D),
  Color(0xFFFFE14D),
  Color(0xFF5BE07A),
  Color(0xFF4FC3FF),
  Color(0xFF8E7BFF),
  Color(0xFFFF6FD8),
];

/// The colour of a grain or block; rainbow sand changes hue with [step].
Color sandColor(int color, [int step = 0]) => color == kRainbow
    ? kRainbowColors[step % kRainbowColors.length]
    : kSandColors[color];

/// A PixelLab image scaled up without blurring.
class Art extends StatelessWidget {
  const Art(this.name, {super.key, this.width, this.height, this.fit});

  final String name;
  final double? width;
  final double? height;
  final BoxFit? fit;

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/images/$name.png',
        width: width,
        height: height,
        fit: fit ?? BoxFit.contain,
        filterQuality: FilterQuality.none,
        excludeFromSemantics: true,
      );
}

/// Full-screen artwork with the screen content on top.
class Background extends StatelessWidget {
  const Background(
    this.name, {
    super.key,
    required this.child,
    this.dim = 0,
    this.wash,
  });

  /// A colour laid over the picture.
  final Color? wash;

  final String name;
  final Widget child;
  final double dim;

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          Art(name, fit: BoxFit.cover),
          if (wash != null) ColoredBox(color: wash!),
          if (dim > 0) ColoredBox(color: Color.fromRGBO(10, 6, 16, dim)),
          SafeArea(child: child),
        ],
      );
}

/// Text with a dark outline so it reads on any background.
class OutlineText extends StatelessWidget {
  const OutlineText(
    this.text, {
    super.key,
    this.size = 20,
    this.color = Colors.white,
    this.align = TextAlign.center,
  });

  final String text;
  final double size;
  final Color color;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontFamily: 'Pixel',
      // Jersey 10 draws small for its point size.
      fontSize: size * 1.25,
      height: 1.0,
    );
    return Stack(
      children: [
        ExcludeSemantics(
          child: Text(
            text,
            textAlign: align,
            style: style.copyWith(
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = size / 5
                ..strokeJoin = StrokeJoin.round
                ..color = kInk,
            ),
          ),
        ),
        Text(text, textAlign: align, style: style.copyWith(color: color)),
      ],
    );
  }
}

/// Sandstone button drawn from the PixelLab frame.
class GameButton extends StatefulWidget {
  const GameButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.width = 260,
    this.height = 68,
    this.fontSize = 22,
  });

  final String label;
  final VoidCallback? onTap;
  final String? icon;
  final double width;
  final double height;
  final double fontSize;

  @override
  State<GameButton> createState() => _GameButtonState();
}

class _GameButtonState extends State<GameButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      // Its own node, so text beside it is not read as part of the button.
      container: true,
      button: true,
      label: widget.label,
      excludeSemantics: true,
      onTap: widget.onTap,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap == null
            ? null
            : () {
                Sfx.play('click');
                widget.onTap!();
              },
        child: AnimatedScale(
          scale: _down ? 0.94 : 1,
          duration: const Duration(milliseconds: 70),
          child: Opacity(
            opacity: widget.onTap == null ? 0.45 : 1,
            child: Container(
              width: widget.width,
              height: widget.height,
              decoration: const BoxDecoration(
                image: DecorationImage(
                  image: AssetImage('assets/images/button.png'),
                  centerSlice: Rect.fromLTRB(24, 24, 195, 69),
                  filterQuality: FilterQuality.none,
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 18),
              alignment: Alignment.center,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.icon != null) ...[
                      Art(widget.icon!, width: 30, height: 30),
                      const SizedBox(width: 8),
                    ],
                    OutlineText(widget.label, size: widget.fontSize),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small square button that only shows an icon.
class IconArtButton extends StatelessWidget {
  const IconArtButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.size = 48,
    this.faded = false,
  });

  final String icon;
  final String label;
  final VoidCallback onTap;
  final double size;
  final bool faded;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            Sfx.play('click');
            onTap();
          },
          child: Container(
            width: size,
            height: size,
            padding: EdgeInsets.all(size * 0.17),
            decoration: BoxDecoration(
              color: kPanelFill,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFB8863B), width: 2),
            ),
            child: Opacity(opacity: faded ? 0.3 : 1, child: Art(icon)),
          ),
        ),
      );
}

/// Dialog panel with the carved PixelLab frame.
class GamePanel extends StatelessWidget {
  const GamePanel({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Center(
        child: Material(
          type: MaterialType.transparency,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Stack(
                children: [
                  const Positioned.fill(
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: ColoredBox(color: kPanelFill),
                    ),
                  ),
                  Container(
                    width: double.infinity,
                    decoration: const BoxDecoration(
                      image: DecorationImage(
                        image: AssetImage('assets/images/panel.png'),
                        centerSlice: Rect.fromLTRB(32, 32, 216, 214),
                        filterQuality: FilterQuality.none,
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(30, 34, 30, 30),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: children,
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

/// A screen with a title, a way back and scrolling content.
class GamePage extends StatelessWidget {
  const GamePage(this.title, {super.key, required this.children, this.trailing});

  final String title;
  final List<Widget> children;

  /// Shown at the right of the title, e.g. the coins.
  final Widget? trailing;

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
                      label: say('Ana menü', 'Home'),
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    Expanded(
                      child: OutlineText(title, size: 26, color: kGold),
                    ),
                    trailing ?? const SizedBox(width: 48),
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

class GameCard extends StatelessWidget {
  const GameCard({super.key, required this.child, this.highlight = false});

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

/// The player's coins.
class CoinBadge extends StatelessWidget {
  const CoinBadge(this.coins, {super.key, this.size = 20});

  final int coins;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        label: say('$coins altın', '$coins coins'),
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Art('ic_coin', width: size * 1.2, height: size * 1.2),
            const SizedBox(width: 4),
            OutlineText('$coins', size: size, color: kGold),
          ],
        ),
      );
}
