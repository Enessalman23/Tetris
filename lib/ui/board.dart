import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/pieces.dart';
import '../game/sand_world.dart';
import '../game/session.dart';
import 'explosion_fx.dart';
import 'widgets.dart';

class _Popup {
  _Popup(this.text, this.y);
  final String text;
  final double y;
  int age = 0;
}

/// Turns the simulation into pixels and owns the explosion effects.
class BoardRenderer extends ChangeNotifier {
  BoardRenderer(this.session);

  final GameSession session;
  final Uint8List _pixels = Uint8List(kBoardWidth * kBoardHeight * 4);
  final ExplosionFx _fx = ExplosionFx();
  final List<_Popup> _popups = [];

  ui.Image? image;
  Uint8List? _stone;
  int _stoneSize = 0;
  bool _decoding = false;
  bool _disposed = false;
  int frame = 0;
  double shake = 0;
  double flash = 0;

  Future<void> loadStoneTexture() async {
    final data = await rootBundle.load('assets/images/stone.png');
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final decoded = (await codec.getNextFrame()).image;
    final bytes = await decoded.toByteData();
    _stoneSize = decoded.width;
    _stone = bytes?.buffer.asUint8List();
    decoded.dispose();
  }

  void explode(ExplodeEvent event) {
    _fx.burst(event);
    var sumY = 0;
    for (final g in event.grains) {
      sumY += g.y;
    }
    shake = min(14, 7 + event.combo * 2.0);
    flash = 0.3;
    final y = event.grains.isEmpty ? 140.0 : sumY / event.grains.length;
    final combo = event.combo > 1 ? 'KOMBO x${event.combo}\n' : '';
    _popups.add(_Popup('$combo+${event.points}', y));
  }

  void announce(String message) => _popups.add(_Popup(message, 112));

  bool get hasEffects =>
      _fx.isActive || _popups.isNotEmpty || shake > 0 || flash > 0;

  /// Advances the effects by one 1/60 s step.
  void tickEffects() {
    frame++;
    _fx.tick();
    for (final p in _popups) {
      p.age++;
    }
    _popups.removeWhere((p) => p.age > 60);
    shake = shake < 0.3 ? 0 : shake * 0.88;
    flash = flash < 0.02 ? 0 : flash * 0.82;
  }

  /// Uploads the current board as an image and repaints.
  void refresh() {
    notifyListeners();
    if (_decoding || _disposed) return;
    _decoding = true;
    _fillPixels();
    ui.decodeImageFromPixels(
      _pixels,
      kBoardWidth,
      kBoardHeight,
      ui.PixelFormat.rgba8888,
      (result) {
        _decoding = false;
        if (_disposed) {
          result.dispose();
          return;
        }
        image?.dispose();
        image = result;
        notifyListeners();
      },
    );
  }

