import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/feed_controller.dart';
import '../state/portfolio_store.dart';
import '../state/quote_store.dart';
import '../state/watchlist_store.dart';
import '../ui/screens/home_shell.dart';
import '../ui/theme.dart';
import 'services.dart';

class TradingApp extends StatefulWidget {
  const TradingApp({super.key, required this.services});

  final AppServices services;

  @override
  State<TradingApp> createState() => _TradingAppState();
}

class _TradingAppState extends State<TradingApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    widget.services.feedController.setAppInBackground(
        state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden ||
            state == AppLifecycleState.detached);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.services;
    return MultiProvider(
      providers: [
        Provider<AppServices>.value(value: s),
        Provider<QuoteStore>.value(value: s.quotes),
        ChangeNotifierProvider<FeedController>.value(value: s.feedController),
        ChangeNotifierProvider<WatchlistStore>.value(value: s.watchlists),
        ChangeNotifierProvider<PortfolioStore>.value(value: s.portfolio),
      ],
      child: MaterialApp(
        title: 'Trading App',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        home: const HomeShell(),
      ),
    );
  }
}
