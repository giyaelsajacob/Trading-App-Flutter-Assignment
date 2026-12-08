/// Static description of a tradable stock.
class Stock {
  const Stock({
    required this.symbol,
    required this.name,
    required this.basePricePaise,
  });

  final String symbol;
  final String name;

  /// Previous close used as the reference for "change" and as the starting
  /// price of the mock feed, in paise.
  final int basePricePaise;
}

/// The only ten stocks the app knows about.
const List<Stock> kStocks = [
  Stock(symbol: 'RELIANCE', name: 'Reliance Industries', basePricePaise: 245065),
  Stock(symbol: 'TCS', name: 'Tata Consultancy Services', basePricePaise: 384520),
  Stock(symbol: 'INFY', name: 'Infosys', basePricePaise: 152430),
  Stock(symbol: 'HDFCBANK', name: 'HDFC Bank', basePricePaise: 164275),
  Stock(symbol: 'ICICIBANK', name: 'ICICI Bank', basePricePaise: 108940),
  Stock(symbol: 'SBIN', name: 'State Bank of India', basePricePaise: 78215),
  Stock(symbol: 'ITC', name: 'ITC', basePricePaise: 43680),
  Stock(symbol: 'LT', name: 'Larsen & Toubro', basePricePaise: 356095),
  Stock(symbol: 'BHARTIARTL', name: 'Bharti Airtel', basePricePaise: 158760),
  Stock(symbol: 'AXISBANK', name: 'Axis Bank', basePricePaise: 112530),
];

final Map<String, Stock> kStocksBySymbol = {
  for (final s in kStocks) s.symbol: s,
};

List<String> get kSymbols => [for (final s in kStocks) s.symbol];
