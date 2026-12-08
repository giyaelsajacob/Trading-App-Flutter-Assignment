import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/data/storage/key_value_store.dart';
import 'package:trading_app/domain/stock.dart';
import 'package:trading_app/ui/screens/ticket_screen.dart';

import 'test_app.dart';

void main() {
  testWidgets('default watchlist shows its stocks and opens a prefilled ticket',
      (tester) async {
    await pumpApp(tester);
    for (final sym in ['RELIANCE', 'TCS', 'INFY', 'HDFCBANK', 'SBIN']) {
      expect(find.byKey(ValueKey(sym)), findsOneWidget);
    }
    await tester.tap(find.text('INFY'));
    await tester.pumpAndSettle();
    final ticket = tester.widget<TicketScreen>(find.byType(TicketScreen));
    expect(ticket.symbol, 'INFY');
    expect(find.text('Buy INFY'), findsOneWidget);
  });

  testWidgets('new watchlist shows the empty state, picker adds stocks',
      (tester) async {
    final s = await pumpApp(tester);
    await tester.tap(find.text('New'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('watchlistNameField')), 'Banks');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('emptyWatchlist')), findsOneWidget);
    expect(find.text('Banks is empty'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('addStocksFab')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pick-SBIN')));
    await tester.tap(find.byKey(const ValueKey('pick-AXISBANK')));
    await tester.pump();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(s.watchlists.selected!.symbols, ['SBIN', 'AXISBANK']);
    expect(find.byKey(const ValueKey('AXISBANK')), findsOneWidget);
  });

  testWidgets('same stock in two watchlists shows the same live price',
      (tester) async {
    final s = await pumpApp(tester);
    final second = s.watchlists.create('Second');
    s.watchlists.addSymbol(second.id, 'SBIN');
    await tester.pumpAndSettle();
    final price = await tick(tester, s, 'SBIN');
    expect(priceIn('SBIN', price), findsOneWidget);
    s.watchlists.select(0);
    await tester.pumpAndSettle();
    expect(priceIn('SBIN', price), findsOneWidget);
  });

  testWidgets('reordered rows stay bound to the right symbol',
      (tester) async {
    final s = await pumpApp(tester);
    final id = s.watchlists.selected!.id;
    s.watchlists.reorder(id, 0, 5); // RELIANCE to the bottom
    await tester.pumpAndSettle();
    expect(s.watchlists.selected!.symbols.last, 'RELIANCE');

    final rel = await tick(tester, s, 'RELIANCE');
    final tcs = await tick(tester, s, 'TCS');
    expect(priceIn('RELIANCE', rel), findsOneWidget);
    expect(priceIn('TCS', tcs), findsOneWidget);
    // Visual order matches the list order.
    final relY = tester.getTopLeft(find.byKey(const ValueKey('RELIANCE'))).dy;
    final tcsY = tester.getTopLeft(find.byKey(const ValueKey('TCS'))).dy;
    expect(relY, greaterThan(tcsY));
    await tester.pumpAndSettle();
  });

  testWidgets('swipe removes a stock; it stays gone after restart',
      (tester) async {
    final storage = InMemoryKeyValueStore();
    final s = await pumpApp(tester, storage: storage);
    await tester.drag(find.byKey(const ValueKey('TCS')), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('TCS')), findsNothing);
    expect(s.watchlists.selected!.symbols, isNot(contains('TCS')));

    // Further TCS ticks do not bring the row back.
    await tick(tester, s, 'TCS');
    expect(find.byKey(const ValueKey('TCS')), findsNothing);

    // "Restart": new services on the same storage.
    await tester.pumpWidget(const SizedBox());
    await pumpApp(tester, storage: storage);
    expect(find.byKey(const ValueKey('TCS')), findsNothing);
    expect(find.byKey(const ValueKey('INFY')), findsOneWidget);
    expect(kStocksBySymbol.containsKey('TCS'), isTrue);
  });
}
