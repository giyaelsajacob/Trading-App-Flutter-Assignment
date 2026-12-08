import 'package:flutter/foundation.dart';

import '../data/repositories.dart';
import '../domain/stock.dart';
import '../domain/watchlist.dart';

/// Watchlists and which one is selected. Every change is saved.
class WatchlistStore extends ChangeNotifier {
  WatchlistStore(this._repo) {
    _lists = _repo.load() ??
        [
          const Watchlist(
            id: 'default',
            name: 'Watchlist 1',
            symbols: ['RELIANCE', 'TCS', 'INFY', 'HDFCBANK', 'SBIN'],
          ),
        ];
  }

  final WatchlistRepository _repo;
  late List<Watchlist> _lists;
  int _selected = 0;
  int _idCounter = 0;

  List<Watchlist> get lists => List.unmodifiable(_lists);
  int get selectedIndex =>
      _lists.isEmpty ? -1 : _selected.clamp(0, _lists.length - 1);
  Watchlist? get selected => _lists.isEmpty ? null : _lists[selectedIndex];

  void select(int index) {
    if (index < 0 || index >= _lists.length || index == _selected) return;
    _selected = index;
    notifyListeners();
  }

  /// Validates a watchlist name. Returns an error message or `null`.
  String? validateName(String raw, {String? exceptId}) {
    final name = raw.trim();
    if (name.isEmpty) return 'Name cannot be empty';
    if (name.length > 30) return 'Keep it under 30 characters';
    final taken = _lists.any((w) =>
        w.id != exceptId && w.name.toLowerCase() == name.toLowerCase());
    if (taken) return 'A watchlist with this name already exists';
    return null;
  }

  Watchlist create(String name) {
    final error = validateName(name);
    if (error != null) throw ArgumentError(error);
    final list = Watchlist(
      id: '${DateTime.now().microsecondsSinceEpoch}-${_idCounter++}',
      name: name.trim(),
      symbols: const [],
    );
    _lists = [..._lists, list];
    _selected = _lists.length - 1;
    _changed();
    return list;
  }

  void rename(String id, String name) {
    final error = validateName(name, exceptId: id);
    if (error != null) throw ArgumentError(error);
    _replace(id, (w) => w.copyWith(name: name.trim()));
  }

  void delete(String id) {
    final index = _lists.indexWhere((w) => w.id == id);
    if (index < 0) return;
    _lists = [..._lists]..removeAt(index);
    if (_selected >= index && _selected > 0) _selected--;
    _changed();
  }

  /// Adds [symbol] at the end, or at index [at] (used by "Undo remove").
  /// Adding a symbol that is already in the list does nothing.
  void addSymbol(String id, String symbol, {int? at}) {
    if (!kStocksBySymbol.containsKey(symbol)) {
      throw ArgumentError.value(symbol, 'symbol', 'Unknown stock');
    }
    _replace(id, (w) {
      if (w.symbols.contains(symbol)) return w;
      final symbols = [...w.symbols];
      symbols.insert((at ?? symbols.length).clamp(0, symbols.length), symbol);
      return w.copyWith(symbols: symbols);
    });
  }

  void removeSymbol(String id, String symbol) {
    _replace(id,
        (w) => w.copyWith(symbols: [...w.symbols]..remove(symbol)));
  }

  /// Moves a row, using [ReorderableListView]'s index convention
  /// (`newIndex` counts the item being moved).
  void reorder(String id, int oldIndex, int newIndex) {
    _replace(id, (w) {
      final symbols = [...w.symbols];
      if (oldIndex < 0 || oldIndex >= symbols.length) return w;
      if (newIndex > oldIndex) newIndex -= 1;
      final item = symbols.removeAt(oldIndex);
      symbols.insert(newIndex.clamp(0, symbols.length), item);
      return w.copyWith(symbols: symbols);
    });
  }

  void _replace(String id, Watchlist Function(Watchlist) update) {
    final index = _lists.indexWhere((w) => w.id == id);
    if (index < 0) return;
    final updated = update(_lists[index]);
    if (identical(updated, _lists[index])) return;
    _lists = [..._lists]..[index] = updated;
    _changed();
  }

  void _changed() {
    notifyListeners();
    _repo.save(_lists);
  }
}
