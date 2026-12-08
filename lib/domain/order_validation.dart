import '../core/money.dart';
import 'portfolio_models.dart';

/// Largest quantity accepted in one order. Keeps `qty * price` far inside
/// the exact-integer range on every platform (including web, 2^53).
const int kMaxOrderQuantity = 1000000;

/// Result of parsing the quantity text field.
class QuantityParse {
  const QuantityParse.ok(int this.quantity) : error = null;
  const QuantityParse.error(String this.error) : quantity = null;

  final int? quantity;
  final String? error;
  bool get isValid => quantity != null;
}

/// Parses user input into a whole, positive share count.
///
/// Rejects empty input, fractions (`1.5`), negatives (`-3`), zero and
/// anything that is not a plain number, with a message for the user.
QuantityParse parseQuantity(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return const QuantityParse.error('Enter a quantity');
  if (text.startsWith('-')) {
    return const QuantityParse.error('Quantity cannot be negative');
  }
  if (text.contains('.') || text.contains(',')) {
    return const QuantityParse.error('Quantity must be a whole number');
  }
  if (!RegExp(r'^\+?\d+$').hasMatch(text)) {
    return const QuantityParse.error('Enter a valid whole number');
  }
  final digits = text.replaceFirst('+', '');
  if (digits.length > 7) {
    return QuantityParse.error('Maximum ${groupIndian(kMaxOrderQuantity)} shares per order');
  }
  final qty = int.parse(digits);
  if (qty == 0) return const QuantityParse.error('Quantity must be at least 1');
  if (qty > kMaxOrderQuantity) {
    return QuantityParse.error('Maximum ${groupIndian(kMaxOrderQuantity)} shares per order');
  }
  return QuantityParse.ok(qty);
}

/// Outcome of checking an order against the wallet and holdings.
class OrderCheck {
  const OrderCheck({this.quantity, this.valuePaise, this.error});

  final int? quantity;

  /// Projected order value (`quantity * ltp`), when the quantity parsed.
  final int? valuePaise;
  final String? error;

  bool get canSubmit => error == null && quantity != null;
}

/// Validates a market order. Pure function: no I/O, easy to unit test.
OrderCheck checkOrder({
  required OrderSide side,
  required String quantityText,
  required int ltpPaise,
  required int balancePaise,
  required int heldQuantity,
}) {
  final parsed = parseQuantity(quantityText);
  if (!parsed.isValid) return OrderCheck(error: parsed.error);
  final qty = parsed.quantity!;
  final value = qty * ltpPaise;
  if (ltpPaise <= 0) {
    return OrderCheck(quantity: qty, error: 'No live price available');
  }
  switch (side) {
    case OrderSide.buy:
      if (value > balancePaise) {
        return OrderCheck(
          quantity: qty,
          valuePaise: value,
          error: 'Insufficient balance: need ${formatInr(value)}, '
              'available ${formatInr(balancePaise)}',
        );
      }
    case OrderSide.sell:
      if (heldQuantity == 0) {
        return OrderCheck(
          quantity: qty,
          valuePaise: value,
          error: 'You do not hold any shares of this stock',
        );
      }
      if (qty > heldQuantity) {
        return OrderCheck(
          quantity: qty,
          valuePaise: value,
          error: 'You can sell at most $heldQuantity '
              '(you hold $heldQuantity)',
        );
      }
  }
  return OrderCheck(quantity: qty, valuePaise: value);
}
