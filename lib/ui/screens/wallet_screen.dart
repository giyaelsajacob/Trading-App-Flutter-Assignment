import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../core/money.dart';
import '../../domain/portfolio_models.dart';
import '../../state/portfolio_store.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Wallet balance and full order history (newest first).
class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final portfolio = context.watch<PortfolioStore>();
    final orders = portfolio.orders;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Wallet & orders'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (_) => _confirmReset(context),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'reset', child: Text('Reset demo account')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Card(
            margin: const EdgeInsets.all(16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.account_balance_wallet_outlined, size: 32),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Available balance',
                            style: theme.textTheme.bodySmall),
                        Text(
                          formatInr(portfolio.balancePaise),
                          key: const ValueKey('walletBalance'),
                          style: numStyle(context,
                              base: theme.textTheme.headlineSmall,
                              weight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          ColumnHeader(left: 'ORDERS (${orders.length})', right: 'VALUE'),
          Expanded(
            child: orders.isEmpty
                ? const EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'No orders yet',
                    message: 'Orders you place appear here.',
                  )
                : ListView.separated(
                    itemCount: orders.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, i) => _OrderTile(orders[i]),
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmReset(BuildContext context) async {
    final portfolio = context.read<PortfolioStore>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset demo account?'),
        content: Text('Balance goes back to '
            '${formatInr(kStartingBalancePaise)}, and all '
            'holdings and orders are deleted. This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Reset')),
        ],
      ),
    );
    if (ok == true) await portfolio.reset();
  }
}

class _OrderTile extends StatelessWidget {
  const _OrderTile(this.order);
  final Order order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = order.side == OrderSide.buy ? context.gain : context.loss;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 44,
            padding: const EdgeInsets.symmetric(vertical: 2),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(order.side.label,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: color, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(order.symbol, style: theme.textTheme.titleSmall),
                Text(
                  '${order.quantity} @ ${formatInr(order.pricePaise)} · '
                  '${formatDateTime(order.time)}',
                  style: numStyle(context,
                      base: theme.textTheme.bodySmall,
                      color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          Text(formatInr(order.valuePaise),
              style: numStyle(context, weight: FontWeight.w600)),
        ],
      ),
    );
  }
}
