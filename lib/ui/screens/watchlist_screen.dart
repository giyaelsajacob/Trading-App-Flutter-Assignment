import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../domain/stock.dart';
import '../../domain/watchlist.dart';
import '../../state/watchlist_store.dart';
import '../widgets/common.dart';

/// Multiple watchlists with drag-to-reorder, swipe-to-remove and a stock
/// picker. Rows are keyed by symbol so a reordered row keeps listening to
/// the right stock's price.
class WatchlistScreen extends StatelessWidget {
  const WatchlistScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<WatchlistStore>();
    final selected = store.selected;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Watchlist'),
        actions: [
          const WalletButton(),
          PopupMenuButton<String>(
            key: const ValueKey('watchlistMenu'),
            tooltip: 'Watchlist options',
            onSelected: (v) {
              switch (v) {
                case 'new':
                  _createList(context);
                case 'rename':
                  _renameList(context, selected!);
                case 'delete':
                  _deleteList(context, selected!);
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                  value: 'new',
                  child: ListTile(
                      leading: Icon(Icons.add), title: Text('New watchlist'))),
              if (selected != null) ...[
                const PopupMenuItem(
                    value: 'rename',
                    child: ListTile(
                        leading: Icon(Icons.edit_outlined),
                        title: Text('Rename'))),
                const PopupMenuItem(
                    value: 'delete',
                    child: ListTile(
                        leading: Icon(Icons.delete_outline),
                        title: Text('Delete'))),
              ],
            ],
          ),
        ],
        bottom: store.lists.isEmpty
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(48),
                child: _WatchlistTabs(store: store),
              ),
      ),
      floatingActionButton: selected == null
          ? null
          : FloatingActionButton.extended(
              key: const ValueKey('addStocksFab'),
              onPressed: () => _pickStocks(context, selected.id),
              icon: const Icon(Icons.add),
              label: const Text('Add stocks'),
            ),
      body: selected == null
          ? EmptyState(
              icon: Icons.bookmarks_outlined,
              title: 'No watchlists',
              message: 'Create a watchlist to track the stocks you care about.',
              actionLabel: 'Create watchlist',
              onAction: () => _createList(context),
            )
          : selected.symbols.isEmpty
              ? EmptyState(
                  key: const ValueKey('emptyWatchlist'),
                  icon: Icons.playlist_add,
                  title: '${selected.name} is empty',
                  message: 'Add stocks to see their live prices here.',
                  actionLabel: 'Add stocks',
                  onAction: () => _pickStocks(context, selected.id),
                )
              : _WatchlistBody(list: selected),
    );
  }
}

class _WatchlistTabs extends StatelessWidget {
  const _WatchlistTabs({required this.store});
  final WatchlistStore store;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        children: [
          for (var i = 0; i < store.lists.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(
                    '${store.lists[i].name} (${store.lists[i].symbols.length})'),
                selected: i == store.selectedIndex,
                onSelected: (_) => store.select(i),
              ),
            ),
          ActionChip(
            avatar: const Icon(Icons.add, size: 18),
            label: const Text('New'),
            onPressed: () => _createList(context),
          ),
        ],
      ),
    );
  }
}

class _WatchlistBody extends StatelessWidget {
  const _WatchlistBody({required this.list});
  final Watchlist list;

  @override
  Widget build(BuildContext context) {
    final store = context.read<WatchlistStore>();
    return Column(
      children: [
        const ColumnHeader(
            left: 'HOLD ≡ TO REORDER · SWIPE TO REMOVE', right: 'LTP · CHANGE'),
        Expanded(
          child: ReorderableListView.builder(
            key: PageStorageKey('watchlist-${list.id}'),
            buildDefaultDragHandles: false,
            padding: const EdgeInsets.only(bottom: 88),
            itemCount: list.symbols.length,
            onReorder: (from, to) => store.reorder(list.id, from, to),
            itemBuilder: (context, i) {
              final symbol = list.symbols[i];
              return Dismissible(
                // Keyed by symbol: rows keep binding to the right stock
                // after reordering.
                key: ValueKey(symbol),
                direction: DismissDirection.endToStart,
                background: Container(
                  color: Theme.of(context).colorScheme.errorContainer,
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 24),
                  child: const Icon(Icons.delete_outline),
                ),
                onDismissed: (_) {
                  store.removeSymbol(list.id, symbol);
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(SnackBar(
                      content: Text('$symbol removed from ${list.name}'),
                      action: SnackBarAction(
                        label: 'Undo',
                        onPressed: () =>
                            store.addSymbol(list.id, symbol, at: i),
                      ),
                    ));
                },
                child: Material(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      QuoteRow(
                        symbol: symbol,
                        onTap: () => openTicket(context, symbol),
                        trailing: ReorderableDragStartListener(
                          index: i,
                          child: const Padding(
                            padding: EdgeInsets.all(8),
                            child: Icon(Icons.drag_handle),
                          ),
                        ),
                      ),
                      const Divider(height: 1),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

Future<void> _pickStocks(BuildContext context, String listId) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => Consumer<WatchlistStore>(
      builder: (context, store, _) {
        final list = store.lists.firstWhere((w) => w.id == listId);
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text('Add to ${list.name}',
                    style: Theme.of(context).textTheme.titleMedium),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final stock in kStocks)
                      CheckboxListTile(
                        key: ValueKey('pick-${stock.symbol}'),
                        value: list.symbols.contains(stock.symbol),
                        title: Text(stock.symbol),
                        subtitle: Text(stock.name),
                        onChanged: (checked) => checked == true
                            ? store.addSymbol(listId, stock.symbol)
                            : store.removeSymbol(listId, stock.symbol),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    child: const Text('Done'),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

Future<void> _createList(BuildContext context) async {
  final store = context.read<WatchlistStore>();
  final name = await _askName(context,
      title: 'New watchlist', initial: '', validate: store.validateName);
  if (name != null) store.create(name);
}

Future<void> _renameList(BuildContext context, Watchlist list) async {
  final store = context.read<WatchlistStore>();
  final name = await _askName(context,
      title: 'Rename watchlist',
      initial: list.name,
      validate: (v) => store.validateName(v, exceptId: list.id));
  if (name != null) store.rename(list.id, name);
}

Future<void> _deleteList(BuildContext context, Watchlist list) async {
  final store = context.read<WatchlistStore>();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Delete "${list.name}"?'),
      content: const Text('The stocks in it are not affected.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete')),
      ],
    ),
  );
  if (ok == true) store.delete(list.id);
}

Future<String?> _askName(
  BuildContext context, {
  required String title,
  required String initial,
  required String? Function(String) validate,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _NameDialog(title: title, initial: initial, validate: validate),
  );
}

class _NameDialog extends StatefulWidget {
  const _NameDialog(
      {required this.title, required this.initial, required this.validate});
  final String title;
  final String initial;
  final String? Function(String) validate;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _c =
      TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _submit() {
    final error = widget.validate(_c.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context, _c.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        key: const ValueKey('watchlistNameField'),
        controller: _c,
        autofocus: true,
        maxLength: 30,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: 'Name', errorText: _error),
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _submit, child: const Text('Save')),
      ],
    );
  }
}