  void _fillPixels() {
    final world = session.world;
    final cells = world.cells;
    const shades = [0.78, 0.84, 0.90, 0.95, 1.0, 1.04, 1.09, 1.16];
    final stone = _stone;
    _pixels.fillRange(0, _pixels.length, 0);
    for (var i = 0; i < cells.length; i++) {
      final cell = cells[i];
      if (cell == kEmpty) continue;
      final o = i * 4;
      final x = i % kBoardWidth;
      final y = i ~/ kBoardWidth;
      if (cell == kStone) {
        if (stone != null) {
          final s = ((y % _stoneSize) * _stoneSize + x % _stoneSize) * 4;
          _pixels.setRange(o, o + 3, stone, s);
        } else {
          _pixels.fillRange(o, o + 3, 130);
        }
        _pixels[o + 3] = 255;
        continue;
      }
      final color = kSandColors[cell];
      var k = shades[world.shade[i]];
      var white = 0.0;
      // Light falls from above: bright crests, darker undersides.
      if (y > 0 && cells[i - kBoardWidth] == kEmpty) {
        white = 0.28;
      } else if (y < kBoardHeight - 1 && cells[i + kBoardWidth] != cell) {
        k *= 0.8;
      }
      if (world.target[i] == 1) {
        // Marked sand: dark lattice with a travelling sparkle.
        if ((x % 8 < 2) || (y % 8 < 2)) k *= 0.65;
        if ((x + y - frame ~/ 2) % 48 < 5) white = 0.75;
      }
      final base = 255 * k;
      var r = color.r * base, g = color.g * base, b = color.b * base;
      if (r > 255) r = 255;
      if (g > 255) g = 255;
      if (b > 255) b = 255;
      _pixels[o] = (r + (255 - r) * white).toInt();
      _pixels[o + 1] = (g + (255 - g) * white).toInt();
      _pixels[o + 2] = (b + (255 - b) * white).toInt();
      _pixels[o + 3] = 255;
    }
    if (session.flashing.isNotEmpty) {
      // The group heats up while a bright wave runs across it.
      final t = 1 - session.flashLeft / kFlashSteps;
      final wave = t * (kBoardWidth + 40) - 20;
      for (final i in session.flashing) {
        final near = 1 - (i % kBoardWidth - wave).abs() / 20;
        final glow = max(t * 0.85, near).clamp(0.0, 1.0);
        final o = i * 4;
        for (var c = 0; c < 3; c++) {
          _pixels[o + c] += ((255 - _pixels[o + c]) * glow).toInt();
        }
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    image?.dispose();
    _fx.dispose();
    super.dispose();
  }
}

class BoardPainter extends CustomPainter {
  BoardPainter(this.renderer) : super(repaint: renderer);

  final BoardRenderer renderer;

  @override
  void paint(Canvas canvas, Size size) {
    final session = renderer.session;
    final s = size.width / kBoardWidth;
    canvas.save();
    if (renderer.shake > 0) {
      final phase = renderer.frame * 1.9;
      canvas.translate(
        sin(phase) * renderer.shake,
        cos(phase * 1.3) * renderer.shake,
      );
    }

    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = const Color(0xD90E0A18));
    final grid = Paint()..color = const Color(0x0DFFFFFF);
    for (var x = kBlockSize; x < kBoardWidth; x += kBlockSize) {
      canvas.drawRect(Rect.fromLTWH(x * s, 0, 1, size.height), grid);
    }

    // Danger line.
    final danger = Paint()
      ..color = const Color(0x99FF5A5A)
      ..strokeWidth = 2;
    for (var x = 0.0; x < size.width; x += 14) {
      canvas.drawLine(
        Offset(x, kDangerRow * s),
        Offset(min(x + 8, size.width), kDangerRow * s),
        danger,
      );
    }

    final image = renderer.image;
    if (image != null) {
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        rect,
        Paint()..filterQuality = FilterQuality.none,
      );
    }

    if (session.status == GameStatus.playing) _paintPiece(canvas, size, s);

    renderer._fx.paint(canvas, s);

    if (renderer.flash > 0) {
      canvas.drawRect(
        rect,
        Paint()..color = Colors.white.withValues(alpha: renderer.flash),
      );
    }

    for (final popup in renderer._popups) {
      final alpha = popup.age < 40 ? 1.0 : (60 - popup.age) / 20;
      final text = TextPainter(
        text: TextSpan(
          text: popup.text,
          style: TextStyle(
            fontFamily: 'Pixel',
            fontSize: 34,
            color: kGold.withValues(alpha: alpha),
            shadows: [
              Shadow(
                color: kInk.withValues(alpha: alpha),
                offset: const Offset(3, 3),
              ),
            ],
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: size.width);
      text.paint(
        canvas,
        Offset(
          (size.width - text.width) / 2,
          popup.y * s - popup.age * 0.9 - text.height / 2,
        ),
      );
    }
    canvas.restore();
  }

  void _paintPiece(Canvas canvas, Size size, double s) {
    final session = renderer.session;
    final piece = session.current;
    final color = kSandColors[piece.color];
    final ready = session.canDrop;

    // Guide showing where the sand will pour.
    canvas.drawRect(
      Rect.fromLTWH(
        session.pieceX * s,
        0,
        piece.widthInGrains * s,
        size.height,
      ),
      Paint()..color = color.withValues(alpha: 0.09),
    );

    final alpha = ready ? 1.0 : 0.35;
    final block = kBlockSize * s;
    for (final (n, (bx, by)) in piece.blocks.indexed) {
      final blockColor = kSandColors[piece.colorOf(n)];
      final rect = Rect.fromLTWH(
        session.pieceX * s + bx * block,
        by * block,
        block,
        block,
      );
      canvas.drawRect(
        rect,
        Paint()..color = blockColor.withValues(alpha: alpha),
      );
      // Speckles hint that the block is made of sand.
      final dark = <Offset>[];
      final light = <Offset>[];
      for (var y = 0; y < kBlockSize; y++) {
        for (var x = 0; x < kBlockSize; x++) {
          final v = (x * 7 + y * 13 + x * y * 3 + n * 5) % 11;
          if (v > 2) continue;
          (v == 0 ? light : dark)
              .add(rect.topLeft + Offset((x + 0.5) * s, (y + 0.5) * s));
        }
      }
      final speck = Paint()
        ..strokeWidth = s
        ..strokeCap = StrokeCap.square;
      canvas
        ..drawPoints(
          ui.PointMode.points,
          dark,
          speck..color = Colors.black.withValues(alpha: 0.18 * alpha),
        )
        ..drawPoints(
          ui.PointMode.points,
          light,
          speck..color = Colors.white.withValues(alpha: 0.35 * alpha),
        )
        ..drawRect(
          Rect.fromLTWH(rect.left, rect.top, block, 2 * s),
          Paint()..color = Colors.white.withValues(alpha: 0.4 * alpha),
        )
        ..drawRect(
          Rect.fromLTWH(rect.left, rect.top, 2 * s, block),
          Paint()..color = Colors.white.withValues(alpha: 0.25 * alpha),
        );
    }
  }

  @override
  bool shouldRepaint(BoardPainter oldDelegate) =>
      oldDelegate.renderer != renderer;
}

/// Small picture of the next piece.
class PiecePreview extends StatelessWidget {
  const PiecePreview(this.piece, {super.key});

  final Piece piece;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(38, 30), painter: _PreviewPainter(piece));
}

class _PreviewPainter extends CustomPainter {
  _PreviewPainter(this.piece);

  final Piece piece;

  @override
  void paint(Canvas canvas, Size size) {
    const block = 8.5;
    final w = piece.widthInGrains / kBlockSize * block;
    final h = piece.heightInGrains / kBlockSize * block;
    final origin = Offset((size.width - w) / 2, (size.height - h) / 2);
    final paint = Paint();
    for (final (n, (x, y)) in piece.blocks.indexed) {
      paint.color = kSandColors[piece.colorOf(n)];
      canvas.drawRect(
        origin + Offset(x * block, y * block) & const Size(block - 1, block - 1),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_PreviewPainter old) => old.piece != piece;
}
