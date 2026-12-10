import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/config.dart';
import 'package:trading_app/core/money.dart';
import 'package:trading_app/data/storage/key_value_store.dart';
import 'package:trading_app/domain/portfolio_models.dart';
import 'package:trading_app/domain/stock.dart';
import 'package:trading_app/ui/screens/holdings_screen.dart';

import 'test_app.dart';

Finder get _qty => find.byKey(const ValueKey('qtyField'));
FilledButton _submit(WidgetTester t) =>
    t.widget<FilledButton>(find.byKey(const ValueKey('submitOrder')));

Future<void> openTicketFor(WidgetTester tester, String symbol) async {
  await goToTab(tester, 'Markets');
  await tester.tap(find.byKey(ValueKey(symbol)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('ticket rejects fractional, negative and zero inline',
      (tester) async {
    await pumpApp(tester);
    await openTicketFor(tester, 'ITC');

    for (final (input, message) in [
      ('1.5', 'Quantity must be a whole number'),
      ('-3', 'Quantity cannot be negative'),
      ('0', 'Quantity must be at least 1'),
      ('', 'Enter a quantity'),
    ]) {
      await tester.enterText(_qty, input);
      await tester.pump();
      expect(find.text(message), findsOneWidget, reason: input);
      expect(_submit(tester).onPressed, isNull, reason: input);
    }
  });

  testWidgets('projected value follows the live price', (tester) async {
    final s = await pumpApp(tester);
    await openTicketFor(tester, 'ITC');
    await tester.enterText(_qty, '10');
    await tester.pump();
    final base = kStocksBySymbol['ITC']!.basePricePaise;
    expect(find.text(formatInr(base * 10)), findsOneWidget);

    final p = await tick(tester, s, 'ITC');
    expect(find.text(formatInr(p * 10)), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('buy over balance and oversell are blocked with an error',
      (tester) async {
    await pumpApp(tester);
    await openTicketFor(tester, 'LT');
    await tester.enterText(_qty, '100000');
    await tester.pump();
    expect(find.byKey(const ValueKey('orderError')), findsOneWidget);
    expect(find.textContaining('Insufficient balance'), findsOneWidget);
    expect(find.text('Balance after'), findsNothing); // never negative
    await tester.enterText(_qty, '1');
    await tester.pump();
    expect(find.text('Balance after'), findsOneWidget);
    await tester.enterText(_qty, '100000');
    await tester.pump();
    expect(_submit(tester).onPressed, isNull);

    await tester.tap(find.text('SELL'));
    await tester.enterText(_qty, '1');
    await tester.pump();
    expect(find.text('You do not hold any shares of this stock'),
        findsOneWidget);
    expect(_submit(tester).onPressed, isNull);
  });

  testWidgets('buy -> confirmation -> holdings -> sell all -> empty',
      (tester) async {
    final storage = InMemoryKeyValueStore();
    final s = await pumpApp(tester, storage: storage);

    // Holdings start empty.
    await goToTab(tester, 'Holdings');
    expect(find.byKey(const ValueKey('emptyHoldings')), findsOneWidget);

    await openTicketFor(tester, 'SBIN');
    await tester.enterText(_qty, '4');
    await tester.pump();
    final price = s.feed.priceOf('SBIN');
    await tester.tap(find.byKey(const ValueKey('submitOrder')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('orderExecuted')), findsOneWidget);
    expect(s.portfolio.balancePaise, kStartingBalancePaise - 4 * price);
    expect(s.portfolio.orders.single.pricePaise, price);
    await tester.tap(find.byKey(const ValueKey('confirmDone')));
    await tester.pumpAndSettle();

    // Buy a second stock so the summary has two rows.
    await openTicketFor(tester, 'ITC');
    await tester.enterText(_qty, '7');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('submitOrder')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirmDone')));
    await tester.pumpAndSettle();

    await goToTab(tester, 'Holdings');
    await tick(tester, s, 'SBIN');
    await tick(tester, s, 'ITC');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('SBIN')), findsOneWidget);
    expect(find.byKey(const ValueKey('ITC')), findsOneWidget);

    // Summary equals the sum of the rows at the current prices.
    var invested = 0;
    var current = 0;
    for (final h in s.portfolio.holdings) {
      invested += h.investedPaise;
      current += h.quantity * s.quotes.ltpOf(h.symbol);
    }
    expect(find.text(formatInr(invested)), findsOneWidget);
    expect(find.text(formatInr(current)), findsOneWidget);
    expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('summaryPnl')))
            .data,
        formatInr(current - invested, sign: true));

    // Tap the holding -> ticket opens on SELL; sell everything.
    await tester.tap(find.byKey(const ValueKey('SBIN')));
    await tester.pumpAndSettle();
    expect(find.text('Sell SBIN'), findsOneWidget);
    await tester.enterText(_qty, '4');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('submitOrder')));
    await tester.pumpAndSettle();
    expect(s.portfolio.holdingOf('SBIN'), isNull);
    await tester.tap(find.byKey(const ValueKey('confirmDone')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('SBIN')), findsNothing);
    expect(find.byKey(const ValueKey('ITC')), findsOneWidget);

    // Restart: ITC holding, balance and 3 orders are restored.
    final balance = s.portfolio.balancePaise;
    await tester.pumpWidget(const SizedBox());
    final restored = await pumpApp(tester, storage: storage);
    expect(restored.portfolio.balancePaise, balance);
    expect(restored.portfolio.heldQuantity('ITC'), 7);
    expect(restored.portfolio.orders, hasLength(3));
    expect(restored.portfolio.orders.first.side, OrderSide.sell);
  });

  testWidgets('holdings sort by P&L desc by default and by symbol on demand',
      (tester) async {
    final s = await pumpApp(tester);
    // Buy ITC and TCS at base, then move prices: ITC down, TCS up.
    s.portfolio.placeMarketOrder(
        symbol: 'ITC', side: OrderSide.buy, quantityText: '10');
    s.portfolio.placeMarketOrder(
        symbol: 'TCS', side: OrderSide.buy, quantityText: '1');
    s.portfolio.placeMarketOrder(
        symbol: 'AXISBANK', side: OrderSide.buy, quantityText: '1');
    await goToTab(tester, 'Holdings');

    // Force a clear winner/loser by ticking until directions are as wanted.
    var guard = 0;
    while ((s.feed.priceOf('TCS') <= kStocksBySymbol['TCS']!.basePricePaise ||
            s.feed.priceOf('ITC') >= kStocksBySymbol['ITC']!.basePricePaise) &&
        guard++ < 500) {
      if (s.feed.priceOf('TCS') <= kStocksBySymbol['TCS']!.basePricePaise) {
        s.feed.emitOne('TCS');
      }
      if (s.feed.priceOf('ITC') >= kStocksBySymbol['ITC']!.basePricePaise) {
        s.feed.emitOne('ITC');
      }
    }
    await tester.pump();
    await tester.pump(kHoldingsResortInterval);
    await tester.pumpAndSettle();

    double y(String sym) => tester.getTopLeft(find.byKey(ValueKey(sym))).dy;
    expect(y('TCS'), lessThan(y('AXISBANK')));
    expect(y('AXISBANK'), lessThan(y('ITC')));

    await tester.tap(find.byKey(const ValueKey('holdingsSort')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CheckedPopupMenuItem<HoldingsSort>).at(2));
    await tester.pumpAndSettle();
    expect(y('AXISBANK'), lessThan(y('ITC')));
    expect(y('ITC'), lessThan(y('TCS')));
  });
}
