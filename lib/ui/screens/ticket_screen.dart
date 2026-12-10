import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/money.dart';
import '../../domain/order_validation.dart';
import '../../domain/portfolio_models.dart';
import '../../domain/stock.dart';
import '../../state/portfolio_store.dart';
import '../../state/quote_store.dart';
import '../theme.dart';
import '../widgets/live_price.dart';
import 'order_confirmation_screen.dart';

/// Market order ticket for one stock. The LTP, projected value and
/// validation message all update live as prices tick and as you type.
class TicketScreen extends StatefulWidget {
  const TicketScreen({
    super.key,
    required this.symbol,
    this.initialSide = OrderSide.buy,
    this.initialQuantity = '1',
  });

  final String symbol;
  final OrderSide initialSide;
  final String initialQuantity;

  @override
  State<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends State<TicketScreen> {
  late OrderSide _side = widget.initialSide;
  late final TextEditingController _qty =
      TextEditingController(text: widget.initialQuantity);
  String? _submitError;
  bool _submitting = false;

  @override
  void dispose() {
    _qty.dispose();
    super.dispose();
  }

  void _submit() {
    if (_submitting) return;
    final portfolio = context.read<PortfolioStore>();
    try {
      _submitting = true;
      final order = portfolio.placeMarketOrder(
        symbol: widget.symbol,
        side: _side,
        quantityText: _qty.text,
      );
      Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
        builder: (_) => OrderConfirmationScreen(order: order),
      ));
    } on OrderRejected catch (e) {
      // e.g. the price moved up between render and tap.
      setState(() => _submitError = e.message);
    } finally {
      _submitting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stock = kStocksBySymbol[widget.symbol]!;
    final quote = context.read<QuoteStore>().listenable(widget.symbol);
    final portfolio = context.watch<PortfolioStore>();
    final sideColor = _side == OrderSide.buy ? context.gain : context.loss;

    return Scaffold(
      appBar: AppBar(
        title: Text('${_side == OrderSide.buy ? 'Buy' : 'Sell'} ${stock.symbol}'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Header: name + live price.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(stock.symbol, style: theme.textTheme.titleLarge),
                      Text(stock.name,
                          style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    LivePrice(widget.symbol,
                        key: const ValueKey('ticketLtp'),
                        style: theme.textTheme.titleLarge),
                    LiveChange(widget.symbol),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 20),
            SegmentedButton<OrderSide>(
              key: const ValueKey('sideSelector'),
              segments: const [
                ButtonSegment(value: OrderSide.buy, label: Text('BUY')),
                ButtonSegment(value: OrderSide.sell, label: Text('SELL')),
              ],
              selected: {_side},
              onSelectionChanged: (s) => setState(() {
                _side = s.first;
                _submitError = null;
              }),
            ),
            const SizedBox(height: 20),
            ListenableBuilder(
              listenable: _qty,
              builder: (context, _) {
                final parse = parseQuantity(_qty.text);
                return TextField(
                  key: const ValueKey('qtyField'),
                  controller: _qty,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                      signed: true, decimal: true),
                  style: numStyle(context,
                      base: theme.textTheme.titleMedium),
                  decoration: InputDecoration(
                    labelText: 'Quantity (shares)',
                    helperText: 'Whole shares only · Market order',
                    errorText: parse.error,
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (_) {
                    if (_submitError != null) {
                      setState(() => _submitError = null);
                    }
                  },
                  onSubmitted: (_) => _submit(),
                );
              },
            ),
            const SizedBox(height: 16),
            // Everything below depends on the live price, the typed
            // quantity and the wallet, so it listens to all three.
            ListenableBuilder(
              listenable: Listenable.merge([quote, _qty]),
              builder: (context, _) {
                final ltp = quote.value.ltpPaise;
                final held = portfolio.heldQuantity(widget.symbol);
                final check = checkOrder(
                  side: _side,
                  quantityText: _qty.text,
                  ltpPaise: ltp,
                  balancePaise: portfolio.balancePaise,
                  heldQuantity: held,
                );
                // Quantity errors are already shown on the field.
                final blockError = parseQuantity(_qty.text).isValid
                    ? (check.error ?? _submitError)
                    : null;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            _InfoRow('Market price (LTP)', formatInr(ltp)),
                            _InfoRow(
                              'Order value',
                              check.valuePaise == null
                                  ? '—'
                                  : formatInr(check.valuePaise!),
                              key: const ValueKey('orderValue'),
                              strong: true,
                            ),
                            const Divider(),
                            _InfoRow(
                              _side == OrderSide.buy
                                  ? 'Available balance'
                                  : 'Shares held',
                              _side == OrderSide.buy
                                  ? formatInr(portfolio.balancePaise)
                                  : '$held',
                            ),
                            // Only meaningful when the buy is affordable;
                            // otherwise the error below explains the gap.
                            if (_side == OrderSide.buy &&
                                check.valuePaise != null &&
                                check.valuePaise! <= portfolio.balancePaise)
                              _InfoRow(
                                'Balance after',
                                formatInr(portfolio.balancePaise -
                                    check.valuePaise!),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (blockError != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        key: const ValueKey('orderError'),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.errorContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.error_outline,
                                color: theme.colorScheme.onErrorContainer),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(blockError,
                                  style: TextStyle(
                                      color:
                                          theme.colorScheme.onErrorContainer)),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    FilledButton(
                      key: const ValueKey('submitOrder'),
                      style: FilledButton.styleFrom(
                        backgroundColor: sideColor,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(52),
                      ),
                      onPressed: check.canSubmit ? _submit : null,
                      child: Text(
                        '${_side.label} ${check.quantity ?? ''} at market'
                            .replaceAll('  ', ' '),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Executes immediately at the LTP at the moment you tap.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value, {super.key, this.strong = false});
  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(value,
              style: numStyle(context,
                  weight: strong ? FontWeight.w700 : FontWeight.w500)),
        ],
      ),
    );
  }
}
