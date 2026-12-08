import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/money.dart';
import '../../domain/portfolio_models.dart';
import '../../state/portfolio_store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'wallet_screen.dart';

/// Shown after an order executes.
class OrderConfirmationScreen extends StatelessWidget {
  const OrderConfirmationScreen({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final portfolio = context.watch<PortfolioStore>();
    final color = order.side == OrderSide.buy ? context.gain : context.loss;
    final rows = <(String, String)>[
      ('Order ID', order.id),
      ('Type', 'Market · ${order.side.label}'),
      ('Stock', order.symbol),
      ('Quantity', '${order.quantity}'),
      ('Executed price', formatInr(order.pricePaise)),
      (order.side == OrderSide.buy ? 'Amount debited' : 'Amount credited',
          formatInr(order.valuePaise)),
      ('Time', formatDateTime(order.time)),
      ('Wallet balance now', formatInr(portfolio.balancePaise)),
      ('Shares now held', '${portfolio.heldQuantity(order.symbol)}'),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Order confirmation'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Icon(Icons.check_circle, color: color, size: 72),
            const SizedBox(height: 12),
            Text(
              'Order executed',
              key: const ValueKey('orderExecuted'),
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(
              '${order.side == OrderSide.buy ? 'Bought' : 'Sold'} '
              '${order.quantity} ${order.symbol} @ ${formatInr(order.pricePaise)}',
              textAlign: TextAlign.center,
              style: numStyle(context, color: color, weight: FontWeight.w600),
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    for (final (label, value) in rows)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            Expanded(child: Text(label)),
                            Text(value,
                                style: numStyle(context,
                                    weight: FontWeight.w600)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              key: const ValueKey('confirmDone'),
              onPressed: () => Navigator.pop(context),
              child: const Text('Done'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(builder: (_) => const WalletScreen()),
              ),
              child: const Text('View order history'),
            ),
          ],
        ),
      ),
    );
  }
}
