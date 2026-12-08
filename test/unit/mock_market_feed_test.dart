import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/config.dart';
import 'package:trading_app/data/market/mock_market_feed.dart';
import 'package:trading_app/domain/quote.dart';
import 'package:trading_app/domain/stock.dart';
import 'package:trading_app/state/quote_store.dart';

void main() {
  group('MockMarketFeed', () {
    test('starts every stock at its reference price', () {
      final feed = MockMarketFeed(random: Random(1));
      for (final s in kStocks) {
        expect(feed.priceOf(s.symbol), s.basePricePaise);
      }
      feed.dispose();
    });

    test('emits ticks at the configured rate', () {
      final feed = MockMarketFeed(random: Random(1), ticksPerSecondPerStock: 5);
      final received = <PriceTick>[];
      feed.ticks.listen(received.add);
      for (var i = 0; i < 100; i++) {
        feed.advance(const Duration(milliseconds: 100)); // 10 s total
      }
      // 5 ticks/s/stock * 10 stocks * 10 s = 500 ticks.
      expect(received.length, 500);
      expect(feed.emittedCount, 500);
      feed.dispose();
    });

    test('changing the tick rate changes the output rate', () {
      final feed = MockMarketFeed(random: Random(2), ticksPerSecondPerStock: 1);
      expect(feed.advance(const Duration(seconds: 1)), 10);
      feed.ticksPerSecondPerStock = 20;
      expect(feed.advance(const Duration(seconds: 1)), 200);
      expect(() => feed.ticksPerSecondPerStock = 0, throwsArgumentError);
      feed.dispose();
    });

    test('prices move in tick sizes and stay inside the circuit band', () {
      final feed =
          MockMarketFeed(random: Random(3), ticksPerSecondPerStock: 20);
      for (var i = 0; i < 300; i++) {
        feed.advance(const Duration(seconds: 1));
      }
      for (final s in kStocks) {
        final p = feed.priceOf(s.symbol);
        expect(p % kTickSizePaise, 0, reason: s.symbol);
        expect(p, greaterThanOrEqualTo(s.basePricePaise * 0.9));
        expect(p, lessThanOrEqualTo(s.basePricePaise * 1.1));
      }
      feed.dispose();
    });

    test('every tick changes the price of that stock', () {
      final feed = MockMarketFeed(random: Random(4));
      final before = feed.priceOf('TCS');
      final tick = feed.emitOne('TCS');
      expect(tick.symbol, 'TCS');
      expect(tick.pricePaise, isNot(before));
      feed.dispose();
    });
  });

  group('QuoteStore', () {
    late MockMarketFeed feed;
    late QuoteStore store;
    final pendingFlushes = <VoidCallback>[];

    setUp(() {
      pendingFlushes.clear();
      feed = MockMarketFeed(random: Random(5), ticksPerSecondPerStock: 20);
      store = QuoteStore(feed, scheduler: pendingFlushes.add);
    });

    tearDown(() {
      store.dispose();
      feed.dispose();
    });

    test('coalesces many ticks into one publish per frame', () {
      var tcsNotifications = 0;
      store.listenable('TCS').addListener(() => tcsNotifications++);

      for (var i = 0; i < 50; i++) {
        feed.emitOne('TCS');
      }
      // One flush scheduled, nothing published yet.
      expect(pendingFlushes, hasLength(1));
      expect(tcsNotifications, 0);

      pendingFlushes.single();
      expect(tcsNotifications, 1);
      expect(store.ltpOf('TCS'), feed.priceOf('TCS'));
      expect(store.flushCount, 1);
    });

    test('only symbols that ticked notify', () {
      var infy = 0;
      var tcs = 0;
      store.listenable('INFY').addListener(() => infy++);
      store.listenable('TCS').addListener(() => tcs++);
      feed.emitOne('TCS');
      store.flushNow();
      expect(tcs, 1);
      expect(infy, 0);
    });

    test('records direction of the move and the day change', () {
      final base = kStocksBySymbol['ITC']!.basePricePaise;
      feed.emitOne('ITC');
      store.flushNow();
      final q = store.quoteOf('ITC');
      expect(q.lastMove, q.ltpPaise > base ? Tick.up : Tick.down);
      expect(q.changePaise, q.ltpPaise - base);
      expect(q.prevClosePaise, base);
    });

    test('stress: 200 ticks/s for 10 s stays consistent with the feed', () {
      for (var i = 0; i < 600; i++) {
        feed.advance(const Duration(microseconds: 16667));
        for (final f in [...pendingFlushes]) {
          f();
        }
        pendingFlushes.clear();
      }
      expect(feed.emittedCount, inInclusiveRange(1995, 2005));
      for (final s in kSymbols) {
        expect(store.ltpOf(s), feed.priceOf(s));
      }
      // At most one publish per frame.
      expect(store.flushCount, lessThanOrEqualTo(600));
    });

    test('unknown symbols are rejected', () {
      expect(() => store.listenable('NOPE'), throwsArgumentError);
    });
  });
}
