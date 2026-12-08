import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/config.dart';
import '../domain/portfolio_models.dart';
import '../domain/stock.dart';
import '../domain/watchlist.dart';
import 'storage/key_value_store.dart';

/// Saves and loads watchlists as JSON.
class WatchlistRepository {
  WatchlistRepository(this._store);

  static const storageKey = 'watchlists.v1';
  final KeyValueStore _store;

  /// Returns the saved watchlists, or `null` if nothing was saved yet.
  /// Corrupt data is ignored (logged) rather than crashing the app.
  List<Watchlist>? load() {
    final raw = _store.getString(storageKey);
    if (raw == null) return null;
    try {
      final list = jsonDecode(raw) as List;
      return [
        for (final item in list)
          _sanitize(Watchlist.fromJson((item as Map).cast<String, Object?>())),
      ];
    } catch (e) {
      debugPrint('Ignoring corrupt watchlist data: $e');
      return null;
    }
  }

  Future<void> save(List<Watchlist> lists) => _store.setString(
      storageKey, jsonEncode([for (final w in lists) w.toJson()]));

  /// Drops unknown or duplicate symbols that might be in old data.
  Watchlist _sanitize(Watchlist w) {
    final seen = <String>{};
    final symbols = [
      for (final s in w.symbols)
        if (kStocksBySymbol.containsKey(s) && seen.add(s)) s,
    ];
    return w.copyWith(symbols: symbols);
  }
}

/// Everything the portfolio persists.
class PortfolioSnapshot {
  const PortfolioSnapshot({
    required this.balancePaise,
    required this.holdings,
    required this.orders,
  });

  const PortfolioSnapshot.initial()
      : balancePaise = kStartingBalancePaise,
        holdings = const [],
        orders = const [];

  final int balancePaise;
  final List<Holding> holdings;

  /// Newest first.
  final List<Order> orders;

  Map<String, Object?> toJson() => {
        'balance': balancePaise,
        'holdings': [for (final h in holdings) h.toJson()],
        'orders': [for (final o in orders) o.toJson()],
      };

  factory PortfolioSnapshot.fromJson(Map<String, Object?> json) =>
      PortfolioSnapshot(
        balancePaise: json['balance'] as int,
        holdings: [
          for (final h in json['holdings'] as List)
            Holding.fromJson((h as Map).cast<String, Object?>()),
        ],
        orders: [
          for (final o in json['orders'] as List)
            Order.fromJson((o as Map).cast<String, Object?>()),
        ],
      );
}

/// Saves and loads wallet balance, holdings and order history.
class PortfolioRepository {
  PortfolioRepository(this._store);

  static const storageKey = 'portfolio.v1';
  final KeyValueStore _store;

  PortfolioSnapshot load() {
    final raw = _store.getString(storageKey);
    if (raw == null) return const PortfolioSnapshot.initial();
    try {
      return PortfolioSnapshot.fromJson(
          (jsonDecode(raw) as Map).cast<String, Object?>());
    } catch (e) {
      debugPrint('Ignoring corrupt portfolio data: $e');
      return const PortfolioSnapshot.initial();
    }
  }

  Future<void> save(PortfolioSnapshot snapshot) =>
      _store.setString(storageKey, jsonEncode(snapshot.toJson()));

  Future<void> clear() => _store.remove(storageKey);
}
