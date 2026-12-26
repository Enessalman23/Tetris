import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../game/level.dart';
import '../game/levels.dart';
import '../game/pieces.dart';
import '../game/sand_world.dart';
import '../game/session.dart';
import '../services/sfx.dart';
import '../services/storage.dart';
import 'board.dart';
import 'widgets.dart';

/// About 1.3 seconds between winning or losing and the end screen.
const int kEndDelaySteps = 80;

/// Plays one classic game ([level] null) or one challenge level.
class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.storage, this.level, this.seed});

  final Storage storage;
  final LevelDef? level;
  final int? seed;

  @override
  State<GameScreen> createState() => GameScreenState();
}

class GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _step = Duration(microseconds: 16667);

  late final GameSession session = GameSession(
    level: widget.level,
    seed: widget.seed ??
        (widget.level == null ? DateTime.now().millisecondsSinceEpoch : null),
  );
  late final BoardRenderer _renderer = BoardRenderer(session);
  late final Ticker _ticker = createTicker(_onTick);

  Duration _last = Duration.zero;
  Duration _pending = Duration.zero;
  bool _paused = false;
  int _stars = 0;

  /// Steps to wait so the last explosion is seen before the end screen.
  int _endDelay = 0;
  bool _showEnd = false;

  double _dragGrains = 0;
  Offset _dragTotal = Offset.zero;
  double _grainSize = 4;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_renderer.loadTextures());
    _ticker.start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _renderer.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _pause();
  }

  void _onTick(Duration now) {
    // Fixed time step, never more than three steps behind.
    _pending += now - _last;
    _last = now;
    if (_pending > _step * 3) _pending = _step * 3;
    var stepped = false;
    var hudChanged = false;
    while (_pending >= _step) {
      _pending -= _step;
      if (_paused) continue;
      final before = (session.aimLeft / 60).ceil();
      for (final event in session.tick()) {
        _handle(event);
        hudChanged = true;
      }
      if (before != (session.aimLeft / 60).ceil()) hudChanged = true;
      _renderer.tickEffects();
      if (_endDelay > 0 && --_endDelay == 0) {
        _showEnd = true;
        hudChanged = true;
      }
      stepped = true;
    }
    if (stepped) _renderer.refresh();
    if (hudChanged) setState(() {});
  }

  void _handle(GameEvent event) {
    switch (event) {
      case DropEvent():
        Sfx.play(event.color == kWater ? 'splash' : 'drop');
      case BombEvent():
        Sfx.play('boom');
        _renderer.boom(event);
      case MatchEvent():
        Sfx.play('match');
      case ExplodeEvent():
        Sfx.play('explode');
        if (event.combo > 1) Sfx.play('combo');
        _renderer.explode(event);
      case UnlockEvent():
        _renderer.announce(event.message);
      case EndEvent():
        _finish(event.won);
    }
  }

  void _finish(bool won) {
    Sfx.play(won ? 'win' : 'lose');
    if (won) {
      _renderer.celebrate();
      _endDelay = kEndDelaySteps;
    } else {
      _renderer.burn();
      Sfx.play('burn');
      _endDelay = kBurnSteps + 20;
    }
    final level = widget.level;
    if (level == null) {
      unawaited(widget.storage.saveScore(session.score));
    } else if (won) {
      _stars = level.starsFor(session.piecesUsed);
      unawaited(widget.storage.saveStars(level.id, _stars));
    }
  }

  void _drop() {
    if (_paused) return;
    session.requestDrop();
    // Events are delivered by the next tick.
    setState(() {});
  }

  void _pause() {
    if (!_paused && session.status == GameStatus.playing && mounted) {
      setState(() => _paused = true);
    }
  }

  void _restart() => _replace(widget.level);

  void _replace(LevelDef? level) {
    unawaited(Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
      builder: (_) => GameScreen(storage: widget.storage, level: level),
    )));
  }

  void _leave() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    final over = session.status != GameStatus.playing;
    return PopScope(
      canPop: _paused || over,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _pause();
      },
      child: Scaffold(
        body: Stack(
          children: [
            Background(
              'bg_game',
              child: Column(
                children: [
                  _hud(),
                  Expanded(child: _boardArea()),
                  _controls(),
                ],
              ),
            ),
            if (_paused) _pauseOverlay(),
            if (_showEnd) _endOverlay(),
          ],
        ),
      ),
    );
  }

  Widget _hud() {
    final level = widget.level;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Row(
        children: [
          IconArtButton(icon: 'ic_pause', label: 'Duraklat', onTap: _pause),
          const SizedBox(width: 10),
          Expanded(
            child: level == null
                ? _stat('SKOR', '${session.score}')
                : _stat(
                    _goalLabel(level),
                    '${session.progress.$1}/${session.progress.$2}',
                  ),
          ),
          Expanded(
            child: level == null
                ? _stat('EN İYİ', '${widget.storage.bestScore}')
                : _stat('BLOK', '${session.piecesLeft}'),
          ),
          Column(
            children: [
              const OutlineText('SIRADA', size: 12, color: kGold),
              const SizedBox(height: 4),
              Row(
                children: [
                  // The very next piece is bright, later ones fade.
                  for (var i = 0; i < session.upcoming.length; i++)
                    Opacity(
                      key: Key('next_$i'),
                      opacity: 1 - i * 0.22,
                      child: PiecePreview(session.upcoming[i]),
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _goalLabel(LevelDef level) => switch (level.goal) {
        GoalType.clears => 'PATLAT',
        GoalType.score => 'PUAN',
        GoalType.collect => kColorNames[level.color].toUpperCase(),
        GoalType.dig => 'KAZI',
      };

  Widget _stat(String title, String value) => Column(
        children: [
          FittedBox(child: OutlineText(title, size: 12, color: kGold)),
          FittedBox(child: OutlineText(value, size: 22)),
        ],
      );

  Widget _boardArea() {
    return GestureDetector(
      key: const Key('board'),
      behavior: HitTestBehavior.opaque,
      onPanStart: (_) {
        _dragGrains = session.pieceX.toDouble();
        _dragTotal = Offset.zero;
      },
      onPanUpdate: (details) {
        if (_paused) return;
        _dragTotal += details.delta;
        _dragGrains = (_dragGrains + details.delta.dx / _grainSize * 1.25)
            .clamp(0, kBoardWidth - session.current.widthInGrains)
            .toDouble();
        session.moveTo(_dragGrains.round());
        _renderer.refresh();
      },
      onPanEnd: (_) {
        // Letting go drops the block; swiping upwards cancels.
        final cancelled = _dragTotal.dy < -60;
        if (!cancelled && _dragTotal.distance > 12) _drop();
      },
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: AspectRatio(
            aspectRatio: kBoardWidth / kBoardHeight,
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFFB8863B), width: 3),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  _grainSize = constraints.maxWidth / kBoardWidth;
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      CustomPaint(painter: BoardPainter(_renderer)),
                      _timer(),
                      if (widget.level?.hint != null &&
                          session.piecesUsed == 0)
                        _hint(widget.level!.hint!)
                      else if (session.status == GameStatus.playing &&
                          _specialHint != null)
                        _hint(_specialHint!),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _timer() {
    final seconds = (session.aimLeft / 60).ceil();
    if (seconds <= 0 || seconds > 5) return const SizedBox.shrink();
    return Positioned(
      right: 6,
      top: 4,
      child: OutlineText(
        '$seconds',
        size: 26,
        color: seconds <= 2 ? const Color(0xFFFF6B6B) : Colors.white,
      ),
    );
  }

  /// Says what the aimed piece does, when it is a special one.
  String? get _specialHint => switch (session.current.color) {
        kBomb => 'BOMBA: düştüğü yeri uçurur',
        kWater => 'SU: kumu düzleştirir, sonra uçar',
        kRainbow => 'GÖKKUŞAĞI: her renkle eşleşir',
        _ => null,
      };

  Widget _hint(String text) => Positioned(
        left: 16,
        right: 16,
        top: _grainSize * (kDangerRow + 24),
        child: IgnorePointer(child: OutlineText(text, size: 17)),
      );

  Widget _controls() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
        child: GameButton(
          label: 'BIRAK',
          width: 240,
          height: 60,
          fontSize: 24,
          onTap: _drop,
        ),
      );

  Widget _scrim(Widget child) =>
      ColoredBox(color: const Color(0xB3000000), child: child);

  Widget _pauseOverlay() => _scrim(
        GamePanel(
          children: [
            const OutlineText('DURAKLATILDI', size: 24, color: kGold),
            const SizedBox(height: 16),
            GameButton(
              label: 'DEVAM',
              icon: 'ic_play',
              onTap: () => setState(() => _paused = false),
            ),
            const SizedBox(height: 8),
            GameButton(
              label: 'BAŞTAN',
              icon: 'ic_restart',
              onTap: _restart,
            ),
            const SizedBox(height: 8),
            GameButton(label: 'ÇIKIŞ', icon: 'ic_home', onTap: _leave),
          ],
        ),
      );

  Widget _endOverlay() {
    final level = widget.level;
    final won = session.status == GameStatus.won;
    final hasNext = won && level != null && level.id < kLevels.length;
    final title = won
        ? 'BAŞARDIN!'
        : level == null
            ? 'OYUN BİTTİ'
            : 'OLMADI';
    return _scrim(
      GamePanel(
        children: [
          OutlineText(title, size: 30, color: kGold),
          const SizedBox(height: 12),
          if (won && level != null)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < 3; i++)
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: Duration(milliseconds: 400 + i * 250),
                    curve: Curves.elasticOut,
                    builder: (_, value, child) =>
                        Transform.scale(scale: value, child: child),
                    child: Opacity(
                      opacity: i < _stars ? 1 : 0.2,
                      child: const Art('ic_star', width: 56, height: 56),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 8),
          OutlineText('Skor: ${session.score}', size: 20),
          if (level == null)
            OutlineText('En iyi: ${widget.storage.bestScore}', size: 16),
          const SizedBox(height: 16),
          if (hasNext) ...[
            GameButton(
              label: 'SONRAKİ',
              icon: 'ic_play',
              onTap: () => _replace(kLevels[level.id]),
            ),
            const SizedBox(height: 8),
          ],
          GameButton(label: 'YENİDEN OYNA', icon: 'ic_restart', onTap: _restart),
          const SizedBox(height: 8),
          GameButton(label: 'MENÜ', icon: 'ic_home', onTap: _leave),
        ],
      ),
    );
  }
}
