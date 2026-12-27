import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../game/sand_world.dart';
import '../game/session.dart';
import 'widgets.dart';

/// The different ways a group can blow up. They are played in turn.
enum ExplosionStyle { blast, geyser, fireworks, vortex, lightning }

/// What a particle looks like and how it moves.
enum _Kind {
  /// A thrown sand grain: heavy, bounces off the floor.
  debris,

  /// A hot streak that flies fast and burns out.
  spark,

  /// A soft flash of coloured light.
  glow,

  /// A slow, growing cloud of dust.
  dust,

  /// A grain circling into the centre of a vortex.
  swirl,
}

class _Particle {
  _Particle(
    this.kind,
    this.x,
    this.y,
    this.vx,
    this.vy,
    this.color,
    this.life,
    this.size,
    this.delay,
  ) : maxLife = life;

  final _Kind kind;
  double x;
  double y;
  double vx;
  double vy;
  final Color color;
  int life;
  final int maxLife;
  final double size;

  /// Steps before it appears, so the blast ripples from left to right.
  int delay;

  /// Vortex grains only: the centre they circle, and where on the circle.
  double cx = 0;
  double cy = 0;
  double angle = 0;
  double radius = 0;
  double spin = 0;
}

/// A jagged streak of lightning.
class _Bolt {
  _Bolt(this.points, this.color, this.delay);
  final List<Offset> points;
  final Color color;
  int delay;
  int age = 0;
  static const int life = 20;
}

class _Ring {
  _Ring(this.x, this.y, this.color, this.delay);
  final double x;
  final double y;
  final Color color;
  int delay;
  int age = 0;
  static const int life = 34;
}

/// The explosion effect, drawn with additive blending on the GPU. All
/// positions are in grains.
class ExplosionFx {
  ExplosionFx() : _sprite = _softDot();

  final Random _rng = Random();
  final List<_Particle> _particles = [];
  final List<_Ring> _rings = [];
  final List<_Bolt> _bolts = [];
  final ui.Image _sprite;

  static const int _spriteSize = 64;
  static const int _maxParticles = 1800;

  /// A round blob that fades to nothing, used for light and dust.
  static ui.Image _softDot() {
    final recorder = ui.PictureRecorder();
    const centre = Offset(_spriteSize / 2, _spriteSize / 2);
    Canvas(recorder).drawCircle(
      centre,
      _spriteSize / 2,
      Paint()
        ..shader = ui.Gradient.radial(
          centre,
          _spriteSize / 2,
          const [Color(0xFFFFFFFF), Color(0x88FFFFFF), Color(0x00FFFFFF)],
          const [0, 0.4, 1],
        ),
    );
    return recorder.endRecording().toImageSync(_spriteSize, _spriteSize);
  }

  bool get isActive =>
      _particles.isNotEmpty || _rings.isNotEmpty || _bolts.isNotEmpty;

  double _spread(double amount) => (_rng.nextDouble() - 0.5) * amount;

  void _add(_Particle p) {
    if (_particles.length < _maxParticles) _particles.add(p);
  }

  void burst(ExplodeEvent event, ExplosionStyle style) {
    final grains = event.grains;
    if (grains.isEmpty) return;
    final power = 1 + min(event.combo - 1, 4) * 0.15;
    var sumX = 0, sumY = 0;
    for (final g in grains) {
      sumX += g.x;
      sumY += g.y;
    }
    final centre = Offset(sumX / grains.length, sumY / grains.length);
    final lead = grains.firstWhere(
      (g) => g.color != kRainbow,
      orElse: () => grains.first,
    );
    final main = sandColor(lead.color);
    switch (style) {
      case ExplosionStyle.blast:
        _blast(grains, power);
        _ringRow(centre.dy, main);
      case ExplosionStyle.geyser:
        _geyser(grains, power);
      case ExplosionStyle.fireworks:
        _fireworks(grains, centre, main, power);
      case ExplosionStyle.vortex:
        _vortex(grains, centre, main, power);
      case ExplosionStyle.lightning:
        _lightning(grains, centre, main, power);
    }
  }

