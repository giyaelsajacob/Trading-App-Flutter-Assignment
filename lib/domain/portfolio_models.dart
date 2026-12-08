import '../core/money.dart';

enum OrderSide { buy, sell }

extension OrderSideLabel on OrderSide {
  String get label => this == OrderSide.buy ? 'BUY' : 'SELL';
}

/// A position in one stock. [investedPaise] is the total cost basis, so the
/// average cost is derived (and never stored as a rounded number).
class Holding {
  const Holding({
    required this.symbol,
    required this.quantity,
    required this.investedPaise,
  });

  final String symbol;
  final int quantity;
  final int investedPaise;

  /// Average cost per share in paise, rounded to the nearest paisa for
  /// display. Calculations use [investedPaise] directly.
  int get avgCostPaise => quantity == 0 ? 0 : divRound(investedPaise, quantity);

  Map<String, Object?> toJson() =>
      {'symbol': symbol, 'qty': quantity, 'invested': investedPaise};

  factory Holding.fromJson(Map<String, Object?> json) => Holding(
        symbol: json['symbol'] as String,
        quantity: json['qty'] as int,
        investedPaise: json['invested'] as int,
      );
}

/// An executed market order.
class Order {
  const Order({
    required this.id,
    required this.symbol,
    required this.side,
    required this.quantity,
    required this.pricePaise,
    required this.time,
  });

  final String id;
  final String symbol;
  final OrderSide side;
  final int quantity;

  /// Execution price (the LTP at the moment of submit).
  final int pricePaise;
  final DateTime time;

  int get valuePaise => quantity * pricePaise;

  Map<String, Object?> toJson() => {
        'id': id,
        'symbol': symbol,
        'side': side.name,
        'qty': quantity,
        'price': pricePaise,
        'time': time.toIso8601String(),
      };

  factory Order.fromJson(Map<String, Object?> json) => Order(
        id: json['id'] as String,
        symbol: json['symbol'] as String,
        side: OrderSide.values.byName(json['side'] as String),
        quantity: json['qty'] as int,
        pricePaise: json['price'] as int,
        time: DateTime.parse(json['time'] as String),
      );
}

/// A holding valued at a live price. Built from one consistent price
/// snapshot so the summary always equals the sum of the rows.
class HoldingValuation {
  const HoldingValuation({required this.holding, required this.ltpPaise});

  final Holding holding;
  final int ltpPaise;

  String get symbol => holding.symbol;
  int get currentValuePaise => holding.quantity * ltpPaise;
  int get pnlPaise => currentValuePaise - holding.investedPaise;
  int get pnlBps => percentBps(pnlPaise, holding.investedPaise);
}

/// Aggregate over a set of valued holdings.
class PortfolioSummary {
  const PortfolioSummary({
    required this.investedPaise,
    required this.currentValuePaise,
  });

  factory PortfolioSummary.of(Iterable<HoldingValuation> rows) {
    var invested = 0;
    var current = 0;
    for (final r in rows) {
      invested += r.holding.investedPaise;
      current += r.currentValuePaise;
    }
    return PortfolioSummary(investedPaise: invested, currentValuePaise: current);
  }

  final int investedPaise;
  final int currentValuePaise;
  int get pnlPaise => currentValuePaise - investedPaise;
  int get pnlBps => percentBps(pnlPaise, investedPaise);
}
