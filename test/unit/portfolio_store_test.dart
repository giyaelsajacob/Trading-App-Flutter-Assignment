import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/config.dart';
import 'package:trading_app/data/repositories.dart';
import 'package:trading_app/data/storage/key_value_store.dart';
import 'package:trading_app/domain/portfolio_models.dart';
import 'package:trading_app/state/portfolio_store.dart';

void main() {
  late InMemoryKeyValueStore kv;
  late Map<String, int> prices;

  PortfolioStore newStore() => PortfolioStore(
        PortfolioRepository(kv),
        livePrice: (s) => prices[s]!,
        clock: () => DateTime(2026, 12, 8, 10),
      );

  setUp(() {
    kv = InMemoryKeyValueStore();
    prices = {'TCS': 100000, 'INFY': 150000}; // ₹1,000 and ₹1,500
  });

  test('fresh store starts with the default balance and nothing held', () {
    final store = newStore();
    expect(store.balancePaise, kStartingBalancePaise);
    expect(store.holdings, isEmpty);
    expect(store.orders, isEmpty);
  });

  test('buy debits exactly and creates a holding', () {
    final store = newStore();
    final order = store.placeMarketOrder(
        symbol: 'TCS', side: OrderSide.buy, quantityText: '3');
    expect(order.pricePaise, 100000);
    expect(order.valuePaise, 300000);
    expect(store.balancePaise, kStartingBalancePaise - 300000);
    final h = store.holdingOf('TCS')!;
    expect(h.quantity, 3);
    expect(h.investedPaise, 300000);
    expect(h.avgCostPaise, 100000);
  });

  test('second buy at a different price updates the average cost', () {
    final store = newStore();
    store.placeMarketOrder(symbol: 'TCS', side: OrderSide.buy, quantityText: '1');
    prices['TCS'] = 100005; // ₹1,000.05
    store.placeMarketOrder(symbol: 'TCS', side: OrderSide.buy, quantityText: '2');
    final h = store.holdingOf('TCS')!;
    expect(h.quantity, 3);
    expect(h.investedPaise, 100000 + 200010);
    // 300010 / 3 = 100003.33 -> 100003 paise (₹1,000.03)
    expect(h.avgCostPaise, 100003);
  });

  test('partial sell keeps the average cost and credits the wallet', () {
    final store = newStore();
    store.placeMarketOrder(symbol: 'TCS', side: OrderSide.buy, quantityText: '4');
    prices['TCS'] = 110000;
    store.placeMarketOrder(symbol: 'TCS', side: OrderSide.sell, quantityText: '1');
    final h = store.holdingOf('TCS')!;
    expect(h.quantity, 3);
    expect(h.avgCostPaise, 100000);
    expect(h.investedPaise, 300000);
    expect(store.balancePaise, kStartingBalancePaise - 400000 + 110000);
  });

  test('selling everything removes the holding', () {
    final store = newStore();
    store.placeMarketOrder(symbol: 'INFY', side: OrderSide.buy, quantityText: '2');
    store.placeMarketOrder(symbol: 'INFY', side: OrderSide.sell, quantityText: '2');
    expect(store.holdingOf('INFY'), isNull);
    expect(store.holdings, isEmpty);
    expect(store.balancePaise, kStartingBalancePaise);
    expect(store.orders, hasLength(2));
    expect(store.orders.first.side, OrderSide.sell); // newest first
  });

  test('rejections do not change anything', () {
    final store = newStore();
    expect(
        () => store.placeMarketOrder(
            symbol: 'TCS', side: OrderSide.buy, quantityText: '100000'),
        throwsA(isA<OrderRejected>()));
    expect(
        () => store.placeMarketOrder(
            symbol: 'TCS', side: OrderSide.sell, quantityText: '1'),
        throwsA(isA<OrderRejected>()));
    expect(
        () => store.placeMarketOrder(
            symbol: 'TCS', side: OrderSide.buy, quantityText: '1.5'),
        throwsA(isA<OrderRejected>()));
    expect(store.balancePaise, kStartingBalancePaise);
    expect(store.orders, isEmpty);
  });

  test('buy validation uses the price at submit time', () {
    final store = newStore();
    // Exactly affordable at ₹1,000 ...
    final qty = kStartingBalancePaise ~/ 100000;
    prices['TCS'] = 100005; // ... but the price ticked up before submit.
    expect(
        () => store.placeMarketOrder(
            symbol: 'TCS', side: OrderSide.buy, quantityText: '$qty'),
        throwsA(isA<OrderRejected>()));
  });

  test('balance, holdings and orders survive a restart', () async {
    final store = newStore();
    store.placeMarketOrder(symbol: 'TCS', side: OrderSide.buy, quantityText: '3');
    store.placeMarketOrder(symbol: 'INFY', side: OrderSide.buy, quantityText: '1');
    store.placeMarketOrder(symbol: 'TCS', side: OrderSide.sell, quantityText: '1');
    await pumpEventQueue();

    final restored = newStore();
    expect(restored.balancePaise, store.balancePaise);
    expect(restored.heldQuantity('TCS'), 2);
    expect(restored.heldQuantity('INFY'), 1);
    expect(restored.holdingOf('TCS')!.investedPaise, 200000);
    expect(restored.orders.map((o) => o.id), store.orders.map((o) => o.id));
    expect(restored.orders.first.time, DateTime(2026, 12, 8, 10));
  });

  test('corrupt saved data falls back to a fresh portfolio', () {
    kv.data[PortfolioRepository.storageKey] = '{not json';
    final store = newStore();
    expect(store.balancePaise, kStartingBalancePaise);
  });

  test('summary equals the sum of the rows', () {
    const rows = [
      HoldingValuation(
          holding: Holding(symbol: 'A', quantity: 3, investedPaise: 300010),
          ltpPaise: 99995),
      HoldingValuation(
          holding: Holding(symbol: 'B', quantity: 7, investedPaise: 700000),
          ltpPaise: 100105),
    ];
    final s = PortfolioSummary.of(rows);
    expect(s.investedPaise, 300010 + 700000);
    expect(s.currentValuePaise, 3 * 99995 + 7 * 100105);
    expect(s.pnlPaise, rows[0].pnlPaise + rows[1].pnlPaise);
  });
}
