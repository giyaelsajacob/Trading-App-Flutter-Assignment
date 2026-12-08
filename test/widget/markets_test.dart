import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/money.dart';
import 'package:trading_app/domain/stock.dart';
import 'package:trading_app/ui/widgets/live_price.dart';

import 'test_app.dart';

void main() {
  testWidgets('Markets lists all ten stocks with live prices', (tester) async {
    final s = await pumpApp(tester);
    await goToTab(tester, 'Markets');

    for (final stock in kStocks) {
      await tester.scrollUntilVisible(find.byKey(ValueKey(stock.symbol)), 50,
          scrollable: find.byType(Scrollable).last);
      expect(priceIn(stock.symbol, stock.basePricePaise), findsOneWidget);
    }
    await tester.drag(find.byType(Scrollable).last, const Offset(0, 2000));
    await tester.pumpAndSettle();

    // A tick for RELIANCE updates only its row.
    final newPrice = await tick(tester, s, 'RELIANCE');
    expect(priceIn('RELIANCE', newPrice), findsOneWidget);
    expect(priceIn('TCS', kStocksBySymbol['TCS']!.basePricePaise),
        findsOneWidget);
    // Change and change % are shown and correct.
    final base = kStocksBySymbol['RELIANCE']!.basePricePaise;
    final change = newPrice - base;
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('RELIANCE')),
        matching: find.text(
            '${formatChange(change)} (${formatBps(percentBps(change, base))})'),
      ),
      findsOneWidget,
    );
    await tester.pumpAndSettle(); // let the flash finish
  });

  testWidgets('prices are current after navigating away and back',
      (tester) async {
    final s = await pumpApp(tester);
    await goToTab(tester, 'Markets');
    await goToTab(tester, 'Holdings');
    int price = 0;
    for (var i = 0; i < 20; i++) {
      price = await tick(tester, s, 'TCS');
    }
    await goToTab(tester, 'Markets');
    expect(priceIn('TCS', price), findsOneWidget);
  });

  testWidgets('stress: 100 ticks per frame coalesce into one rebuild',
      (tester) async {
    final s = await pumpApp(tester);
    await goToTab(tester, 'Markets');
    final before = s.quotes.flushCount;
    for (var frame = 0; frame < 30; frame++) {
      for (var i = 0; i < 100; i++) {
        s.feed.emitOne();
      }
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(s.quotes.flushCount - before, 30);
    for (final stock in kStocks.take(5)) {
      expect(priceIn(stock.symbol, s.feed.priceOf(stock.symbol)),
          findsOneWidget);
    }
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
  });

  testWidgets('feed settings sheet changes the tick rate', (tester) async {
    final s = await pumpApp(tester);
    await goToTab(tester, 'Markets');
    await tester.tap(find.byKey(const ValueKey('feedSettingsButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stress (10/s, 100 total)'));
    await tester.pump();
    expect(s.feed.ticksPerSecondPerStock, 10);
    expect(find.text('10/s  ·  100/s total'), findsOneWidget);
    // Close the sheet so its meter timer is cancelled.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byType(LivePrice), findsWidgets);
  });
}
