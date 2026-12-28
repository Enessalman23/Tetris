import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'themes.dart';

/// Paints the empty board of [theme] inside [rect]: its shading and whatever
/// drifts across it. [frame] moves the drifting things.
void paintScenery(
  Canvas canvas,
  Rect rect,
  GameTheme theme, [
  int frame = 0,
]) {
  canvas.drawRect(
    rect,
    Paint()
      ..shader = ui.Gradient.linear(
        rect.topCenter,
        rect.bottomCenter,
        [theme.boardTop, theme.boardBottom],
      ),
  );
  // One unit is a hundredth of the width.
  final u = rect.width / 100;
  final paint = Paint();

  /// The [i]th of a fixed scatter of places, sinking by [fall] units a frame.
  Offset place(int i, [double fall = 0]) {
    final x = (i * 37.7 + sin(frame * 0.02 + i) * (fall == 0 ? 0 : 3)) % 100;
    final height = rect.height / u;
    final y = (i * 61.3 + frame * fall * (0.6 + i % 3 * 0.3)) % height;
    return rect.topLeft + Offset(x * u, y * u);
  }

  canvas
    ..save()
    ..clipRect(rect);
  switch (theme.grain) {
    case Grain.sandy:
      // Far dunes along the floor.
      for (var i = 0; i < 2; i++) {
        final base = rect.bottom - (92 - i * 22) * u;
        final path = Path()..moveTo(rect.left, rect.bottom);
        for (var x = 0; x <= 100; x += 5) {
          path.lineTo(
            rect.left + x * u,
            base + sin(x / 17 + i * 2.4) * 7 * u,
          );
        }
        path
          ..lineTo(rect.right, rect.bottom)
          ..close();
        canvas.drawPath(
          path,
          paint..color = theme.accent.withValues(alpha: 0.11),
        );
      }
    case Grain.neon:
      // A retro grid, both ways.
      paint.color = theme.accent.withValues(alpha: 0.2);
      for (var y = rect.top + 10 * u; y < rect.bottom; y += 10 * u) {
        canvas.drawRect(Rect.fromLTWH(rect.left, y, rect.width, 1), paint);
      }
    case Grain.candy:
      paint.color = theme.accent.withValues(alpha: 0.22);
      for (var i = 0; i < 22; i++) {
        canvas.drawCircle(place(i, 0.05), (2.5 + i % 3) * u, paint);
      }
    case Grain.gem:
      // Stars that come and go.
      for (var i = 0; i < 26; i++) {
        final glint = (sin(frame * 0.05 + i * 1.7) + 1) / 2;
        final at = place(i);
        final r = (0.6 + glint * 2) * u;
        paint
          ..color = theme.accent.withValues(alpha: 0.15 + glint * 0.45)
          ..strokeWidth = max(1, 0.5 * u);
        canvas
          ..drawLine(at - Offset(r, 0), at + Offset(r, 0), paint)
          ..drawLine(at - Offset(0, r), at + Offset(0, r), paint);
      }
    case Grain.dusk:
      // The setting sun, cut by thin bands of cloud.
      final sun = Offset(rect.center.dx, rect.bottom - 100 * u);
      canvas.drawCircle(
        sun,
        24 * u,
        paint..color = theme.accent.withValues(alpha: 0.45),
      );
      for (var i = 0; i < 4; i++) {
        canvas.drawRect(
          Rect.fromLTWH(
            rect.left,
            sun.dy + (i * 6 + 2) * u,
            rect.width,
            (1 + i * 0.5) * u,
          ),
          Paint()..color = theme.boardBottom.withValues(alpha: 0.85),
        );
      }
    case Grain.ember:
      // Sparks rising from the heat.
      for (var i = 0; i < 30; i++) {
        paint.color = theme.accent.withValues(alpha: 0.4 + i % 4 * 0.15);
        final at = place(i, -0.18);
        canvas.drawRect(at & Size.square((0.7 + i % 3 * 0.5) * u), paint);
      }
    case Grain.leaf:
      paint.color = theme.accent.withValues(alpha: 0.42);
      for (var i = 0; i < 18; i++) {
        final at = place(i, 0.09);
        canvas
          ..save()
          ..translate(at.dx, at.dy)
          ..rotate(i + frame * 0.01)
          ..drawOval(
            Rect.fromCenter(center: Offset.zero, width: 8 * u, height: 3.8 * u),
            paint,
          )
          ..restore();
      }
    case Grain.frost:
      // Snow.
      paint.color = theme.accent.withValues(alpha: 0.45);
      for (var i = 0; i < 40; i++) {
        canvas.drawCircle(place(i, 0.12), (0.4 + i % 3 * 0.35) * u, paint);
      }
  }
  canvas.restore();
}
