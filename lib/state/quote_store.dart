import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../data/market/mock_market_feed.dart';
import '../domain/quote.dart';

/// Schedules [flush] to run "soon". The app uses the next frame; tests
/// usually run it immediately or by hand.
typedef FlushScheduler = void Function(VoidCallback flush);

/// Runs the flush at the start of the next frame.
void frameFlushScheduler(VoidCallback flush) {
  // scheduleFrameCallback also requests a frame.
  SchedulerBinding.instance.scheduleFrameCallback((_) => flush());
}

/// The single source of live prices for the whole UI.
///
/// Raw ticks from the [MockMarketFeed] are **coalesced**: each tick only
/// records "latest price for this symbol" in a small pending map, and at
/// most once per frame the pending prices are published to one
/// [ValueNotifier] per symbol. So 200 ticks/second still means at most one
/// rebuild per visible price cell per frame, and only cells of symbols that
/// actually changed rebuild.
class QuoteStore {
  QuoteStore(this.feed, {FlushScheduler? scheduler})
      : _scheduler = scheduler ?? frameFlushScheduler {
    for (final stock in feed.stocks) {
      _quotes[stock.symbol] = ValueNotifier(Quote(
        symbol: stock.symbol,
        ltpPaise: feed.priceOf(stock.symbol),
        prevClosePaise: stock.basePricePaise,
      ));
    }
    _sub = feed.ticks.listen(_onTick);
  }

  final MockMarketFeed feed;
  final FlushScheduler _scheduler;
  final Map<String, ValueNotifier<Quote>> _quotes = {};
  final Map<String, int> _pending = {};
  late final StreamSubscription<PriceTick> _sub;
  bool _flushScheduled = false;

  /// Bumped once per published batch. Listen to this when a widget needs
  /// several prices at once (e.g. holdings totals).
  final ValueNotifier<int> revision = ValueNotifier(0);

  /// Number of flushes (published batches) so far. Used by tests.
  int flushCount = 0;

  Iterable<String> get symbols => _quotes.keys;

  /// A listenable that only changes when [symbol]'s price is published.
  ValueListenable<Quote> listenable(String symbol) {
    final n = _quotes[symbol];
    if (n == null) throw ArgumentError.value(symbol, 'symbol', 'Unknown');
    return n;
  }

  /// Latest published quote for [symbol].
  Quote quoteOf(String symbol) => listenable(symbol).value;

  int ltpOf(String symbol) => quoteOf(symbol).ltpPaise;

  void _onTick(PriceTick tick) {
    _pending[tick.symbol] = tick.pricePaise;
    if (!_flushScheduled) {
      _flushScheduled = true;
      _scheduler(flushNow);
    }
  }

  /// Publishes all pending prices right away. Called by the scheduler, and
  /// before an order executes so the fill price is the latest feed price.
  void flushNow() {
    _flushScheduled = false;
    if (_pending.isEmpty) return;
    for (final entry in _pending.entries) {
      final notifier = _quotes[entry.key]!;
      if (notifier.value.ltpPaise != entry.value) {
        notifier.value = notifier.value.withPrice(entry.value);
      }
    }
    _pending.clear();
    flushCount++;
    revision.value++;
  }

  void dispose() {
    _sub.cancel();
    for (final n in _quotes.values) {
      n.dispose();
    }
    revision.dispose();
  }
}
