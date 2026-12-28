import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/pieces.dart';
import '../game/sand_world.dart';
import '../game/session.dart';
import '../l10n.dart';
import 'explosion_fx.dart';
import 'scenery.dart';
import 'themes.dart';
import 'widgets.dart';

class _Popup {
  _Popup(this.text, this.y, {this.size = 34, this.color = kGold});
  final String text;
  final double y;
  final double size;
  final Color color;
  int age = 0;
  static const int life = 75;

  ui.Image? _image;
  double _width = 0;

  /// Size of [_image] in logical pixels.
  Size drawnSize = Size.zero;

  /// The text as a picture. Laying it out and scaling live text on every
  /// frame made the frame rate dip, so it is drawn once per board width.
  ui.Image render(double width) {
    final cached = _image;
    if (cached != null && width == _width) return cached;
    cached?.dispose();
    _width = width;
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Pixel',
          fontSize: size,
          height: 0.95,
          color: color,
          shadows: const [
            Shadow(color: kInk, offset: Offset(3, 3)),
            Shadow(color: kInk, offset: Offset(-2, -2)),
            Shadow(color: kInk, offset: Offset(2, -2)),
            Shadow(color: kInk, offset: Offset(-2, 2)),
          ],
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: width);
    // Room for the outline around the letters.
    const margin = 6.0;
    final ratio =
        ui.PlatformDispatcher.instance.implicitView?.devicePixelRatio ?? 1;
    final w = ((painter.width + margin * 2) * ratio).ceil();
    final h = ((painter.height + margin * 2) * ratio).ceil();
    final recorder = ui.PictureRecorder();
    painter.paint(
      Canvas(recorder)..scale(ratio),
      const Offset(margin, margin),
    );
    painter.dispose();
    final picture = recorder.endRecording();
    drawnSize = Size(w / ratio, h / ratio);
    final image = _image = picture.toImageSync(w, h);
    picture.dispose();
    return image;
  }

  void dispose() => _image?.dispose();
}

/// Cheer colours, hotter as the run gets longer.
const List<Color> _praiseColors = [
  Color(0xFF8CF27A),
  Color(0xFF5FE1FF),
  Color(0xFFFFD76A),
  Color(0xFFFF9A3D),
  Color(0xFFFF6BD6),
];

/// How long the board takes to burn after a lost game.
const int kBurnSteps = 130;

