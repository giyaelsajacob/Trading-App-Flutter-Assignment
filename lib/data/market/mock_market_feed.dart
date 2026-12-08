import 'dart:async';
import 'dart:math' as math;

import '../../core/config.dart';
import '../../domain/stock.dart';

/// One raw price update from the feed.
class PriceTick {
  const PriceTick(this.symbol, this.pricePaise);
  final String symbol;
  final int pricePaise;

  @override
  String toString() => 'PriceTick($symbol, $pricePaise)';
}

/// A fake exchange feed.
///
/// * Emits [PriceTick]s on [ticks] at roughly [ticksPerSecondPerStock] per
///   stock (Poisson-like: each tick goes to a random stock).
/// * Prices follow a random walk with a little mean reversion, move in
///   whole tick sizes (₹0.05) and stay inside a ±10 % circuit band.
/// * Volatility per second is independent of the tick rate, so cranking
///   the rate up for a stress test does not make prices go wild.
///
/// Timing is done with an accumulator: a periodic timer calls [advance]
/// with the real elapsed time, and [advance] emits however many ticks are
/// due. Tests call [advance] directly, so they are deterministic and need
/// no real timers.
class MockMarketFeed {
  MockMarketFeed({
    List<Stock> stocks = kStocks,
    double ticksPerSecondPerStock = kDefaultTicksPerSecondPerStock,
    math.Random? random,
  })  : _stocks = List.unmodifiable(stocks),
        _random = random ?? math.Random(),
        _ticksPerSecondPerStock = ticksPerSecondPerStock {
    for (final s in stocks) {
      _prices[s.symbol] = s.basePricePaise;
    }
  }

  final List<Stock> _stocks;
  final math.Random _random;
  final Map<String, int> _prices = {};
  final StreamController<PriceTick> _controller =
      StreamController<PriceTick>.broadcast(sync: true);

  double _ticksPerSecondPerStock;
  double _due = 0;
  int _emitted = 0;
  Timer? _timer;
  final Stopwatch _clock = Stopwatch();
  Duration _lastElapsed = Duration.zero;

  /// Annualised-ish volatility expressed per second, as a fraction of
  /// price. 0.0004 ≈ 0.04 % per second.
  static const double _volPerSecond = 0.0004;

  /// Pull towards the previous close, per tick, as a fraction of the gap.
  static const double _meanReversion = 0.002;

  Stream<PriceTick> get ticks => _controller.stream;

  List<Stock> get stocks => _stocks;

  /// Latest price the feed produced for [symbol], in paise.
  int priceOf(String symbol) => _prices[symbol]!;

  /// Total ticks emitted since creation.
  int get emittedCount => _emitted;

  bool get isRunning => _timer != null;

  double get ticksPerSecondPerStock => _ticksPerSecondPerStock;

  set ticksPerSecondPerStock(double value) {
    if (value <= 0 || value.isNaN) {
      throw ArgumentError.value(value, 'ticksPerSecondPerStock');
    }
    _ticksPerSecondPerStock = value;
    if (isRunning) {
      // Restart so the timer period matches the new rate.
      stop();
      start();
    }
  }

  double get totalTicksPerSecond =>
      _ticksPerSecondPerStock * _stocks.length;

  /// Starts emitting ticks with a real timer.
  void start() {
    if (isRunning || _controller.isClosed) return;
    _clock
      ..reset()
      ..start();
    _lastElapsed = Duration.zero;
    // Fire about as often as ticks are due, but not faster than ~every 8 ms
    // and not slower than 4 times a second.
    final periodMs = (1000 / totalTicksPerSecond).clamp(8, 250).round();
    _timer = Timer.periodic(Duration(milliseconds: periodMs), (_) {
      final now = _clock.elapsed;
      advance(now - _lastElapsed);
      _lastElapsed = now;
    });
  }

  /// Stops the timer. Prices are kept; [start] continues from them.
  void stop() {
    _timer?.cancel();
    _timer = null;
    _clock.stop();
  }

  /// Emits all ticks due in [elapsed] time. Returns how many were emitted.
  int advance(Duration elapsed) {
    if (_controller.isClosed || elapsed <= Duration.zero) return 0;
    // Cap a single catch-up (e.g. after the app was paused) to one second.
    final seconds = math.min(elapsed.inMicroseconds / 1e6, 1.0);
    _due += seconds * totalTicksPerSecond;
    final count = _due.floor();
    _due -= count;
    for (var i = 0; i < count; i++) {
      emitOne();
    }
    return count;
  }

  /// Produces a single tick for a random stock.
  PriceTick emitOne([String? symbol]) {
    final stock = symbol == null
        ? _stocks[_random.nextInt(_stocks.length)]
        : _stocks.firstWhere((s) => s.symbol == symbol);
    final next = _nextPrice(stock, _prices[stock.symbol]!);
    _prices[stock.symbol] = next;
    _emitted++;
    final tick = PriceTick(stock.symbol, next);
    _controller.add(tick);
    return tick;
  }

  int _nextPrice(Stock stock, int current) {
    final base = stock.basePricePaise;
    // Per-tick sigma scales with 1/sqrt(rate) so per-second volatility is
    // the same at any tick rate.
    final sigma =
        current * _volPerSecond / math.sqrt(_ticksPerSecondPerStock);
    final reversion = (base - current) * _meanReversion;
    final movePaise = _gaussian() * sigma + reversion;
    var steps = (movePaise / kTickSizePaise).round();
    if (steps == 0) steps = _random.nextBool() ? 1 : -1;
    var next = current + steps * kTickSizePaise;
    final lower = _roundToTick((base * (1 - kCircuitBand)).ceil());
    final upper = _roundToTick((base * (1 + kCircuitBand)).floor());
    if (next < lower) next = lower;
    if (next > upper) next = upper;
    return next;
  }

  static int _roundToTick(int paise) =>
      (paise / kTickSizePaise).round() * kTickSizePaise;

  double _gaussian() {
    // Box–Muller transform.
    final u1 = 1 - _random.nextDouble();
    final u2 = _random.nextDouble();
    return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2);
  }

  void dispose() {
    stop();
    _controller.close();
  }
}
