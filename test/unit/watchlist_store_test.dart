import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/data/repositories.dart';
import 'package:trading_app/data/storage/key_value_store.dart';
import 'package:trading_app/state/watchlist_store.dart';

void main() {
  late InMemoryKeyValueStore kv;
  WatchlistStore newStore() => WatchlistStore(WatchlistRepository(kv));

  setUp(() => kv = InMemoryKeyValueStore());

  test('first launch has one default watchlist', () {
    final store = newStore();
    expect(store.lists, hasLength(1));
    expect(store.selected!.symbols, isNotEmpty);
  });

  test('create, rename and delete', () {
    final store = newStore();
    final w = store.create('  Banks ');
    expect(w.name, 'Banks');
    expect(store.selected!.id, w.id);
    expect(store.selected!.symbols, isEmpty);

    store.rename(w.id, 'PSU Banks');
    expect(store.selected!.name, 'PSU Banks');

    store.delete(w.id);
    expect(store.lists, hasLength(1));
    expect(store.selectedIndex, 0);
  });

  test('names are validated', () {
    final store = newStore();
    expect(store.validateName('   '), isNotNull);
    expect(store.validateName('watchlist 1'), isNotNull); // duplicate
    expect(store.validateName('x' * 31), isNotNull);
    expect(() => store.create(''), throwsArgumentError);
    final id = store.selected!.id;
    expect(store.validateName('Watchlist 1', exceptId: id), isNull);
  });

  test('add ignores duplicates, remove and reorder work', () {
    final store = newStore();
    final w = store.create('Test');
    store.addSymbol(w.id, 'TCS');
    store.addSymbol(w.id, 'INFY');
    store.addSymbol(w.id, 'ITC');
    store.addSymbol(w.id, 'TCS');
    expect(store.selected!.symbols, ['TCS', 'INFY', 'ITC']);

    // Drag TCS to the end (ReorderableListView passes newIndex = length).
    store.reorder(w.id, 0, 3);
    expect(store.selected!.symbols, ['INFY', 'ITC', 'TCS']);
    store.reorder(w.id, 2, 0);
    expect(store.selected!.symbols, ['TCS', 'INFY', 'ITC']);

    store.removeSymbol(w.id, 'INFY');
    expect(store.selected!.symbols, ['TCS', 'ITC']);
    expect(() => store.addSymbol(w.id, 'NOPE'), throwsArgumentError);
  });

  test('everything is restored after a restart', () async {
    final store = newStore();
    final w = store.create('Mine');
    store.addSymbol(w.id, 'SBIN');
    store.addSymbol(w.id, 'LT');
    store.reorder(w.id, 1, 0);
    store.removeSymbol(store.lists.first.id, 'TCS');
    await pumpEventQueue();

    final restored = newStore();
    expect(restored.lists.map((l) => l.name), ['Watchlist 1', 'Mine']);
    expect(restored.lists[1].symbols, ['LT', 'SBIN']);
    expect(restored.lists[0].symbols, isNot(contains('TCS')));
  });

  test('deleting every watchlist is allowed and persists', () async {
    final store = newStore();
    store.delete(store.lists.single.id);
    expect(store.selected, isNull);
    await pumpEventQueue();
    expect(newStore().lists, isEmpty);
  });

  test('corrupt or unknown saved data is cleaned up', () {
    kv.data[WatchlistRepository.storageKey] =
        '[{"id":"a","name":"A","symbols":["TCS","FAKE","TCS"]}]';
    expect(newStore().lists.single.symbols, ['TCS']);
    kv.data[WatchlistRepository.storageKey] = 'garbage';
    expect(newStore().lists.single.name, 'Watchlist 1');
  });
}
