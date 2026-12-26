import 'dart:math';
import 'dart:typed_data';

/// Cell values stored in [SandWorld.cells].
const int kEmpty = 0;
const int kColorCount = 5;

/// Sand that counts as every colour when rows are matched.
const int kRainbow = 6;

/// A liquid: it levels out, washes sand slopes flat and soaks away.
const int kWater = 7;
const int kStone = 255;

/// A single grain that left the board because its colour spanned a row.
class ClearedGrain {
  const ClearedGrain(this.x, this.y, this.color, this.isTarget);
  final int x;
  final int y;
  final int color;
  final bool isTarget;
}

/// Falling-sand simulation on a fixed grid.
///
/// Every grain has its own velocity (in 1/8 cells per step), accelerates under
/// gravity, piles up, slides down slopes and splashes a little on hard impacts.
/// Pure Dart so it can be tested and solved headlessly.
class SandWorld {
  SandWorld(this.width, this.height, {int seed = 1})
      : cells = Uint8List(width * height),
        shade = Uint8List(width * height),
        target = Uint8List(width * height),
        velocity = Uint8List(width * height),
        waterLife = Uint16List(width * height),
        _claimed = Uint32List(width * height),
        _stamp = Uint32List(width * height),
        _visited = Uint32List(width * height),
        _queue = Int32List(width * height),
        _rng = Random(seed),
        _chunkColumns = (width + chunk - 1) ~/ chunk,
        _chunkRows = (height + chunk - 1) ~/ chunk {
    _awake = Uint8List(_chunkColumns * _chunkRows);
    _next = Uint8List(_chunkColumns * _chunkRows);
  }

  static const int gravity = 3;
  static const int maxVelocity = 72;

  /// Side of the square regions that sleep while nothing moves in them, so the
  /// cost of a step follows the moving sand and not the board size.
  static const int chunk = 16;

  /// Chance that a resting grain on a slope starts to slide in a given step.
  static const double slideChance = 0.9;

  /// Chance that a surface grain runs two cells sideways to reach a drop,
  /// which makes piles flatter than a plain 45 degree sand heap.
  static const double flowChance = 0.6;

  final int width;
  final int height;
  final Uint8List cells;
  final Uint8List shade;

  /// 1 for marked grains that "dig" levels ask the player to destroy.
  final Uint8List target;
  final Uint8List velocity;

  /// Steps a water drop has left before it soaks away.
  final Uint16List waterLife;

  final Uint32List _claimed;
  final Uint32List _stamp;
  final Uint32List _visited;
  final Int32List _queue;
  final Random _rng;
  int _tick = 0;
  int _visit = 0;

  final int _chunkColumns;
  final int _chunkRows;
  late Uint8List _awake;
  late Uint8List _next;

  /// Marks the neighbourhood of a cell to be simulated in the next step.
  void _wake(int x, int y) {
    final left = max(0, x - 2) ~/ chunk;
    final right = min(width - 1, x + 2) ~/ chunk;
    final bottom = min(height - 1, y + 1) ~/ chunk;
    for (var cy = max(0, y - 1) ~/ chunk; cy <= bottom; cy++) {
      for (var cx = left; cx <= right; cx++) {
        _next[cy * _chunkColumns + cx] = 1;
      }
    }
  }

  void _wakeAll() => _next.fillRange(0, _next.length, 1);

  int index(int x, int y) => y * width + x;

  bool inside(int x, int y) => x >= 0 && x < width && y >= 0 && y < height;

  int cellAt(int x, int y) => cells[index(x, y)];

  static bool isSand(int value) => value >= 1 && value <= kRainbow;

  /// Sand can move into empty cells and sink through water.
  static bool _yields(int value) => value == kEmpty || value == kWater;