  /// A bomb going off at [at], throwing the sand it destroyed.
  void boom(List<ClearedGrain> grains, Offset at) {
    const fire = Color(0xFFFF8A1F);
    _glow(at.dx, at.dy, const Color(0xFFFFF3C4), 90, 0);
    _glow(at.dx, at.dy, fire, 130, 3);
    _rings
      ..add(_Ring(at.dx, at.dy, const Color(0xFFFFD76A), 0))
      ..add(_Ring(at.dx, at.dy, fire, 6));
    for (var k = 0; k < 110; k++) {
      _spark(
        at.dx,
        at.dy,
        _rng.nextDouble() * pi * 2,
        2 + _rng.nextDouble() * 6,
        k.isEven ? fire : const Color(0xFFFFE9A0),
        0,
        life: 18,
      );
    }
    for (final g in _sample(grains, 500)) {
      _debrisFrom(
        g,
        (g.x - at.dx) * 0.13 + _spread(1),
        (g.y - at.dy) * 0.11 - 1.5 - _rng.nextDouble() * 3,
        0,
      );
    }
    for (var k = 0; k < 16; k++) {
      _add(_Particle(
        _Kind.dust,
        at.dx + _spread(36),
        at.dy + _spread(28),
        _spread(0.9),
        -0.3 - _rng.nextDouble() * 0.8,
        const Color(0xFF5A5058),
        45 + _rng.nextInt(35),
        14 + _rng.nextDouble() * 14,
        3,
      ));
    }
  }

  /// Splinters of a broken platform.
  void chips(List<ClearedGrain> grains) {
    for (final g in _sample(grains, 220)) {
      _add(_Particle(
        _Kind.debris,
        g.x.toDouble(),
        g.y.toDouble(),
        _spread(3),
        -1 - _rng.nextDouble() * 3,
        _rng.nextBool() ? const Color(0xFFA56A35) : const Color(0xFFD09A5B),
        40 + _rng.nextInt(30),
        1.6 + _rng.nextDouble() * 2,
        0,
      ));
    }
  }

  /// Green bubbles and fumes where acid is eating.
  void fizz(List<ClearedGrain> grains) {
    for (final g in _sample(grains, 3)) {
      _spark(g.x.toDouble(), g.y.toDouble(), -pi / 2 + _spread(1.6),
          0.6 + _rng.nextDouble(), const Color(0xFFB6FF5A), 0,
          life: 14, lift: 0.4);
      if (_rng.nextInt(4) == 0) {
        _add(_Particle(
          _Kind.dust,
          g.x.toDouble(),
          g.y - 3,
          _spread(0.3),
          -0.5,
          const Color(0xFF5E7A34),
          30 + _rng.nextInt(20),
          9,
          0,
        ));
      }
    }
  }

  /// A flame tongue with an ember flying off it, for the burning board.
  void flame(double x, double y) {
    _add(_Particle(
      _Kind.glow,
      x,
      y,
      0,
      0,
      _rng.nextBool() ? const Color(0xFFFF7A1A) : const Color(0xFFFF3D0A),
      12 + _rng.nextInt(12),
      12 + _rng.nextDouble() * 16,
      0,
    ));
    if (_rng.nextInt(3) == 0) {
      _spark(x, y, -pi / 2 + _spread(1), 1 + _rng.nextDouble() * 3,
          const Color(0xFFFFC14D), 0, life: 22, lift: 1);
    }
    if (_rng.nextInt(7) == 0) {
      _add(_Particle(
        _Kind.dust,
        x,
        y - 4,
        _spread(0.4),
        -0.8 - _rng.nextDouble(),
        const Color(0xFF4A4248),
        40 + _rng.nextInt(30),
        14 + _rng.nextDouble() * 12,
        0,
      ));
    }
  }

  /// Fireworks for a won level.
  void celebrate() => _fireworks(
        const [],
        const Offset(kBoardWidth / 2, 210),
        kSandColors[4],
        1,
      );

  /// Picks grains evenly so big and small explosions both look full.
  Iterable<ClearedGrain> _sample(List<ClearedGrain> grains, int about) sync* {
    final stride = max(1, grains.length ~/ about);
    for (var i = 0; i < grains.length; i += stride) {
      yield grains[i];
    }
  }

