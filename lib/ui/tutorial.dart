import 'package:flutter/material.dart';

import '../l10n.dart';
import 'widgets.dart';

/// What the first game says, step by step. It lies over the board and never
/// takes a touch, so the player learns by playing.
class TutorialOverlay extends StatefulWidget {
  const TutorialOverlay(this.step, {super.key});

  /// 0: drag and drop. 1: join a colour. 2: plan ahead. 3: well done.
  final int step;

  @override
  State<TutorialOverlay> createState() => _TutorialOverlayState();
}

class _TutorialOverlayState extends State<TutorialOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  String get _text => switch (widget.step) {
        0 => say(
            'Parmağını sağa sola sürükle.\nBırakınca blok düşer!',
            'Drag left and right.\nLet go to drop the block!',
          ),
        1 => say(
            'Aynı renk kumu sol duvardan\nsağ duvara ulaştır.',
            'Join one colour from the\nleft wall to the right wall.',
          ),
        2 => say(
            'Yukarıdaki sıradaki bloklara bak,\nrenkleri yan yana biriktir.',
            'Watch the next blocks above\nand gather colours side by side.',
          ),
        _ => say(
            'Süper! Art arda patlatırsan\npuan katlanır.',
            'Great! Blasts in a row\nmultiply your points.',
          ),
      };

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: LayoutBuilder(
          builder: (context, constraints) => Stack(
            children: [
              Positioned(
                left: 8,
                right: 8,
                top: constraints.maxHeight * 0.36,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: kPanelFill,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: kGold, width: 2),
                  ),
                  child: OutlineText(_text, size: 15),
                ),
              ),
              if (widget.step == 0)
                AnimatedBuilder(
                  animation: _move,
                  builder: (context, _) {
                    final t = Curves.easeInOut.transform(_move.value);
                    return Positioned(
                      left: constraints.maxWidth * (0.15 + 0.7 * t) - 26,
                      top: constraints.maxHeight * 0.62,
                      // A finger touching the screen.
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0x66FFFFFF),
                          border: Border.all(color: Colors.white, width: 3),
                        ),
                      ),
                    );
                  },
                ),
              if (widget.step == 1)
                Positioned(
                  left: 0,
                  right: 0,
                  top: constraints.maxHeight * 0.62,
                  child: FadeTransition(
                    opacity: Tween(begin: 0.35, end: 1.0).animate(_move),
                    child: const OutlineText(
                      '<------------>',
                      size: 26,
                      color: kGold,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
}
