import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../game/session.dart';
import 'widgets.dart';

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

  bool get isActive => _particles.isNotEmpty || _rings.isNotEmpty;

  double _spread(double amount) => (_rng.nextDouble() - 0.5) * amount;

  void _add(_Particle p) {
    if (_particles.length < _maxParticles) _particles.add(p);
  }

  void burst(ExplodeEvent event) {
    final grains = event.grains;
    if (grains.isEmpty) return;
    final power = 1 + min(event.combo - 1, 4) * 0.15;
    var sumY = 0;
    for (final g in grains) {
      sumY += g.y;
    }
    final centreY = sumY / grains.length;

    // Sample evenly so big and small explosions both look full.
    final stride = max(1, grains.length ~/ 700);
    for (var i = 0; i < grains.length; i += stride) {
      final g = grains[i];
      final color = kSandColors[g.color];
      final delay = g.x * 10 ~/ kBoardWidth;
      _add(_Particle(
        _Kind.debris,
        g.x.toDouble(),
        g.y.toDouble(),
        _spread(3.2) * power,
        (-_rng.nextDouble() * 4.2 - 0.6) * power,
        Color.lerp(color, Colors.white, _rng.nextDouble() * 0.35)!,
        36 + _rng.nextInt(40),
        1.2 + _rng.nextDouble() * 1.8,
        delay,
      ));
      if (i % (stride * 4) == 0) {
        final angle = _rng.nextDouble() * pi * 2;
        final speed = (2.5 + _rng.nextDouble() * 4.5) * power;
        _add(_Particle(
          _Kind.spark,
          g.x.toDouble(),
          g.y.toDouble(),
          cos(angle) * speed,
          sin(angle) * speed - 1.5,
          Color.lerp(color, const Color(0xFFFFF3C4), 0.6)!,
          14 + _rng.nextInt(20),
          0.9,
          delay,
        ));
      }
      if (i % (stride * 22) == 0) {
        _add(_Particle(
          _Kind.glow,
          g.x.toDouble(),
          g.y.toDouble(),
          0,
          0,
          color,
          16 + _rng.nextInt(10),
          22 + _rng.nextDouble() * 20,
          delay,
        ));
        _add(_Particle(
          _Kind.dust,
          g.x + _spread(6),
          g.y + _spread(6),
          _spread(0.6),
          -_rng.nextDouble() * 0.5,
          Color.lerp(color, const Color(0xFF8A7A6A), 0.65)!,
          50 + _rng.nextInt(30),
          10 + _rng.nextDouble() * 10,
          delay + 4,
        ));
      }
    }
    final ringColor = kSandColors[grains.first.color];
    for (var i = 0; i < 3; i++) {
      _rings.add(_Ring(kBoardWidth * (0.2 + 0.3 * i), centreY, ringColor, i * 3));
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
  }

  /// Draws on a canvas where one grain is [s] pixels wide.
  void paint(Canvas canvas, double s) {
    _sprites(canvas, s, _Kind.dust, BlendMode.srcOver);
    _debris(canvas, s);
    _sprites(canvas, s, _Kind.glow, BlendMode.plus);
    _sparks(canvas, s);
    for (final r in _rings) {
      if (r.delay > 0) continue;
      final t = r.age / _Ring.life;
      final radius = (6 + 62 * (1 - pow(1 - t, 3))) * s;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(r.x * s, r.y * s),
          width: radius * 2,
          height: radius * 0.9,
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..blendMode = BlendMode.plus
          ..strokeWidth = (1 - t) * 7 * s + 1
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2 * s)
          ..color = Color.lerp(r.color, Colors.white, 0.5)!
              .withValues(alpha: (1 - t) * 0.8),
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

  void _debris(Canvas canvas, double s) {
    final paint = Paint();
    for (final p in _particles) {
      if (p.kind != _Kind.debris || p.delay > 0) continue;
      final fade = min(1.0, p.life / 16);
      paint.color = p.color.withValues(alpha: fade);
      final d = p.size * s;
      canvas.drawRect(Rect.fromLTWH(p.x * s, p.y * s, d, d), paint);
    }
  }

  void _sparks(Canvas canvas, double s) {
    final paint = Paint()
      ..blendMode = BlendMode.plus
      ..strokeCap = StrokeCap.round;
    for (final p in _particles) {
      if (p.kind != _Kind.spark || p.delay > 0) continue;
      final t = p.life / p.maxLife;
      final head = Offset(p.x * s, p.y * s);
      paint
        ..color = p.color.withValues(alpha: t)
        ..strokeWidth = p.size * s * (0.5 + t);
      canvas.drawLine(head, head - Offset(p.vx, p.vy) * (s * 2.2), paint);
    }
  }

  void dispose() => _sprite.dispose();
}