  void _ringRow(double y, Color color) {
    for (var i = 0; i < 3; i++) {
      _rings.add(_Ring(kBoardWidth * (0.2 + 0.3 * i), y, color, i * 3));
    }
  }

  void _debrisFrom(
    ClearedGrain g,
    double vx,
    double vy,
    int delay, {
    int life = 40,
  }) {
    _add(_Particle(
      _Kind.debris,
      g.x.toDouble(),
      g.y.toDouble(),
      vx,
      vy,
      Color.lerp(
        sandColor(g.color, g.x ~/ 12),
        Colors.white,
        _rng.nextDouble() * 0.35,
      )!,
      life + _rng.nextInt(36),
      1.2 + _rng.nextDouble() * 1.8,
      delay,
    ));
  }

  void _spark(
    double x,
    double y,
    double angle,
    double speed,
    Color color,
    int delay, {
    int life = 14,
    double lift = 1.5,
  }) {
    _add(_Particle(
      _Kind.spark,
      x,
      y,
      cos(angle) * speed,
      sin(angle) * speed - lift,
      color,
      life + _rng.nextInt(20),
      0.9,
      delay,
    ));
  }

  void _glow(double x, double y, Color color, double size, int delay) {
    _add(_Particle(
      _Kind.glow,
      x,
      y,
      0,
      0,
      color,
      16 + _rng.nextInt(10),
      size,
      delay,
    ));
  }

  void _dust(ClearedGrain g, int delay) {
    _add(_Particle(
      _Kind.dust,
      g.x + _spread(6),
      g.y + _spread(6),
      _spread(0.6),
      -_rng.nextDouble() * 0.5,
      Color.lerp(sandColor(g.color, g.x ~/ 12), const Color(0xFF8A7A6A), 0.65)!,
      50 + _rng.nextInt(30),
      10 + _rng.nextDouble() * 10,
      delay + 4,
    ));
  }

  Color _hot(ClearedGrain g) => Color.lerp(
        sandColor(g.color, g.x ~/ 12),
        const Color(0xFFFFF3C4),
        0.6,
      )!;

  int _ripple(ClearedGrain g) => g.x * 10 ~/ kBoardWidth;

  /// Fire and debris in every direction.
  void _blast(List<ClearedGrain> grains, double power) {
    var i = 0;
    for (final g in _sample(grains, 700)) {
      final delay = _ripple(g);
      _debrisFrom(
        g,
        _spread(3.2) * power,
        (-_rng.nextDouble() * 4.2 - 0.6) * power,
        delay,
      );
      if (i % 4 == 0) {
        _spark(
          g.x.toDouble(),
          g.y.toDouble(),
          _rng.nextDouble() * pi * 2,
          (2.5 + _rng.nextDouble() * 4.5) * power,
          _hot(g),
          delay,
        );
      }
      if (i % 22 == 0) {
        _glow(g.x.toDouble(), g.y.toDouble(), sandColor(g.color, g.x ~/ 12),
            22 + _rng.nextDouble() * 20, delay);
        _dust(g, delay);
      }
      i++;
    }
  }

  /// Columns of sand shoot up one after another.
  void _geyser(List<ClearedGrain> grains, double power) {
    var i = 0;
    for (final g in _sample(grains, 800)) {
      final jet = g.x * 6 ~/ kBoardWidth;
      final jetX = (jet + 0.5) * kBoardWidth / 6;
      final delay = jet * 4;
      _debrisFrom(
        g,
        (jetX - g.x) * 0.04 + _spread(0.5),
        -(4 + _rng.nextDouble() * 4.5) * power,
        delay + _rng.nextInt(6),
      );
      if (i % 30 == 0) {
        _glow(jetX + _spread(8), g.y - _rng.nextDouble() * 30,
            sandColor(g.color, g.x ~/ 12), 26, delay);
        _spark(jetX, g.y.toDouble(), -pi / 2 + _spread(0.5), 7 * power,
            _hot(g), delay);
        _dust(g, delay);
      }
      i++;
    }
  }

