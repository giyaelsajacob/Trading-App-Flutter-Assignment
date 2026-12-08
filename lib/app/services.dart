import 'dart:math';

import 'package:flutter/foundation.dart';

import '../data/market/mock_market_feed.dart';
import '../data/repositories.dart';
import '../data/storage/key_value_store.dart';
import '../state/feed_controller.dart';
import '../state/portfolio_store.dart';
import '../state/quote_store.dart';
import '../state/watchlist_store.dart';

/// Wires the object graph once. The UI receives these through `provider`.
class AppServices {
  AppServices._(this.feed, this.feedController, this.quotes, this.watchlists,
      this.portfolio);

  factory AppServices.create(
    KeyValueStore storage, {
    bool autoStartFeed = true,
    Random? random,
    FlushScheduler? flushScheduler,
  }) {
    final feed = MockMarketFeed(random: random);
    final quotes = QuoteStore(feed, scheduler: flushScheduler);
    return AppServices._(
      feed,
      FeedController(feed, autoStart: autoStartFeed),
      quotes,
      WatchlistStore(WatchlistRepository(storage)),
      PortfolioStore(
        PortfolioRepository(storage),
        livePrice: (symbol) {
          // Publish anything still pending so the fill price is exactly the
          // latest feed price, and matches what the screen shows next.
          quotes.flushNow();
          return quotes.ltpOf(symbol);
        },
      ),
    );
  }

  final MockMarketFeed feed;
  final FeedController feedController;
  final QuoteStore quotes;
  final WatchlistStore watchlists;
  final PortfolioStore portfolio;

  /// Which bottom-navigation tab is showing (0 watchlist, 1 markets,
  /// 2 holdings). Lets empty states jump to another tab.
  final ValueNotifier<int> tab = ValueNotifier(0);

  void dispose() {
    feedController.dispose();
    quotes.dispose();
    feed.dispose();
    watchlists.dispose();
    portfolio.dispose();
    tab.dispose();
  }
}