  /// Places one grain. Used by piece drops and level presets.
  void put(int x, int y, int color, {bool marked = false, int speed = 0}) {
    final i = index(x, y);
    cells[i] = color;
    shade[i] = _rng.nextInt(8);
    target[i] = marked ? 1 : 0;
    velocity[i] = speed;
    if (color == kWater) waterLife[i] = 420 + _rng.nextInt(380);
    _wake(x, y);
  }

  void remove(int x, int y) {
    _wake(x, y);
    final i = index(x, y);
    cells[i] = kEmpty;
    target[i] = 0;
    velocity[i] = 0;
  }

  void clearAll() {
    cells.fillRange(0, cells.length, kEmpty);
    target.fillRange(0, target.length, 0);
    velocity.fillRange(0, velocity.length, 0);
    _wakeAll();
  }

  int get grainCount {
    var n = 0;
    for (final c in cells) {
      if (isSand(c)) n++;
    }
    return n;
  }

  int get targetCount {
    var n = 0;
    for (final t in target) {
      n += t;
    }
    return n;
  }

  /// Highest occupied row by sand (0 = top), or [height] when there is none.
  int get topSandRow {
    for (var i = 0; i < cells.length; i++) {
      if (isSand(cells[i])) return i ~/ width;
    }
    return height;
  }

  void _move(int from, int to, int speed) {
    cells[to] = cells[from];
    shade[to] = shade[from];
    target[to] = target[from];
    velocity[to] = speed;
    waterLife[to] = waterLife[from];
    _stamp[to] = _tick;
    cells[from] = kEmpty;
    target[from] = 0;
    velocity[from] = 0;
    _wake(from % width, from ~/ width);
    _wake(to % width, to ~/ width);
  }

  /// Moves a grain into an empty cell, or trades places with water.
  void _slide(int from, int to, int speed) {
    if (cells[to] != kWater) {
      _move(from, to, speed);
      return;
    }
    final life = waterLife[to];
    final tone = shade[to];
    cells[to] = cells[from];
    shade[to] = shade[from];
    target[to] = target[from];
    velocity[to] = min(speed, 8);
    _stamp[to] = _tick;
    cells[from] = kWater;
    shade[from] = tone;
    target[from] = 0;
    velocity[from] = 0;
    waterLife[from] = life;
    _stamp[from] = _tick;
    _wake(from % width, from ~/ width);
    _wake(to % width, to ~/ width);
  }

  void _stepWater(int i, int x, int y) {
    // Water never sleeps: it keeps moving and then soaks away.
    _wake(x, y);
    if (waterLife[i] <= 1) {
      remove(x, y);
      return;
    }
    waterLife[i]--;
    final w = width;
    final below = y < height - 1;
    if (below && cells[i + w] == kEmpty) {
      final speed = min(velocity[i] + gravity, maxVelocity);
      var to = i;
      for (var s = 0; s <= speed >> 3 && to + w < cells.length; s++) {
        if (cells[to + w] != kEmpty) break;
        to += w;
      }
      _move(i, to, speed);
      return;
    }
    final first = _rng.nextBool() ? -1 : 1;
    for (final d in [first, -first]) {
      if (!below || x + d < 0 || x + d >= w) continue;
      if (cells[i + w + d] == kEmpty && cells[i + d] != kStone) {
        _move(i, i + w + d, 4);
        return;
      }
    }
    for (final d in [first, -first]) {
      var reach = 0;
      for (var k = 1; k <= 6; k++) {
        if (x + d * k < 0 || x + d * k >= w) break;
        if (cells[i + d * k] != kEmpty) break;
        reach = k;
      }
      if (reach > 0) {
        _move(i, i + d * reach, 0);
        return;
      }
    }
    velocity[i] = 0;
  }