  /// Rockets leave the sand and open into coloured spheres higher up.
  void _fireworks(
    List<ClearedGrain> grains,
    Offset centre,
    Color main,
    double power,
  ) {
    for (final g in _sample(grains, 350)) {
      _debrisFrom(g, _spread(1.4), -_rng.nextDouble() * 1.6, _ripple(g));
    }
    for (var shell = 0; shell < 5; shell++) {
      final x = kBoardWidth * (0.12 + 0.19 * shell) + _spread(12);
      final y = max(30.0, centre.dy - 50 - _rng.nextDouble() * 90);
      final delay = 4 + shell * 7;
      final color = shell.isEven
          ? main
          : kSandColors[1 + _rng.nextInt(kColorCount)];
      _glow(x, y, color, 70, delay);
      for (var k = 0; k < 46; k++) {
        _spark(
          x,
          y,
          k / 46 * pi * 2,
          (k.isEven ? 4.4 : 2.6) * power,
          Color.lerp(color, Colors.white, 0.3)!,
          delay,
          life: 24,
          lift: 0.3,
        );
      }
    }
  }

  /// The sand spirals into a point, then bursts out of it.
  void _vortex(
    List<ClearedGrain> grains,
    Offset centre,
    Color main,
    double power,
  ) {
    final eye = Offset(centre.dx, max(70.0, centre.dy - 45));
    const collapse = 40;
    for (final g in _sample(grains, 650)) {
      final from = Offset(g.x - eye.dx, g.y - eye.dy);
      final p = _Particle(
        _Kind.swirl,
        g.x.toDouble(),
        g.y.toDouble(),
        0,
        0,
        sandColor(g.color, g.x ~/ 12),
        collapse - _rng.nextInt(6),
        1.4 + _rng.nextDouble() * 1.4,
        0,
      )
        ..cx = eye.dx
        ..cy = eye.dy
        ..angle = atan2(from.dy, from.dx)
        ..radius = from.distance
        ..spin = _rng.nextDouble() * 0.16;
      _add(p);
    }
    _glow(eye.dx, eye.dy, Colors.white, 46, collapse - 10);
    _glow(eye.dx, eye.dy, main, 110, collapse - 6);
    for (var k = 0; k < 110; k++) {
      _spark(
        eye.dx,
        eye.dy,
        _rng.nextDouble() * pi * 2,
        (3 + _rng.nextDouble() * 5) * power,
        Color.lerp(main, Colors.white, _rng.nextDouble())!,
        collapse - 6,
        lift: 0,
      );
    }
    _rings.add(_Ring(eye.dx, eye.dy, main, collapse - 6));
    _rings.add(_Ring(eye.dx, eye.dy, Colors.white, collapse - 2));
  }

  /// Bolts crackle along the group and it shatters under them.
  void _lightning(
    List<ClearedGrain> grains,
    Offset centre,
    Color main,
    double power,
  ) {
    for (var b = 0; b < 3; b++) {
      final points = <Offset>[
        for (var x = 0.0; x <= kBoardWidth; x += 10)
          Offset(x, centre.dy + _spread(26)),
      ];
      _bolts.add(_Bolt(points, main, b * 5));
      for (var n = 1; n < points.length; n += 3) {
        // A branch leaping upwards out of the main bolt.
        final start = points[n];
        _bolts.add(_Bolt(
          [
            start,
            start + Offset(_spread(18), -14 - _rng.nextDouble() * 12),
            start + Offset(_spread(30), -30 - _rng.nextDouble() * 24),
          ],
          main,
          b * 5 + 2,
        ));
        _glow(start.dx, start.dy, main, 34, b * 5);
      }
    }
    var i = 0;
    for (final g in _sample(grains, 600)) {
      final delay = 6 + _rng.nextInt(8);
      _debrisFrom(g, _spread(5) * power, -_rng.nextDouble() * 2.2, delay,
          life: 30);
      if (i % 3 == 0) {
        _spark(
          g.x.toDouble(),
          g.y.toDouble(),
          -pi / 2 + _spread(2.4),
          (2 + _rng.nextDouble() * 6) * power,
          Color.lerp(main, Colors.white, 0.75)!,
          delay,
        );
      }
      i++;
    }
  }

