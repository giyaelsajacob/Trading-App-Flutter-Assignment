import 'package:flutter/foundation.dart';

import '../core/money.dart';
import '../data/repositories.dart';
import '../domain/order_validation.dart';
import '../domain/portfolio_models.dart';

/// Thrown when an order cannot be executed. [message] is user-facing.
class OrderRejected implements Exception {
  const OrderRejected(this.message);
  final String message;
  @override
  String toString() => 'OrderRejected: $message';
}

/// Wallet balance, holdings and order history. Every change is saved.
class PortfolioStore extends ChangeNotifier {
  PortfolioStore(
    this._repo, {
    required int Function(String symbol) livePrice,
    DateTime Function()? clock,
  })  : _livePrice = livePrice,
        _clock = clock ?? DateTime.now {
    final snap = _repo.load();
    _balance = snap.balancePaise;
    for (final h in snap.holdings) {
      if (h.quantity > 0) _holdings[h.symbol] = h;
    }
    _orders = [...snap.orders];
  }

  final PortfolioRepository _repo;
  final int Function(String symbol) _livePrice;
  final DateTime Function() _clock;

  late int _balance;
  final Map<String, Holding> _holdings = {};
  late List<Order> _orders;
  int _orderCounter = 0;

  int get balancePaise => _balance;

  /// Holdings in insertion order (sorting is a UI concern).
  List<Holding> get holdings => List.unmodifiable(_holdings.values);

  Holding? holdingOf(String symbol) => _holdings[symbol];
  int heldQuantity(String symbol) => _holdings[symbol]?.quantity ?? 0;

  /// Newest first.
  List<Order> get orders => List.unmodifiable(_orders);

  /// Executes a market order at the current live price.
  ///
  /// Re-validates against the price at this exact moment, so a stale value
  /// on screen can never overdraw the wallet. Throws [OrderRejected].
  Order placeMarketOrder({
    required String symbol,
    required OrderSide side,
    required String quantityText,
  }) {
    final ltp = _livePrice(symbol);
    final check = checkOrder(
      side: side,
      quantityText: quantityText,
      ltpPaise: ltp,
      balancePaise: _balance,
      heldQuantity: heldQuantity(symbol),
    );
    if (!check.canSubmit) throw OrderRejected(check.error!);
    final qty = check.quantity!;
    final value = check.valuePaise!;

    switch (side) {
      case OrderSide.buy:
        _balance -= value;
        final old = _holdings[symbol];
        _holdings[symbol] = Holding(
          symbol: symbol,
          quantity: (old?.quantity ?? 0) + qty,
          investedPaise: (old?.investedPaise ?? 0) + value,
        );
      case OrderSide.sell:
        _balance += value;
        final old = _holdings[symbol]!;
        final remaining = old.quantity - qty;
        if (remaining == 0) {
          _holdings.remove(symbol);
        } else {
          // Average cost stays the same after a sell: keep the cost of the
          // remaining shares, proportionally (rounded to the nearest paisa).
          _holdings[symbol] = Holding(
            symbol: symbol,
            quantity: remaining,
            investedPaise: divRound(old.investedPaise * remaining, old.quantity),
          );
        }
    }

    final now = _clock();
    final order = Order(
      id: 'ORD${now.millisecondsSinceEpoch}${(_orderCounter++).toString().padLeft(3, '0')}',
      symbol: symbol,
      side: side,
      quantity: qty,
      pricePaise: ltp,
      time: now,
    );
    _orders.insert(0, order);
    _changed();
    return order;
  }

  /// Wipes balance, holdings and orders back to a fresh install.
  Future<void> reset() async {
    const fresh = PortfolioSnapshot.initial();
    _balance = fresh.balancePaise;
    _holdings.clear();
    _orders = [];
    notifyListeners();
    await _repo.save(fresh);
  }

  void _changed() {
    notifyListeners();
    _repo.save(PortfolioSnapshot(
      balancePaise: _balance,
      holdings: holdings,
      orders: _orders,
    ));
  }
}
