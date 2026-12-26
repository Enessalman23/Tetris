import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/pieces.dart';
import '../game/sand_world.dart';
import '../game/session.dart';
import 'widgets.dart';

class _Particle {
  _Particle(this.x, this.y, this.vx, this.vy, this.color, this.life);
  double x;
  double y;
  double vx;
  double vy;
  final int color;
  int life;
}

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
  final Random _rng = Random();
  final Uint8List _pixels = Uint8List(kBoardWidth * kBoardHeight * 4);
  final List<_Particle> _particles = [];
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
    var sumY = 0;
    for (var i = 0; i < event.grains.length; i++) {
      final g = event.grains[i];
      sumY += g.y;
      if (i % 3 != 0 || _particles.length > 700) continue;
      _particles.add(_Particle(
        g.x + 0.5,
        g.y + 0.5,
        (_rng.nextDouble() - 0.5) * 2.4,
        -_rng.nextDouble() * 2.2 - 0.3,
        g.color,
        28 + _rng.nextInt(30),
      ));
    }
    shake = min(9, 4 + event.combo * 1.5);
    flash = 0.35;
    final y = event.grains.isEmpty ? 70.0 : sumY / event.grains.length;
    final combo = event.combo > 1 ? 'KOMBO x${event.combo}\n' : '';
    _popups.add(_Popup('$combo+${event.points}', y));
  }

  bool get hasEffects =>
      _particles.isNotEmpty || _popups.isNotEmpty || shake > 0 || flash > 0;

  /// Advances the effects by one 1/60 s step.
  void tickEffects() {
    frame++;
    for (final p in _particles) {
      p
        ..x += p.vx
        ..y += p.vy
        ..vy += 0.13
        ..life -= 1;
    }
    _particles.removeWhere((p) => p.life <= 0 || p.y > kBoardHeight);
    for (final p in _popups) {
      p.age++;
    }
    _popups.removeWhere((p) => p.age > 60);
    shake = shake < 0.3 ? 0 : shake * 0.88;
    flash = flash < 0.02 ? 0 : flash * 0.85;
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
    const shades = [0.84, 0.93, 1.0, 1.1];
    final stone = _stone;
    for (var i = 0; i < world.cells.length; i++) {
      final cell = world.cells[i];
      final o = i * 4;
      if (cell == kEmpty) {
        _pixels.fillRange(o, o + 4, 0);
        continue;
      }
      final x = i % kBoardWidth;
      final y = i ~/ kBoardWidth;
      if (cell == kStone) {
        if (stone != null) {
          final s = ((y * 2 % _stoneSize) * _stoneSize + x * 2 % _stoneSize) * 4;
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
      if (world.target[i] == 1) {
        // Marked sand: dark lattice with a travelling sparkle.
        if ((x % 4 == 0) || (y % 4 == 0)) k *= 0.6;
        if ((x + y - frame ~/ 4) % 24 < 3) white = 0.75;
      }
      int channel(double v) {
        final base = min(255.0, v * 255 * k);
        return (base + (255 - base) * white).toInt();
      }

      _pixels[o] = channel(color.r);
      _pixels[o + 1] = channel(color.g);
      _pixels[o + 2] = channel(color.b);
      _pixels[o + 3] = 255;
    }
    if (session.flashing.isNotEmpty && (session.flashLeft ~/ 4).isEven) {
      for (final i in session.flashing) {
        _pixels.fillRange(i * 4, i * 4 + 4, 255);
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    image?.dispose();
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

    final paint = Paint();
    for (final p in renderer._particles) {
      paint.color = Color.lerp(
        kSandColors[p.color],
        Colors.white,
        p.life > 30 ? 0.6 : 0.1,
      )!;
      final d = (p.life > 20 ? 1.8 : 1.0) * s;
      canvas.drawRect(Rect.fromLTWH(p.x * s, p.y * s, d, d), paint);
    }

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

    final grain = Paint();
    for (final (bx, by) in piece.blocks) {
      for (var y = 0; y < kBlockSize; y++) {
        for (var x = 0; x < kBlockSize; x++) {
          final light = (x * 7 + y * 13 + bx * 3) % 5;
          final edge = x == 0 || y == 0;
          grain.color = Color.lerp(
            color,
            edge ? Colors.white : Colors.black,
            edge ? 0.3 : light * 0.04,
          )!
              .withValues(alpha: ready ? 1 : 0.35);
          canvas.drawRect(
            Rect.fromLTWH(
              (session.pieceX + bx * kBlockSize + x) * s,
              (by * kBlockSize + y) * s,
              s + 0.5,
              s + 0.5,
            ),
            grain,
          );
        }
      }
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
      CustomPaint(size: const Size(48, 30), painter: _PreviewPainter(piece));
}

class _PreviewPainter extends CustomPainter {
  _PreviewPainter(this.piece);

  final Piece piece;

  @override
  void paint(Canvas canvas, Size size) {
    const block = 11.0;
    final w = piece.widthInGrains / kBlockSize * block;
    final h = piece.heightInGrains / kBlockSize * block;
    final origin = Offset((size.width - w) / 2, (size.height - h) / 2);
    final paint = Paint()..color = kSandColors[piece.color];
    for (final (x, y) in piece.blocks) {
      canvas.drawRect(
        origin + Offset(x * block, y * block) & const Size(block - 1, block - 1),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_PreviewPainter old) =>
      old.piece.shape != piece.shape || old.piece.color != piece.color;
}