  /// Advances the effect by one 1/60 s step.
  void tick() {
    for (final p in _particles) {
      if (p.delay > 0) {
        p.delay--;
        continue;
      }
      p.life--;
      p
        ..x += p.vx
        ..y += p.vy;
      switch (p.kind) {
        case _Kind.debris:
          p.vy += 0.24;
          if (p.y > kBoardHeight - 1 && p.vy > 0) {
            p
              ..y = kBoardHeight - 1
              ..vy *= -0.42
              ..vx *= 0.7;
          }
          if (p.x < 0 || p.x > kBoardWidth) p.vx = -p.vx * 0.6;
        case _Kind.spark:
          p
            ..vx *= 0.9
            ..vy = p.vy * 0.9 + 0.12;
        case _Kind.dust:
          p
            ..vx *= 0.97
            ..vy *= 0.97;
        case _Kind.glow:
          break;
        case _Kind.swirl:
          p
            // Inner grains circle faster, which winds them into arms.
            ..angle += 0.06 + p.spin + 5 / (p.radius + 16)
            // Slow at first, then sucked in.
            ..radius *= p.life > 16 ? 0.975 : 0.86
            ..x = p.cx + cos(p.angle) * p.radius
            ..y = p.cy + sin(p.angle) * p.radius;
      }
    }
    _particles.removeWhere((p) => p.life <= 0);
    for (final r in _rings) {
      if (r.delay > 0) {
        r.delay--;
      } else {
        r.age++;
      }
    }
    _rings.removeWhere((r) => r.age >= _Ring.life);
    for (final b in _bolts) {
      if (b.delay > 0) {
        b.delay--;
      } else {
        b.age++;
      }
    }
    _bolts.removeWhere((b) => b.age >= _Bolt.life);
  }

  /// Draws on a canvas where one grain is [s] pixels wide.
  void paint(Canvas canvas, double s) {
    _sprites(canvas, s, _Kind.dust, BlendMode.srcOver);
    _debris(canvas, s);
    _sprites(canvas, s, _Kind.glow, BlendMode.plus);
    _sparks(canvas, s);
    _lightningBolts(canvas, s);
    _ringsGlow(canvas, s);
  }