  /// How far a surface grain can run sideways before dropping, or 0. Wet sand
  /// runs further, so water washes heaps flat.
  int _flowDistance(int i, int x, int d, bool wet) {
    final w = width;
    for (var reach = wet ? 5 : 2; reach >= 2; reach--) {
      final nx = x + d * reach;
      if (nx < 0 || nx >= w || !_yields(cells[i + w + d * reach])) continue;
      var clear = true;
      for (var k = 1; k <= reach && clear; k++) {
        clear = _yields(cells[i + d * k]);
      }
      if (clear) return reach;
    }
    return 0;
  }

  /// Advances the simulation by one step.
  ///
  /// Returns false once nothing moved and nothing is able to move any more.
  bool step() {
    _tick++;
    final swap = _awake;
    _awake = _next;
    _next = swap..fillRange(0, swap.length, 0);
    var active = false;
    final w = width;
    // Bottom-up so a column of falling grains stays together.
    for (var y = height - 1; y >= 0; y--) {
      final leftToRight = _rng.nextBool();
      final row = y * w;
      final awakeRow = (y ~/ chunk) * _chunkColumns;
      for (var k = 0; k < w; k++) {
        final x = leftToRight ? k : w - 1 - k;
        if (_awake[awakeRow + x ~/ chunk] == 0) {
          // Jump over the rest of a sleeping region.
          k += leftToRight ? chunk - 1 - x % chunk : x % chunk;
          continue;
        }
        final i = row + x;
        final c = cells[i];
        if (c == kEmpty || c == kStone || _stamp[i] == _tick) continue;
        if (c == kWater) {
          _stepWater(i, x, y);
          active = true;
          continue;
        }
        if (y == height - 1) {
          velocity[i] = 0;
          continue;
        }

        final v = velocity[i];
        if (cells[i + w] == kEmpty) {
          final speed = min(v + gravity, maxVelocity);
          var steps = speed >> 3;
          if (steps == 0) steps = 1;
          var to = i;
          for (var s = 0; s < steps && to + w < cells.length; s++) {
            if (cells[to + w] != kEmpty) break;
            to += w;
          }
          _move(i, to, speed);
          active = true;
          continue;
        }
        if (cells[i + w] == kWater) {
          // Sand sinks through water, more slowly than through air.
          active = true;
          _wake(x, y);
          if (_rng.nextBool()) _slide(i, i + w, 8);
          continue;
        }

        // Blocked below. Try the two diagonals in random order.
        final first = _rng.nextBool() ? -1 : 1;
        var dir = 0;
        for (final d in [first, -first]) {
          final nx = x + d;
          if (nx < 0 || nx >= w) continue;
          if (_yields(cells[i + w + d]) && cells[i + d] != kStone) {
            dir = d;
            break;
          }
        }

        if (dir != 0) {
          active = true;
          _wake(x, y);
          // Moving grains keep sliding; resting ones need to break loose.
          if (v > 0 || _rng.nextDouble() < slideChance) {
            _slide(i, i + w + dir, min(max(v ~/ 2, 4), maxVelocity));
          }
          continue;
        }

        // Run along the surface towards a drop that is further away.
        final wet = (y > 0 && cells[i - w] == kWater) ||
            (x > 0 && cells[i - 1] == kWater) ||
            (x < w - 1 && cells[i + 1] == kWater);
        var flowed = false;
        for (final d in [first, -first]) {
          final reach = _flowDistance(i, x, d, wet);
          if (reach == 0) continue;
          active = true;
          flowed = true;
          _wake(x, y);
          if (wet || _rng.nextDouble() < flowChance) {
            _slide(i, i + w + d * reach, min(max(v ~/ 2, 4), maxVelocity));
          }
          break;
        }
        if (flowed) continue;

        // A hard landing kicks the grain sideways.
        if (v >= 36 && _rng.nextDouble() < 0.35) {
          final nx = x + first;
          if (nx >= 0 && nx < w && cells[i + first] == kEmpty) {
            _move(i, i + first, v ~/ 3);
            active = true;
            continue;
          }
        }
        velocity[i] = 0;
      }
    }
    return active;
  }

