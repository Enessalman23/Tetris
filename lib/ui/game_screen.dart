import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../game/achievements.dart';
import '../game/economy.dart';
import '../game/level.dart';
import '../game/levels.dart';
import '../game/pieces.dart';
import '../game/sand_world.dart';
import '../game/session.dart';
import '../services/ads.dart';
import '../services/sfx.dart';
import '../services/storage.dart';
import 'board.dart';
import 'booster_icon.dart';
import 'widgets.dart';

/// About 1.3 seconds between winning or losing and the end screen.
const int kEndDelaySteps = 80;

/// Plays one classic game ([level] null) or one challenge level.
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.storage,
    this.level,
    this.seed,
    this.mode,
  });

  final Storage storage;
  final LevelDef? level;
  final int? seed;

  /// Needed for the modes without a level other than classic.
  final GameMode? mode;

  @override
  State<GameScreen> createState() => GameScreenState();
}

class GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _step = Duration(microseconds: 16667);

  /// A frame may arrive this much early and still get its step. Without it the
  /// jitter of the screen clock gives some frames no step and the next two.
  static const _slack = Duration(milliseconds: 2);

  late final GameSession session = GameSession(
    level: widget.level,
    mode: widget.mode,
    seed: widget.seed ??
        (widget.level == null && widget.mode != GameMode.daily
            ? DateTime.now().millisecondsSinceEpoch
            : null),
  );

  /// How much of this game has already been added to the lifetime totals.
  int _savedClears = 0;
  int _savedBombs = 0;
  int _savedPieces = 0;

  /// Coins this game has paid so far; [_doubled] once an ad doubled them.
  int _earned = 0;
  bool _doubled = false;

  /// Whether this game already counts as finished for missions and ads.
  bool _counted = false;

  /// Waiting for an ad to close.
  bool _busy = false;

  /// A booster the player has run out of and is offered to buy.
  Booster? _offer;
  int _lastFizz = 0;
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
    Ads.instance.loaded.addListener(_adLoaded);
    _ticker.start();
  }

  /// The end screen offers its ad buttons as soon as an ad is there.
  void _adLoaded() {
    if (_showEnd) setState(() {});
  }

  @override
  void dispose() {
    _saveTotals();
    Ads.instance.loaded.removeListener(_adLoaded);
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
    while (_pending >= _step - _slack) {
      _pending -= _step;
      if (_paused) continue;
      final before = _clocks;
      for (final event in session.tick()) {
        _handle(event);
        hudChanged = true;
      }
      if (before != _clocks) hudChanged = true;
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

  /// The seconds on show, to know when the header needs redrawing.
  (int, int) get _clocks =>
      ((session.aimLeft / 60).ceil(), (session.timeLeft / 60).ceil());

  void _saveTotals() {
    final clears = session.clears - _savedClears;
    final bombs = session.bombsUsed - _savedBombs;
    _savedClears = session.clears;
    _savedBombs = session.bombsUsed;
    widget.storage
      ..addTally(Tally.drops, session.piecesUsed - _savedPieces)
      ..addTally(Tally.clears, clears)
      ..addTally(Tally.bombs, bombs);
    _savedPieces = session.piecesUsed;
    if (clears > 0) unawaited(widget.storage.addClears(clears));
    if (bombs > 0) unawaited(widget.storage.addBombs(bombs));
  }

  void _claimAchievements() {
    _saveTotals();
    final fresh = widget.storage.claimAchievements(combo: session.bestCombo);
    for (final Achievement a in fresh) {
      _renderer.announce('BAŞARIM!\n${a.name}');
    }
  }

  void _handle(GameEvent event) {
    switch (event) {
      case DropEvent():
        Sfx.play(isLiquid(event.color) ? 'splash' : 'drop');
      case BombEvent():
        Sfx.play('boom');
        _renderer.boom(event);
        _claimAchievements();
      case BreakEvent():
        Sfx.play('crack');
        _renderer.splinter(event.grains);
      case DissolveEvent():
        _renderer.fizz(event.grains);
        // The hiss is long, so it is not restarted on every bite.
        if (_renderer.frame - _lastFizz > 30) {
          _lastFizz = _renderer.frame;
          Sfx.play('fizz');
        }
      case DrainEvent():
        Sfx.play('rise');
        session.mode == GameMode.relax
            ? _renderer.drain(event.grains)
            : _renderer.drain(event.grains, 'İKİNCİ ŞANS');
      case RiseEvent():
        Sfx.play('rise');
        _renderer.rumble();
      case MatchEvent():
        Sfx.play('match');
      case ExplodeEvent():
        Sfx.play('explode');
        if (event.combo > 1) Sfx.play('combo');
        _renderer.explode(event);
        _claimAchievements();
      case UnlockEvent():
        _renderer.announce(event.message);
      case EndEvent():
        _finish(event.won);
    }
  }

  /// Whether the game ended badly enough for the sand to burn.
  bool get _burns =>
      session.endReason == EndReason.overflow ||
      (session.endReason == EndReason.outOfPieces &&
          session.mode == GameMode.challenge);

  void _finish(bool won) {
    if (_burns) {
      Sfx.play('lose');
      Sfx.play('burn');
      _renderer.burn();
      _endDelay = kBurnSteps + 20;
    } else {
      Sfx.play('win');
      _renderer.celebrate();
      _endDelay = kEndDelaySteps;
    }
    final storage = widget.storage;
    final level = widget.level;
    var coins = 0;
    switch (session.mode) {
      case GameMode.classic:
        unawaited(storage.saveScore(session.score));
        coins = scoreCoins(session.score);
      case GameMode.challenge:
        if (won) {
          _stars = level!.starsFor(session.piecesUsed);
          coins = levelCoins(_stars, storage.starsOf(level.id));
          unawaited(storage.saveStars(level.id, _stars));
          storage.addTally(Tally.wins, 1);
        }
      case GameMode.timeAttack:
        unawaited(storage.saveTimeScore(session.score));
        coins = scoreCoins(session.score);
      case GameMode.daily:
        unawaited(storage.saveDaily(session.day, session.score));
        coins = scoreCoins(session.score);
      case GameMode.relax:
        break;
    }
    // After a revive only what was not paid yet is added.
    final paid = session.mode == GameMode.challenge ? 0 : _earned;
    if (coins > paid) {
      unawaited(storage.addCoins(coins - paid));
      _earned += coins - paid;
    }
    if (!_counted) {
      _counted = true;
      storage.addTally(Tally.games, 1);
      Ads.instance.pacer.gameFinished();
    }
    _claimAchievements();
  }

  Future<void> _revive() async {
    if (_busy || !session.canRevive) return;
    setState(() => _busy = true);
    final earned = await Ads.instance.showRewarded();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!earned) return;
      session.revive();
      _renderer.revive();
      _showEnd = false;
      _endDelay = 0;
    });
  }

  Future<void> _double() async {
    if (_busy || _doubled) return;
    setState(() => _busy = true);
    final earned = await Ads.instance.showRewarded();
    if (earned) {
      _doubled = true;
      await widget.storage.addCoins(_earned);
    }
    if (mounted) setState(() => _busy = false);
  }

  /// Leaves the end screen, with an ad first when one is due.
  Future<void> _after(VoidCallback go) async {
    if (_busy) return;
    _busy = true;
    await Ads.instance.betweenGames();
    _busy = false;
    if (mounted) go();
  }

  void _boost(Booster booster) {
    if (_paused) return;
    if (widget.storage.boosters(booster) == 0) {
      setState(() {
        _offer = booster;
        _paused = true;
      });
      return;
    }
    if (session.useBooster(booster)) {
      setState(() => widget.storage.takeBooster(booster));
      _renderer.refresh();
    }
  }

  void _closeOffer({bool buy = false}) {
    final booster = _offer!;
    setState(() {
      _offer = null;
      _paused = false;
      if (buy && widget.storage.buyBooster(booster)) _boost(booster);
    });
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
      builder: (_) => GameScreen(
        storage: widget.storage,
        level: level,
        mode: widget.mode,
      ),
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
            if (_paused) _offer == null ? _pauseOverlay() : _offerOverlay(),
            if (_showEnd) _endOverlay(),
          ],
        ),
      ),
    );
  }

  Widget _hud() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Row(
        children: [
          IconArtButton(icon: 'ic_pause', label: 'Duraklat', onTap: _pause),
          const SizedBox(width: 10),
          Expanded(child: _leftStat()),
          Expanded(child: _rightStat()),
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

  Widget _leftStat() {
    final level = widget.level;
    return level == null
        ? _stat('SKOR', '${session.score}')
        : _stat(
            _goalLabel(level),
            '${session.progress.$1}/${session.progress.$2}',
          );
  }

  Widget _rightStat() => switch (session.mode) {
        GameMode.classic => _stat('EN İYİ', '${widget.storage.bestScore}'),
        GameMode.timeAttack =>
          _stat('SÜRE', '${(session.timeLeft / 60).ceil()}'),
        GameMode.relax => _stat('PATLAMA', '${session.clears}'),
        GameMode.challenge ||
        GameMode.daily =>
          _stat('BLOK', '${session.piecesLeft}'),
      };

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
                      _conditions(),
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

  /// Wind and rising sand, when the level has them.
  Widget _conditions() {
    final wind = session.wind;
    final rising = session.risingIn;
    if (session.status != GameStatus.playing || (wind == 0 && rising == null)) {
      return const SizedBox.shrink();
    }
    return Positioned(
      left: 6,
      // Below the drop zone, where the aimed piece does not cover it.
      top: _grainSize * (kDangerRow + 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (wind != 0)
            OutlineText(wind > 0 ? 'RÜZGAR >>>' : '<<< RÜZGAR', size: 14),
          if (rising != null)
            OutlineText(
              'YÜKSELİŞ: $rising',
              size: 14,
              color: rising <= 1 ? const Color(0xFFFF6B6B) : Colors.white,
            ),
        ],
      ),
    );
  }

  /// Says what the aimed piece does, when it is a special one.
  String? get _specialHint => switch (session.current.special) {
        Special.bomb => 'BOMBA: düştüğü yeri uçurur',
        Special.water => 'SU: kumu düzleştirir, sonra uçar',
        Special.rainbow => 'GÖKKUŞAĞI: her renkle eşleşir',
        Special.ice => 'BUZ: 2 blok sonra kuma çözülür',
        Special.acid => 'ASİT: kumu ve tahtayı eritir',
        null => null,
      };

  Widget _hint(String text) => Positioned(
        left: 16,
        right: 16,
        top: _grainSize * (kDangerRow + 24),
        child: IgnorePointer(child: OutlineText(text, size: 17)),
      );

  Widget _controls() {
    final drop = GameButton(
      label: 'BIRAK',
      width: session.boostersAllowed ? 156 : 240,
      height: 60,
      fontSize: 24,
      onTap: _drop,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (session.boostersAllowed) ...[
              _boosterButton(Booster.swap),
              _boosterButton(Booster.water),
            ],
            const SizedBox(width: 4),
            drop,
            const SizedBox(width: 4),
            if (session.boostersAllowed) ...[
              _boosterButton(Booster.bomb),
              _boosterButton(Booster.rainbow),
            ],
          ],
        ),
      ),
    );
  }

  Widget _boosterButton(Booster booster) {
    final count = widget.storage.boosters(booster);
    return Semantics(
      container: true,
      button: true,
      label: 'Güçlendirici ${booster.label}, $count adet',
      excludeSemantics: true,
      onTap: () => _boost(booster),
      child: GestureDetector(
        key: Key('booster_${booster.name}'),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          Sfx.play('click');
          _boost(booster);
        },
        child: Container(
          width: 46,
          height: 56,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: kPanelFill,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFB8863B), width: 2),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              BoosterIcon(booster, size: 26),
              OutlineText(
                count == 0 ? '+' : '$count',
                size: 12,
                color: count == 0 ? kGold : Colors.white,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _offerOverlay() {
    final booster = _offer!;
    return _scrim(
      GamePanel(
        children: [
          OutlineText(booster.label, size: 24, color: kGold),
          const SizedBox(height: 8),
          BoosterIcon(booster, size: 48),
          const SizedBox(height: 8),
          OutlineText(booster.description, size: 15),
          const SizedBox(height: 8),
          CoinBadge(widget.storage.coins),
          const SizedBox(height: 12),
          GameButton(
            label: 'AL: ${booster.price} ALTIN',
            onTap: widget.storage.coins >= booster.price
                ? () => _closeOffer(buy: true)
                : null,
          ),
          const SizedBox(height: 8),
          GameButton(label: 'VAZGEÇ', onTap: _closeOffer),
        ],
      ),
    );
  }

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
        : switch (session.mode) {
            GameMode.challenge => 'OLMADI',
            GameMode.timeAttack
                when session.endReason == EndReason.outOfTime =>
              'SÜRE DOLDU',
            GameMode.daily
                when session.endReason == EndReason.outOfPieces =>
              'GÜNÜN SKORU',
            _ => 'OYUN BİTTİ',
          };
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
          if (session.mode == GameMode.classic)
            OutlineText('En iyi: ${widget.storage.bestScore}', size: 16),
          if (session.mode == GameMode.timeAttack)
            OutlineText('En iyi: ${widget.storage.bestTimeScore}', size: 16),
          if (session.mode == GameMode.daily)
            OutlineText(
              'Bugünün en iyisi: ${widget.storage.dailyScore(session.day) ?? 0}',
              size: 16,
            ),
          if (_earned > 0) ...[
            const SizedBox(height: 6),
            OutlineText(
              '+${_doubled ? _earned * 2 : _earned} altın',
              size: 18,
              color: kGold,
            ),
          ],
          const SizedBox(height: 16),
          if (session.canRevive && Ads.instance.rewardedReady) ...[
            GameButton(
              label: 'DEVAM ET (REKLAM)',
              icon: 'ic_play',
              onTap: _busy ? null : _revive,
            ),
            const SizedBox(height: 8),
          ],
          if (_earned > 0 && !_doubled && Ads.instance.rewardedReady) ...[
            GameButton(
              label: '2 KAT ALTIN (REKLAM)',
              icon: 'ic_coin',
              onTap: _busy ? null : _double,
            ),
            const SizedBox(height: 8),
          ],
          if (hasNext) ...[
            GameButton(
              label: 'SONRAKİ',
              icon: 'ic_play',
              onTap: () => _after(() => _replace(kLevels[level.id])),
            ),
            const SizedBox(height: 8),
          ],
          GameButton(
            label: 'YENİDEN OYNA',
            icon: 'ic_restart',
            onTap: () => _after(_restart),
          ),
          const SizedBox(height: 8),
          GameButton(
            label: 'MENÜ',
            icon: 'ic_home',
            onTap: () => _after(_leave),
          ),
        ],
      ),
    );
  }
}
