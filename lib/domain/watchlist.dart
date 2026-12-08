/// A named, ordered list of stock symbols.
class Watchlist {
  const Watchlist({required this.id, required this.name, required this.symbols});

  final String id;
  final String name;
  final List<String> symbols;

  Watchlist copyWith({String? name, List<String>? symbols}) => Watchlist(
        id: id,
        name: name ?? this.name,
        symbols: symbols ?? this.symbols,
      );

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'symbols': symbols};

  factory Watchlist.fromJson(Map<String, Object?> json) => Watchlist(
        id: json['id'] as String,
        name: json['name'] as String,
        symbols: [for (final s in json['symbols'] as List) s as String],
      );
}
