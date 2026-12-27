import 'package:flutter/material.dart';

import '../game/economy.dart';
import 'widgets.dart';

/// The picture of a booster: art where there is some, else a sand-coloured
/// drop or a rainbow block.
class BoosterIcon extends StatelessWidget {
  const BoosterIcon(this.booster, {super.key, this.size = 28});

  final Booster booster;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: switch (booster) {
          Booster.swap => const Art('ic_restart'),
          Booster.bomb => const Art('bomb'),
          Booster.water => _block(const BoxDecoration(
              color: Color(0xFF7DEBF2),
              borderRadius: BorderRadius.all(Radius.circular(99)),
            )),
          Booster.rainbow => _block(const BoxDecoration(
              gradient: LinearGradient(colors: kRainbowColors),
            )),
        },
      );

  Widget _block(BoxDecoration decoration) => Padding(
        padding: EdgeInsets.all(size * 0.1),
        child: DecoratedBox(
          decoration: decoration.copyWith(
            border: Border.all(color: kInk, width: 2),
          ),
        ),
      );
}
