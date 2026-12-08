import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/services.dart';
import '../../core/config.dart';
import '../../core/money.dart';
import '../../domain/portfolio_models.dart';
import '../../state/portfolio_store.dart';
import '../../state/quote_store.dart';
import '../theme.dart';
import '../widgets/common.dart';

enum HoldingsSort {
  pnlDesc('P&L: high to low'),
  pnlAsc('P&L: low to high'),
  symbol('Symbol: A to Z'),
  valueDesc('Current value: high to low');

  const HoldingsSort(this.label);
  final String label;
}

/// Sorts valued holdings. Ties fall back to symbol so the order is stable.
List<HoldingValuation> sortHoldings(
    List<HoldingValuation> rows, HoldingsSort sort) {
  int bySymbol(HoldingValuation a, HoldingValuation b) =>
      a.symbol.compareTo(b.symbol);
  final sorted = [...rows];
  sorted.sort((a, b) {
    final c = switch (sort) {
      HoldingsSort.pnlDesc => b.pnlPaise.compareTo(a.pnlPaise),
      HoldingsSort.pnlAsc => a.pnlPaise.compareTo(b.pnlPaise),
      HoldingsSort.symbol => 0,
      HoldingsSort.valueDesc =>
        b.currentValuePaise.compareTo(a.currentValuePaise),
    };
    return c != 0 ? c : bySymbol(a, b);
  });
  return sorted;
}

/// Holdings with live valuation, a summary that always equals the sum of
/// the rows, and sorting that keeps up with price moves.
class HoldingsScreen extends StatefulWidget {
  const HoldingsScreen({super.key});

  @override
  State<HoldingsScreen> createState() => _HoldingsScreenState();
}

class _HoldingsScreenState extends State<HoldingsScreen> {
  HoldingsSort _sort = HoldingsSort.pnlDesc;

  // Display order of symbols. Values refresh on every published price
  // batch; the order itself is recomputed at most every
  // [kHoldingsResortInterval] so rows don't jump around many times a second.
  List<String> _order = const [];
  DateTime _lastSort = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _resortTimer;

  @override
  void dispose() {
    _resortTimer?.cancel();
    super.dispose();
  }

  List<HoldingValuation> _arrange(List<HoldingValuation> rows) {
    final now = DateTime.now();
    final symbols = {for (final r in rows) r.symbol};
    final setChanged = symbols.length != _order.length ||
        !_order.every(symbols.contains);
    final due = now.difference(_lastSort) >= kHoldingsResortInterval;
    if (setChanged || due) {
      _order = [for (final r in sortHoldings(rows, _sort)) r.symbol];
      _lastSort = now;
    } else {
      // Make sure the latest prices get a re-sort soon, even if the feed
      // goes quiet (e.g. paused) right after this frame.
      _resortTimer ??= Timer(kHoldingsResortInterval, () {
        _resortTimer = null;
        if (mounted) setState(() => _lastSort = DateTime(0));
      });
    }
    final bySymbol = {for (final r in rows) r.symbol: r};
    return [for (final s in _order) bySymbol[s]!];
  }

  void _setSort(HoldingsSort sort) {
    setState(() {
      _sort = sort;
      _lastSort = DateTime.fromMillisecondsSinceEpoch(0); // re-sort now
    });
  }

  @override
  Widget build(BuildContext context) {
    final portfolio = context.watch<PortfolioStore>();
    final quotes = context.read<QuoteStore>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Holdings'),
        actions: [
          PopupMenuButton<HoldingsSort>(
            key: const ValueKey('holdingsSort'),
            icon: const Icon(Icons.sort),
            tooltip: 'Sort',
            initialValue: _sort,
            onSelected: _setSort,
            itemBuilder: (_) => [
              for (final s in HoldingsSort.values)
                CheckedPopupMenuItem(
                    value: s, checked: s == _sort, child: Text(s.label)),
            ],
          ),
          const WalletButton(),
        ],
      ),
      body: portfolio.holdings.isEmpty
          ? EmptyState(
              key: const ValueKey('emptyHoldings'),
              icon: Icons.work_outline,
              title: 'No holdings yet',
              message: 'Buy a stock from Markets or your watchlist and it '
                  'will show up here with live P&L.',
              actionLabel: 'Go to Markets',
              onAction: () => context.read<AppServices>().tab.value = 1,
            )
          // One snapshot of prices per published batch: rows and summary
          // are computed from the same numbers, so they always agree.
          : ValueListenableBuilder<int>(
              valueListenable: quotes.revision,
              builder: (context, _, _) {
                final rows = [
                  for (final h in portfolio.holdings)
                    HoldingValuation(holding: h, ltpPaise: quotes.ltpOf(h.symbol)),
                ];
                final arranged = _arrange(rows);
                final summary = PortfolioSummary.of(rows);
                return CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(child: _SummaryCard(summary)),
                    SliverToBoxAdapter(
                      child: ColumnHeader(
                        left: '${rows.length} HOLDINGS · ${_sort.label.toUpperCase()}',
                        right: 'P&L',
                      ),
                    ),
                    SliverList.separated(
                      itemCount: arranged.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, i) => _HoldingRow(
                        key: ValueKey(arranged[i].symbol),
                        row: arranged[i],
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard(this.s);
  final PortfolioSummary s;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pnlColor = context.signColor(s.pnlPaise);
    Widget cell(String label, String value, {Color? color, Key? key}) =>
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 2),
              Text(value,
                  key: key,
                  style: numStyle(context,
                      base: theme.textTheme.titleSmall,
                      weight: FontWeight.w600,
                      color: color)),
            ],
          ),
        );
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(children: [
              cell('Invested', formatInr(s.investedPaise),
                  key: const ValueKey('summaryInvested')),
              cell('Current value', formatInr(s.currentValuePaise),
                  key: const ValueKey('summaryCurrent')),
            ]),
            const Divider(height: 20),
            Row(children: [
              cell('Total P&L', formatInr(s.pnlPaise, sign: true),
                  color: pnlColor, key: const ValueKey('summaryPnl')),
              cell('Total P&L %', formatBps(s.pnlBps),
                  color: pnlColor, key: const ValueKey('summaryPnlPct')),
            ]),
          ],
        ),
      ),
    );
  }
}

class _HoldingRow extends StatelessWidget {
  const _HoldingRow({super.key, required this.row});
  final HoldingValuation row;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final h = row.holding;
    final muted = numStyle(context,
        base: theme.textTheme.bodySmall,
        color: theme.colorScheme.onSurfaceVariant);
    final pnlColor = context.signColor(row.pnlPaise);
    return InkWell(
      onTap: () => openTicket(context, h.symbol, side: OrderSide.sell),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Column(
          children: [
            Row(children: [
              Expanded(
                child: Text(h.symbol,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w600)),
              ),
              Text(
                '${formatInr(row.pnlPaise, sign: true)}  '
                '${formatBps(row.pnlBps)}',
                style: numStyle(context,
                    weight: FontWeight.w600, color: pnlColor),
              ),
            ]),
            const SizedBox(height: 3),
            Row(children: [
              Expanded(
                child: Text(
                  'Qty ${h.quantity} · Avg ${formatPrice(h.avgCostPaise)}',
                  style: muted,
                ),
              ),
              Text('LTP ${formatPrice(row.ltpPaise)}', style: muted),
            ]),
            const SizedBox(height: 1),
            Row(children: [
              Expanded(
                  child: Text('Invested ${formatInr(h.investedPaise)}',
                      style: muted)),
              Text('Cur ${formatInr(row.currentValuePaise)}', style: muted),
            ]),
          ],
        ),
      ),
    );
  }
}
