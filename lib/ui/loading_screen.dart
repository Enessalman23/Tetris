import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../l10n.dart';
import 'widgets.dart';

/// Pictures decoded before the menu shows, so no screen pops in half drawn.
const List<String> _preload = [
  'bg_menu',
  'bg_game',
  'bg_map',
  'emblem',
  'button',
  'panel',
];

/// The opening screen: the hourglass, the name and a bar that fills with sand,
/// then a soft fade into [next].
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key, required this.next, this.onReady});

  final Widget next;

  /// Called once [next] is on its way, for things that would cover this screen
  /// with a system dialog.
  final VoidCallback? onReady;

  /// The shortest time the screen stays, so it never just flashes by.
  static const Duration shortest = Duration(milliseconds: 1800);

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fill = AnimationController(
    vsync: this,
    duration: LoadingScreen.shortest,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    unawaited(_load());
  }

  Future<void> _load() async {
    final pictures = Future.wait([
      for (final name in _preload)
        precacheImage(
          AssetImage('assets/images/$name.png'),
          context,
          onError: (_, _) {},
        ),
    ]).timeout(const Duration(seconds: 3), onTimeout: () => const []);
    await _fill.forward().orCancel.catchError((Object _) {});
    await pictures;
    if (!mounted) return;
    unawaited(Navigator.of(context).pushReplacement(PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 450),
      pageBuilder: (_, _, _) => widget.next,
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    )));
    widget.onReady?.call();
  }

  @override
  void dispose() {
    _fill.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Background(
          'bg_menu',
          dim: 0.35,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Art('emblem', width: 150, height: 150),
                const SizedBox(height: 8),
                const OutlineText('DUNE DROP', size: 48, color: kGold),
                const OutlineText('PUZZLE', size: 48, color: kGold),
                const SizedBox(height: 36),
                CustomPaint(
                  size: const Size(240, 24),
                  painter: _SandBar(_fill),
                ),
                const SizedBox(height: 12),
                OutlineText(say('YÜKLENİYOR', 'LOADING'), size: 16),
              ],
            ),
          ),
        ),
      );
}

/// A bar of grains that pours in from the left, one colour after another.
class _SandBar extends CustomPainter {
  _SandBar(this.progress) : super(repaint: progress);

  final Animation<double> progress;

  static const double _grain = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(6),
    );
    canvas.drawRRect(frame, Paint()..color = const Color(0xCC171020));

    final columns = (size.width - _grain * 2) ~/ _grain;
    final rows = (size.height - _grain * 2) ~/ _grain;
    final filled = Curves.easeInOut.transform(progress.value) * columns;
    final paint = Paint();
    for (var x = 0; x < columns; x++) {
      // The front of the pour is a slope, as a heap of sand would be.
      final height = ((filled - x) * 1.2).floor().clamp(0, rows);
      for (var y = 0; y < height; y++) {
        final color = 1 + (x * 5 ~/ columns + (y * 7 + x) % 11 ~/ 9) % 5;
        final shade = 0.86 + ((x * 7 + y * 13 + x * y) % 5) * 0.07;
        final base = sandColor(color);
        paint.color = Color.from(
          alpha: 1,
          red: min(1, base.r * shade),
          green: min(1, base.g * shade),
          blue: min(1, base.b * shade),
        );
        canvas.drawRect(
          Rect.fromLTWH(
            _grain + x * _grain,
            size.height - _grain * (y + 2),
            _grain,
            _grain,
          ),
          paint,
        );
      }
    }

    canvas.drawRRect(
      frame,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFF6B4A33),
    );
  }

  @override
  bool shouldRepaint(_SandBar old) => old.progress != progress;
}
