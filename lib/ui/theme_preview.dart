import 'dart:math';

import 'package:flutter/material.dart';

import '../game/session.dart';
import 'board.dart';
import 'scenery.dart';
import 'themes.dart';
import 'widgets.dart';

/// Board rows left out at the top, so the sand fills the picture.
const int _cut = 112;

/// Heaps drawn one over the other: colour, column of the peak, its height.
const List<(int, int, int)> _heaps = [
  (1, 26, 100),
  (2, 128, 108),
  (3, 78, 84),
  (4, 6, 56),
  (5, 156, 62),
  (4, 100, 44),
  (1, 58, 30),
];

/// A small board in a theme's own colours and grain, drawn by the same code
/// as the game, so what is shown is what is bought.
class ThemePreview extends StatefulWidget {
  const ThemePreview(this.theme, {super.key});

  final GameTheme theme;

  /// Width over height of the picture.
  static const double aspect = kBoardWidth / (kBoardHeight - _cut);

  @override
  State<ThemePreview> createState() => _ThemePreviewState();
}

class _ThemePreviewState extends State<ThemePreview> {
  late final BoardRenderer _renderer = _draw();

  BoardRenderer _draw() {
    final session = GameSession(seed: 1);
    final world = session.world..clearAll();

    // Grains of uneven tone, as the game scatters them.
    final tones = Random(1);
    void grain(int x, int y, int color, {int speed = 0}) {
      final i = world.index(x, y);
      world.cells[i] = color;
      world.shade[i] = tones.nextInt(8);
      world.velocity[i] = speed;
    }

    for (var x = 0; x < kBoardWidth; x++) {
      for (final (color, peak, height) in _heaps) {
        final top = height - ((x - peak).abs() * 0.8).round() + (x * 13) % 3;
        for (var up = 0; up < min(top, height); up++) {
          grain(x, kBoardHeight - 1 - up, color);
        }
      }
    }
    // A block on its way down, coming apart into grains.
    for (var y = 0; y < 30; y++) {
      for (var x = 0; x < 32; x++) {
        if (y > 20 && (x * 5 + y * 7) % 4 == 0) continue;
        grain(64 + x, _cut + 24 + y, 3, speed: 24);
      }
    }

    // The renderer paints with the theme in use, so borrow it for a moment.
    final chosen = kTheme;
    applyTheme(widget.theme);
    final renderer = BoardRenderer(session)..refresh();
    applyTheme(chosen);
    return renderer;
  }

  @override
  void dispose() {
    _renderer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: ThemePreview.aspect,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: Border.all(color: widget.theme.frame, width: 3),
            borderRadius: BorderRadius.circular(8),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: CustomPaint(painter: _PreviewPainter(_renderer, widget.theme)),
          ),
        ),
      );
}

class _PreviewPainter extends CustomPainter {
  _PreviewPainter(this.renderer, this.theme) : super(repaint: renderer);

  final BoardRenderer renderer;
  final GameTheme theme;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    paintScenery(canvas, rect, theme);
    final image = renderer.image;
    if (image == null) return;
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, _cut.toDouble(), image.width.toDouble(),
          (image.height - _cut).toDouble()),
      rect,
      Paint()..filterQuality = FilterQuality.none,
    );
  }

  @override
  bool shouldRepaint(_PreviewPainter old) =>
      old.renderer != renderer || old.theme != theme;
}
