import 'package:flutter/material.dart';

import '../../domain/stock.dart';
import '../widgets/common.dart';
import '../widgets/feed_settings_sheet.dart';

/// Market overview: all ten stocks with live prices.
class MarketsScreen extends StatelessWidget {
  const MarketsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Markets'),
        actions: [
          IconButton(
            key: const ValueKey('feedSettingsButton'),
            tooltip: 'Feed settings (debug)',
            icon: const Icon(Icons.tune),
            onPressed: () => showFeedSettings(context),
          ),
          const WalletButton(),
        ],
      ),
      body: Column(
        children: [
          const ColumnHeader(left: 'NSE · 10 STOCKS', right: 'LTP · CHANGE'),
          Expanded(
            child: ListView.separated(
              itemCount: kStocks.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final symbol = kStocks[i].symbol;
                return QuoteRow(
                  key: ValueKey(symbol),
                  symbol: symbol,
                  onTap: () => openTicket(context, symbol),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