  /// Runs the simulation until it comes to rest.
  int settle({int maxSteps = 2000}) {
    var n = 0;
    while (n < maxSteps && step()) {
      n++;
    }
    return n;
  }

  /// True when the grain at [i] rests and can be part of a [color] group.
  bool _matches(int i, int color) =>
      (cells[i] == color || cells[i] == kRainbow) && velocity[i] == 0;

  bool _columnHas(int x, int color) {
    for (var i = x; i < cells.length; i += width) {
      if (_matches(i, color)) return true;
    }
    return false;
  }

  /// Finds every same-coloured, 8-connected group of resting grains that
  /// reaches from the left wall to the right wall. Rainbow grains join any
  /// colour. Returns the indices of the grains, each once.
  List<int> findSpans() {
    final result = <int>[];
    final claim = ++_visit;
    final w = width;
    for (var color = 1; color <= kColorCount; color++) {
      // Most of the time a colour is missing from one of the walls.
      if (!_columnHas(0, color) || !_columnHas(w - 1, color)) continue;
      final visit = ++_visit;
      for (var start = 0; start < cells.length; start += w) {
        if (!_matches(start, color) || _visited[start] == visit) continue;
        var head = 0;
        var tail = 0;
        var touchesRight = false;
        _visited[start] = visit;
        _queue[tail++] = start;
        while (head < tail) {
          final i = _queue[head++];
          final x = i % w;
          final cy = i ~/ w;
          if (x == w - 1) touchesRight = true;
          for (var dy = -1; dy <= 1; dy++) {
            final ny = cy + dy;
            if (ny < 0 || ny >= height) continue;
            for (var dx = -1; dx <= 1; dx++) {
              final nx = x + dx;
              if (nx < 0 || nx >= w) continue;
              final j = ny * w + nx;
              if (_visited[j] == visit || !_matches(j, color)) continue;
              _visited[j] = visit;
              _queue[tail++] = j;
            }
          }
        }
        if (!touchesRight) continue;
        for (var n = 0; n < tail; n++) {
          final j = _queue[n];
          if (_claimed[j] == claim) continue;
          _claimed[j] = claim;
          result.add(j);
        }
      }
    }
    return result;
  }

  /// Destroys everything within [radius] of a point, stones and water too.
  /// Reports the sand that was destroyed.
  List<ClearedGrain> blast(int cx, int cy, int radius) {
    final out = <ClearedGrain>[];
    for (var y = max(0, cy - radius); y <= min(height - 1, cy + radius); y++) {
      for (var x = max(0, cx - radius); x <= min(width - 1, cx + radius); x++) {
        final dx = x - cx, dy = y - cy;
        if (dx * dx + dy * dy > radius * radius) continue;
        final i = index(x, y);
        final c = cells[i];
        if (c == kEmpty) continue;
        if (isSand(c)) out.add(ClearedGrain(x, y, c, target[i] == 1));
        cells[i] = kEmpty;
        target[i] = 0;
        velocity[i] = 0;
      }
    }
    _wakeAll();
    return out;
  }

  /// Removes the given grains and reports what was removed.
  List<ClearedGrain> explode(List<int> indices) {
    _wakeAll();
    final out = <ClearedGrain>[];
    for (final i in indices) {
      final c = cells[i];
      if (!isSand(c)) continue;
      out.add(ClearedGrain(i % width, i ~/ width, c, target[i] == 1));
      cells[i] = kEmpty;
      target[i] = 0;
      velocity[i] = 0;
    }
    return out;
  }

  /// Copies the board of [other] into this world (same size required).
  void copyFrom(SandWorld other) {
    assert(other.width == width && other.height == height);
    cells.setAll(0, other.cells);
    shade.setAll(0, other.shade);
    target.setAll(0, other.target);
    velocity.setAll(0, other.velocity);
    waterLife.setAll(0, other.waterLife);
    _wakeAll();
  }
}