/// Height in grains of the glowing band between fresh sand and nothing.
const int _burnBand = 34;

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
  ui.Image? _bombImage;
  final Random _rng = Random();
  bool _decoding = false;
  bool _disposed = false;
  int frame = 0;
  double shake = 0;
  int _explosions = 0;

  /// Steps since the board caught fire, or null while the game goes on.
  int? _burning;
  int _burnTop = 0;

  bool get isBurning => _burning != null;

  /// Sets every grain on fire, from the floor upwards.
  void burn() {
    _burning = 0;
    _burnTop = min(session.world.topSandRow, kBoardHeight - 1);
    shake = 10;
    flash = 0.3;
    _popups.add(_Popup(
      say('OYUN BİTTİ', 'GAME OVER'),
      110,
      size: 60,
      color: const Color(0xFFFF5A3D),
    ));
  }

  void celebrate() => _fx.celebrate();

  /// Puts the fire out for a second chance.
  void revive() {
    _burning = null;
    _removePopups((_) => true);
    shake = 8;
    flash = 0.3;
  }

  /// Row the fire has reached; grains below it are alight.
  double get _fireRow {
    final t = min(1.0, _burning! / kBurnSteps);
    return kBoardHeight + 6 - t * (kBoardHeight + 6 - _burnTop + _burnBand);
  }

  void _tickBurn() {
    final step = _burning;
    if (step == null) return;
    _burning = step + 1;
    if (step >= kBurnSteps) return;
    final row = _fireRow.round() + 4;
    if (row < 0 || row >= kBoardHeight) return;
    for (var i = 0; i < 9; i++) {
      final x = _rng.nextInt(kBoardWidth);
      if (session.world.cellAt(x, row) != kEmpty) {
        _fx.flame(x.toDouble(), row.toDouble());
      }
    }
    if (step % 20 == 0) shake = max(shake, 4);
  }

  /// Turns fresh pixels white hot, orange, red, charred and then away.
  void _applyFire() {
    final line = _fireRow;
    final flicker = frame * 0.35;
    for (var i = 0; i < session.world.cells.length; i++) {
      final o = i * 4;
      if (_pixels[o + 3] == 0) continue;
      final x = i % kBoardWidth;
      final y = i ~/ kBoardWidth;
      // A ragged, moving front.
      final edge = sin(x * 0.21 + flicker) * 5 +
          sin(x * 0.57 - flicker * 1.7) * 3 +
          ((x * 37 + y * 91) % 13) * 0.6;
      final depth = (y - line + edge) / _burnBand;
      if (depth <= 0) continue;
      if (depth >= 1) {
        _pixels.fillRange(o, o + 4, 0);
        continue;
      }
      final int r, g, b;
      if (depth < 0.18) {
        (r, g, b) = (255, 244, 190);
      } else if (depth < 0.4) {
        (r, g, b) = (255, 160, 30);
      } else if (depth < 0.62) {
        (r, g, b) = (214, 58, 16);
      } else {
        final ash = 30 + (x * 7 + y * 13 + frame) % 22;
        (r, g, b) = (ash + 28, ash, ash);
      }
      _pixels[o] = r;
      _pixels[o + 1] = g;
      _pixels[o + 2] = b;
    }
  }
  double flash = 0;

  Future<ui.Image> _load(String name) async {
    final data = await rootBundle.load('assets/images/$name.png');
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    return (await codec.getNextFrame()).image;
  }

  Future<void> loadTextures() async {
    final bomb = await _load('bomb');
    if (_disposed) {
      bomb.dispose();
      return;
    }
    _bombImage = bomb;
    final decoded = await _load('stone');
    final bytes = await decoded.toByteData();
    _stoneSize = decoded.width;
    _stone = bytes?.buffer.asUint8List();
    decoded.dispose();
  }

  void explode(ExplodeEvent event) {
    const styles = ExplosionStyle.values;
    _fx.burst(event, styles[_explosions++ % styles.length]);
    var sumY = 0;
    for (final g in event.grains) {
      sumY += g.y;
    }
    shake = min(14, 7 + event.combo * 2.0);
    flash = 0.3;
    final y = event.grains.isEmpty ? 140.0 : sumY / event.grains.length;
    _popups.add(_Popup('+${event.points}', y));
    final praise = praiseFor(event.combo);
    if (praise != null) {
      // One cheer at a time: a newer, bigger one replaces the last.
      _removePopups((p) => p.y == _praiseRow);
      final step = min(event.combo - 2, _praiseColors.length - 1);
      _popups.add(_Popup(
        '${tr(praise)}\n${say('KOMBO', 'COMBO')} x${event.combo}',
        _praiseRow,
        size: 48.0 + step * 6,
        color: _praiseColors[step],
      ));
    }
  }

  static const double _praiseRow = 118;

  void _removePopups(bool Function(_Popup) test) => _popups.removeWhere((p) {
        if (!test(p)) return false;
        p.dispose();
        return true;
      });

  /// Wood splintered.
  void splinter(List<ClearedGrain> grains) {
    _fx.chips(grains);
    shake = max(shake, 6);
  }

  void fizz(List<ClearedGrain> grains) => _fx.fizz(grains);

  /// Sand was let out: the floor of relax mode, or a second chance.
  void drain(List<ClearedGrain> grains, [String? message]) {
    _fx.chips(grains);
    shake = 12;
    _popups.add(_Popup(
        message ?? say('TABAN AÇILDI', 'FLOOR OPENED'), 150,
        size: 36));
  }

  void rumble() => shake = max(shake, 9);

  /// A bomb went off.
  void boom(BombEvent event) {
    final at = Offset(event.x.toDouble(), event.y.toDouble());
    _fx.boom(event.grains, at);
    shake = 18;
    flash = 0.5;
    _popups.add(_Popup('BOOM!', max(40, at.dy - 34),
        size: 52, color: const Color(0xFFFF9A3D)));
    if (event.points > 0) _popups.add(_Popup('+${event.points}', at.dy));
  }

  void announce(String message) => _popups.add(_Popup(message, 190));

  bool get hasEffects =>
      _fx.isActive || _popups.isNotEmpty || shake > 0 || flash > 0;

  /// Advances the effects by one 1/60 s step.
  void tickEffects() {
    frame++;
    _tickBurn();
    _fx.tick();
    for (final p in _popups) {
      p.age++;
    }
    _removePopups((p) => p.age > _Popup.life);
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
      if (isLiquid(cell)) {
        _liquidPixel(o, x, y, cell == kAcid);
        continue;
      }
      if (cell == kWood) {
        _woodPixel(o, x, y);
        continue;
      }
      final color = sandColor(cell, (x + y + frame ~/ 2) ~/ 9);
      var k = shades[world.shade[i]];
      var white = 0.0;
      // Every theme textures its grains its own way.
      switch (kTheme.grain) {
        case Grain.sandy || Grain.dusk:
          break;
        case Grain.neon:
          // Flat and bright, with dark seams like tubes of light.
          k = y % 4 == 0 ? 0.62 : 1.14;
        case Grain.candy:
          // Smooth, with sprinkles.
          k = 0.97 + (k - 0.97) * 0.3;
          if ((x * 7 + y * 13) % 31 == 0) white = 0.85;
        case Grain.gem:
          k = 1 + (k - 1) * 2.2;
          if ((x * 11 + y * 7 + frame ~/ 6) % 89 == 0) white = 0.9;
        case Grain.ember:
          // Cracked crust with glowing specks.
          if ((x * 5 + y * 11) % 13 == 0) k *= 0.5;
          if ((x + y * 3 + frame ~/ 5) % 79 == 0) white = 0.6;
        case Grain.leaf:
          k *= (x ~/ 3 + y ~/ 3).isEven ? 0.84 : 1.08;
        case Grain.frost:
          if ((x * 3 + y * 7) % 17 == 0) white = 0.7;
      }
      if (cell > kIce) {
        // Frozen sand: flat, glassy, with slanting glints.
        k = 1.0;
        if ((x + y) % 11 < 2) white = 0.55;
        if (x % kBlockSize == 0 || y % kBlockSize == 0) white = 0.7;
      }
      // Light falls from above: bright crests, darker undersides.
      if (y > 0 && cells[i - kBoardWidth] == kEmpty) {
        white = 0.28;
      } else if (cell < kIce &&
          y < kBoardHeight - 1 &&
          cells[i + kBoardWidth] != cell) {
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
    _paintTrails();
    if (_burning != null) _applyFire();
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

  /// A short fading streak above every grain in fast fall.
  void _paintTrails() {
    final world = session.world;
    final cells = world.cells;
    for (var i = kBoardWidth; i < cells.length; i++) {
      if (world.velocity[i] < 14 || !SandWorld.isSand(cells[i])) continue;
      final color = sandColor(cells[i]);
      for (var k = 1; k <= 3; k++) {
        final above = i - kBoardWidth * k;
        if (above < 0 || cells[above] != kEmpty) break;
        final alpha = 150 - k * 40;
        final o = above * 4;
        if (_pixels[o + 3] >= alpha) continue;
        // The pixel format expects premultiplied alpha.
        _pixels[o] = (color.r * alpha).toInt();
        _pixels[o + 1] = (color.g * alpha).toInt();
        _pixels[o + 2] = (color.b * alpha).toInt();
        _pixels[o + 3] = alpha;
      }
    }
  }

  /// Planks with dark joints.
  void _woodPixel(int o, int x, int y) {
    final joint = y % 8 == 0 || (x + (y ~/ 8) * 9) % 24 == 0;
    final grain = (x ~/ 3 + y * 5) % 7 == 0;
    final (r, g, b) = joint
        ? (78, 46, 22)
        : grain
            ? (140, 88, 42)
            : (172, 112, 56);
    _pixels[o] = r;
    _pixels[o + 1] = g;
    _pixels[o + 2] = b;
    _pixels[o + 3] = 255;
  }

  /// See-through liquid with moving glints and a bright surface.
  void _liquidPixel(int o, int x, int y, bool acid) {
    final cells = session.world.cells;
    final i = y * kBoardWidth + x;
    final surface = y > 0 && cells[i - kBoardWidth] == kEmpty;
    final glint = (x * 3 + y * 5 + frame) % 41 < 4;
    final (r, g, b) = surface
        ? (acid ? (236, 255, 190) : (214, 252, 255))
        : glint
            ? (acid ? (204, 255, 100) : (150, 232, 255))
            : (acid ? (112, 214, 36) : (64, 190, 236));
    // The pixel format expects premultiplied alpha.
    const alpha = 215;
    _pixels[o] = r * alpha ~/ 255;
    _pixels[o + 1] = g * alpha ~/ 255;
    _pixels[o + 2] = b * alpha ~/ 255;
    _pixels[o + 3] = alpha;
  }

  @override
  void dispose() {
    _disposed = true;
    image?.dispose();
    _bombImage?.dispose();
    _removePopups((_) => true);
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
    paintScenery(canvas, rect, kTheme, renderer.frame);
    final grid = Paint()..color = kTheme.accent.withValues(alpha: 0.09);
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

    if (session.status == GameStatus.playing) {
      if (session.wind != 0) _paintWind(canvas, size, s, session.wind);
      _paintPiece(canvas, size, s);
    }

    final bomb = session.bomb;
    if (bomb != null) _paintBomb(canvas, s, bomb.x, bomb.y, 1);

    renderer._fx.paint(canvas, s);

    if (renderer.flash > 0) {
      canvas.drawRect(
        rect,
        Paint()..color = Colors.white.withValues(alpha: renderer.flash),
      );
    }

    for (final popup in renderer._popups) {
      final left = _Popup.life - popup.age;
      final alpha = left > 20 ? 1.0 : max(0.0, left / 20);
      final image = popup.render(size.width);
      // Pops in with an overshoot, then drifts upwards.
      final pop = popup.age >= 14
          ? 1.0
          : Curves.easeOutBack.transform(popup.age / 14);
      canvas
        ..save()
        ..translate(size.width / 2, popup.y * s - popup.age * 0.7)
        ..scale(0.3 + 0.7 * pop);
      final drawn = popup.drawnSize;
      canvas
        ..drawImageRect(
          image,
          Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
          Rect.fromCenter(
            center: Offset.zero,
            width: drawn.width,
            height: drawn.height,
          ),
          Paint()
            ..filterQuality = FilterQuality.low
            ..color = Colors.white.withValues(alpha: alpha),
        )
        ..restore();
    }
    canvas.restore();
  }

  /// Faint streaks blowing across the board.
  void _paintWind(Canvas canvas, Size size, double s, int wind) {
    final paint = Paint()
      ..strokeWidth = s
      ..strokeCap = StrokeCap.round
      ..color = const Color(0x33FFFFFF);
    for (var i = 0; i < 14; i++) {
      final y = (i * 53 % (kBoardHeight - kDangerRow) + kDangerRow - 40) * s;
      final speed = 2.0 + i % 3;
      var x = (i * 71 + renderer.frame * speed * wind) % (kBoardWidth + 40) - 20;
      if (x < -20) x += kBoardWidth + 40;
      canvas.drawLine(
        Offset(x * s, y),
        Offset((x - wind * (7 + i % 4 * 2)) * s, y),
        paint,
      );
    }
  }

  void _paintBomb(Canvas canvas, double s, int x, int y, double alpha) {
    final image = renderer._bombImage;
    final rect = Rect.fromLTWH(x * s, y * s, kBombSize * s, kBombSize * s);
    if (image == null) {
      canvas.drawOval(rect, Paint()..color = kSandColors[kBomb]);
      return;
    }
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      rect,
      Paint()
        ..filterQuality = FilterQuality.none
        ..color = Colors.white.withValues(alpha: alpha),
    );
  }

  /// Shows what the aimed bomb is going to destroy.
  void _paintBlastArea(Canvas canvas, double s) {
    final session = renderer.session;
    final x = session.pieceX;
    var y = 0;
    bool free(int row) {
      for (var dx = 0; dx < kBombSize; dx++) {
        if (session.world.cellAt(x + dx, row) != kEmpty) return false;
      }
      return true;
    }

    while (y + kBombSize < kBoardHeight && free(y + kBombSize)) {
      y++;
    }
    final centre = Offset((x + kBombSize / 2) * s, (y + kBombSize / 2) * s);
    canvas
      ..drawCircle(
        centre,
        kBombRadius * s,
        Paint()..color = const Color(0x22FF8A1F),
      )
      ..drawCircle(
        centre,
        kBombRadius * s,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0x99FFB04D),
      );
  }

  void _paintPiece(Canvas canvas, Size size, double s) {
    final session = renderer.session;
    final piece = session.current;
    final color = sandColor(piece.color, renderer.frame ~/ 8);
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
    if (piece.isBomb) {
      _paintBlastArea(canvas, s);
      _paintBomb(canvas, s, session.pieceX, 0, alpha);
      return;
    }
    for (final (n, (bx, by)) in piece.blocks.indexed) {
      final blockColor =
          sandColor(piece.colorOf(n), renderer.frame ~/ 8 + n * 2);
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
      if (piece.isIce) {
        canvas.drawRect(
          rect.deflate(s),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5 * s
            ..color = Colors.white.withValues(alpha: alpha),
        );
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
  Widget build(BuildContext context) => piece.isBomb
      ? const SizedBox(
          width: 38,
          height: 30,
          child: Center(child: Art('bomb', width: 28, height: 28)),
        )
      : CustomPaint(
          size: const Size(38, 30),
          painter: _PreviewPainter(piece),
        );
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
      final cell = piece.colorOf(n);
      paint.color = sandColor(cell, n * 2);
      final rect = origin + Offset(x * block, y * block) &
          const Size(block - 1, block - 1);
      canvas.drawRect(rect, paint);
      if (isLiquid(cell)) {
        canvas.drawRect(
          Rect.fromLTWH(rect.left, rect.top, rect.width, 2),
          Paint()..color = Colors.white,
        );
      } else if (isFrozen(cell)) {
        canvas.drawRect(
          rect.deflate(0.8),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = Colors.white,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_PreviewPainter old) => old.piece != piece;
}