  // Soft edges are layered strokes: a blur mask costs an offscreen pass for
  // every shape and made the frame rate dip.
  void _ringsGlow(Canvas canvas, double s) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..blendMode = BlendMode.plus;
    for (final r in _rings) {
      if (r.delay > 0) continue;
      final t = r.age / _Ring.life;
      final radius = (6 + 62 * (1 - pow(1 - t, 3))) * s;
      final oval = Rect.fromCenter(
        center: Offset(r.x * s, r.y * s),
        width: radius * 2,
        height: radius * 0.9,
      );
      final width = (1 - t) * 7 * s + 1;
      final color = Color.lerp(r.color, Colors.white, 0.5)!;
      canvas
        ..drawOval(
          oval,
          paint
            ..strokeWidth = width + 5 * s
            ..color = color.withValues(alpha: (1 - t) * 0.22),
        )
        ..drawOval(
          oval,
          paint
            ..strokeWidth = width
            ..color = color.withValues(alpha: (1 - t) * 0.65),
        );
    }
  }

  void _sprites(Canvas canvas, double s, _Kind kind, BlendMode blend) {
    final transforms = <RSTransform>[];
    final sources = <Rect>[];
    final colors = <Color>[];
    const source = Rect.fromLTWH(
      0,
      0,
      _spriteSize + 0.0,
      _spriteSize + 0.0,
    );
    for (final p in _particles) {
      if (p.kind != kind || p.delay > 0) continue;
      final t = p.life / p.maxLife;
      final grow = kind == _Kind.dust ? 1 + (1 - t) * 1.6 : 0.6 + (1 - t);
      transforms.add(RSTransform.fromComponents(
        rotation: 0,
        scale: p.size * grow * s / _spriteSize,
        anchorX: _spriteSize / 2,
        anchorY: _spriteSize / 2,
        translateX: p.x * s,
        translateY: p.y * s,
      ));
      sources.add(source);
      colors.add(p.color.withValues(alpha: t * (kind == _Kind.dust ? 0.3 : 0.75)));
    }
    if (transforms.isEmpty) return;
    canvas.drawAtlas(
      _sprite,
      transforms,
      sources,
      colors,
      BlendMode.modulate,
      null,
      Paint()
        ..blendMode = blend
        ..filterQuality = FilterQuality.low,
    );
  }

  // Grains and sparks are collected into one triangle list each, so hundreds
  // of them cost a single draw call.
  final Float32List _corners = Float32List(_maxParticles * 12);
  final Int32List _tints = Int32List(_maxParticles * 6);
  int _quads = 0;

  /// Adds a four sided shape, its corners given in order.
  void _quad(
    double ax,
    double ay,
    double bx,
    double by,
    double cx,
    double cy,
    double dx,
    double dy,
    int tint,
  ) {
    var i = _quads * 12;
    for (final v in [ax, ay, bx, by, cx, cy, ax, ay, cx, cy, dx, dy]) {
      _corners[i++] = v;
    }
    _tints.fillRange(_quads * 6, _quads * 6 + 6, tint);
    _quads++;
  }

  static int _tint(Color color, double alpha) =>
      ((alpha.clamp(0.0, 1.0) * 255).round() << 24) |
      (color.toARGB32() & 0xFFFFFF);

  void _flush(Canvas canvas, BlendMode blend) {
    if (_quads == 0) return;
    final vertices = ui.Vertices.raw(
      VertexMode.triangles,
      Float32List.sublistView(_corners, 0, _quads * 12),
      colors: Int32List.sublistView(_tints, 0, _quads * 6),
    );
    // BlendMode.dst keeps the colour of each corner.
    canvas.drawVertices(vertices, BlendMode.dst, Paint()..blendMode = blend);
    vertices.dispose();
    _quads = 0;
  }

  void _debris(Canvas canvas, double s) {
    for (final p in _particles) {
      final grain = p.kind == _Kind.debris || p.kind == _Kind.swirl;
      if (!grain || p.delay > 0) continue;
      final fade = p.kind == _Kind.swirl ? 1.0 : min(1.0, p.life / 16);
      final x = p.x * s, y = p.y * s, d = p.size * s;
      _quad(x, y, x + d, y, x + d, y + d, x, y + d, _tint(p.color, fade));
    }
    _flush(canvas, BlendMode.srcOver);
  }

  void _sparks(Canvas canvas, double s) {
    for (final p in _particles) {
      if (p.kind != _Kind.spark || p.delay > 0) continue;
      final t = p.life / p.maxLife;
      final half = p.size * s * (0.5 + t) / 2;
      // Unit vector along the flight, for a streak trailing behind the head.
      final speed = sqrt(p.vx * p.vx + p.vy * p.vy);
      final ux = speed > 0 ? p.vx / speed : 1.0;
      final uy = speed > 0 ? p.vy / speed : 0.0;
      final length = speed * s * 2.2;
      final hx = p.x * s + ux * half, hy = p.y * s + uy * half;
      final tx = p.x * s - ux * (length + half);
      final ty = p.y * s - uy * (length + half);
      final ox = -uy * half, oy = ux * half;
      _quad(hx + ox, hy + oy, hx - ox, hy - oy, tx - ox, ty - oy, tx + ox,
          ty + oy, _tint(p.color, t));
    }
    _flush(canvas, BlendMode.plus);
  }

  void _lightningBolts(Canvas canvas, double s) {
    // Bolts of the same age look alike, so each group is one path.
    final paths = <(int, Color), Path>{};
    for (final b in _bolts) {
      // Flickers while it fades.
      if (b.delay > 0 || b.age % 5 == 3) continue;
      paths
          .putIfAbsent((b.age, b.color), Path.new)
          .addPolygon([for (final p in b.points) p * s], false);
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.bevel
      ..blendMode = BlendMode.plus;
    for (final MapEntry(key: (age, color), value: path) in paths.entries) {
      final t = 1 - age / _Bolt.life;
      canvas
        ..drawPath(
          path,
          paint
            ..strokeWidth = 9 * s * t
            ..color = color.withValues(alpha: t * 0.22),
        )
        ..drawPath(
          path,
          paint
            ..strokeWidth = 4.5 * s * t
            ..color = color.withValues(alpha: t * 0.55),
        )
        ..drawPath(
          path,
          paint
            ..strokeWidth = 1.4 * s
            ..color = Colors.white.withValues(alpha: t),
        );
    }
  }

  void dispose() => _sprite.dispose();
}
