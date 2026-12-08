/// Money helpers.
///
/// All money in the app is an `int` number of **paise** (1 rupee = 100
/// paise). Integers add, subtract and multiply exactly, so there is no
/// floating-point drift anywhere in balances, order values, costs or P&L.
/// Doubles are never used for money; they only appear in UI-only things
/// like colours or animation.
library;

/// Paise in one rupee.
const int paisePerRupee = 100;

/// Formats [paise] as Indian rupees, e.g. `123456789` -> `₹12,34,567.89`.
///
/// Uses Indian digit grouping (last three digits, then groups of two).
/// [sign] adds a leading `+` for positive values (useful for P&L).
String formatInr(int paise, {bool sign = false, bool symbol = true}) {
  final negative = paise < 0;
  final abs = paise.abs();
  final rupees = abs ~/ paisePerRupee;
  final fraction = (abs % paisePerRupee).toString().padLeft(2, '0');
  final prefix = negative ? '-' : (sign && paise > 0 ? '+' : '');
  return '$prefix${symbol ? '₹' : ''}${groupIndian(rupees)}.$fraction';
}

/// Formats a price without the rupee symbol, e.g. `245065` -> `2,450.65`.
String formatPrice(int paise) => formatInr(paise, symbol: false);

/// Formats a change value with an explicit sign, without the rupee symbol,
/// e.g. `-1250` -> `-12.50`, `500` -> `+5.00`.
String formatChange(int paise) => formatInr(paise, sign: true, symbol: false);

/// Groups a non-negative whole number the Indian way: 1234567 -> 12,34,567.
String groupIndian(int value) {
  assert(value >= 0);
  final digits = value.toString();
  if (digits.length <= 3) return digits;
  final last3 = digits.substring(digits.length - 3);
  var rest = digits.substring(0, digits.length - 3);
  final groups = <String>[];
  while (rest.length > 2) {
    groups.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) groups.insert(0, rest);
  return '${groups.join(',')},$last3';
}

/// Returns `part / whole` in **basis points** (1 bp = 0.01 %), rounded half
/// away from zero, using only integer maths. Returns 0 when [whole] is 0.
///
/// Example: `percentBps(250, 10000)` -> `250` (meaning 2.50 %).
int percentBps(int part, int whole) {
  if (whole == 0) return 0;
  return divRound(part * 10000, whole);
}

/// Formats basis points as a percentage string, e.g. `-123` -> `-1.23%`.
String formatBps(int bps, {bool sign = true}) {
  final negative = bps < 0;
  final abs = bps.abs();
  final whole = abs ~/ 100;
  final frac = (abs % 100).toString().padLeft(2, '0');
  final prefix = negative ? '-' : (sign && bps > 0 ? '+' : '');
  return '$prefix$whole.$frac%';
}

/// Integer division rounded half away from zero.
int divRound(int numerator, int denominator) {
  assert(denominator != 0);
  final negative = (numerator < 0) != (denominator < 0);
  final n = numerator.abs();
  final d = denominator.abs();
  final q = (n * 2 + d) ~/ (d * 2);
  return negative ? -q : q;
}
