import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/app/app.dart';
import 'package:trading_app/app/services.dart';
import 'package:trading_app/core/money.dart';
import 'package:trading_app/data/storage/key_value_store.dart';

/// Pumps the whole app with in-memory storage and a feed that only ticks
/// when a test tells it to (no real timers, fully offline).
Future<AppServices> pumpApp(WidgetTester tester,
    {KeyValueStore? storage}) async {
  tester.view.physicalSize = const Size(1080, 2280);
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
  final services = AppServices.create(
    storage ?? InMemoryKeyValueStore(),
    autoStartFeed: false,
    random: Random(42),
  );
  await tester.pumpWidget(TradingApp(services: services));
  await tester.pump();
  return services;
}

/// Emits one tick for [symbol] and lets the next frame publish it.
Future<int> tick(WidgetTester tester, AppServices s, String symbol) async {
  s.feed.emitOne(symbol);
  await tester.pump();
  return s.feed.priceOf(symbol);
}

/// Finder for the price text of [symbol] inside the row keyed by it.
Finder priceIn(String rowKey, int paise) => find.descendant(
      of: find.byKey(ValueKey(rowKey)),
      matching: find.text(formatPrice(paise)),
    );

Future<void> goToTab(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(
      of: find.byType(NavigationBar), matching: find.text(label)));
  await tester.pumpAndSettle();
}
