import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/money.dart';
import '../../domain/portfolio_models.dart';
import '../../domain/stock.dart';
import '../../state/portfolio_store.dart';
import '../screens/ticket_screen.dart';
import '../screens/wallet_screen.dart';
import '../theme.dart';
import 'live_price.dart';

/// Opens the Buy/Sell ticket for [symbol].
Future<void> openTicket(BuildContext context, String symbol,
    {OrderSide side = OrderSide.buy}) {
  return Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => TicketScreen(symbol: symbol, initialSide: side),
  ));
}

/// App-bar button showing the wallet balance; opens wallet & orders.
class WalletButton extends StatelessWidget {
  const WalletButton({super.key});

  @override
  Widget build(BuildContext context) {
    final balance = context.select<PortfolioStore, int>((p) => p.balancePaise);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ActionChip(
        key: const ValueKey('walletButton'),
        avatar: const Icon(Icons.account_balance_wallet_outlined, size: 18),
        label: Text(formatInr(balance), style: numStyle(context)),
        tooltip: 'Wallet & orders',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const WalletScreen()),
        ),
      ),
    );
  }
}

/// A row with symbol/name on the left and live LTP + change on the right.
/// The row itself never rebuilds on ticks; only [LivePrice] and
/// [LiveChange] inside it do.
class QuoteRow extends StatelessWidget {
  const QuoteRow({
    super.key,
    required this.symbol,
    this.onTap,
    this.leading,
    this.trailing,
  });

  final String symbol;
  final VoidCallback? onTap;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stock = kStocksBySymbol[symbol]!;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 8)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(symbol,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(stock.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                LivePrice(symbol, style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: LiveChange(symbol),
                ),
              ],
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

/// Centered icon + message + optional action, for empty lists.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: theme.colorScheme.outline),
            const SizedBox(height: 16),
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            if (actionLabel != null) ...[
              const SizedBox(height: 20),
              FilledButton.tonal(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Small table-like header for dense lists.
class ColumnHeader extends StatelessWidget {
  const ColumnHeader({super.key, required this.left, required this.right});

  final String left;
  final String right;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.labelSmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant, letterSpacing: 0.5);
    return Container(
      color: theme.colorScheme.surfaceContainerLow,
      padding: const EdgeInsets.fromLTRB(16, 6, 20, 6),
      child: Row(children: [
        Expanded(child: Text(left, style: style)),
        Text(right, style: style),
      ]),
    );
  }
}

/// `08 Dec 2026, 14:05:09` without pulling in package:intl.
String formatDateTime(DateTime t) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(t.day)} ${months[t.month - 1]} ${t.year}, '
      '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
}
