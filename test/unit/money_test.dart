import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/money.dart';

void main() {
  group('formatInr', () {
    test('uses Indian digit grouping', () {
      expect(formatInr(0), '₹0.00');
      expect(formatInr(5), '₹0.05');
      expect(formatInr(99999), '₹999.99');
      expect(formatInr(100000), '₹1,000.00');
      expect(formatInr(12345678), '₹1,23,456.78');
      expect(formatInr(100000000), '₹10,00,000.00');
      expect(formatInr(123456789012), '₹1,23,45,67,890.12');
    });

    test('handles signs', () {
      expect(formatInr(-1250), '-₹12.50');
      expect(formatInr(1250, sign: true), '+₹12.50');
      expect(formatInr(0, sign: true), '₹0.00');
      expect(formatChange(-5), '-0.05');
      expect(formatChange(500), '+5.00');
      expect(formatPrice(245065), '2,450.65');
    });
  });

  group('percent maths', () {
    test('percentBps is exact and rounds half away from zero', () {
      expect(percentBps(250, 10000), 250); // 2.50 %
      expect(percentBps(1, 3), 3333); // 33.33 %
      expect(percentBps(2, 3), 6667); // 66.67 %
      expect(percentBps(-2, 3), -6667);
      expect(percentBps(5, 0), 0);
    });

    test('formatBps', () {
      expect(formatBps(250), '+2.50%');
      expect(formatBps(-5), '-0.05%');
      expect(formatBps(0), '0.00%');
      expect(formatBps(12345, sign: false), '123.45%');
    });

    test('divRound', () {
      expect(divRound(5, 2), 3);
      expect(divRound(-5, 2), -3);
      expect(divRound(4, 3), 1);
      expect(divRound(7, -2), -4);
    });
  });

  test('integer paise never drift (the classic 0.1 + 0.2 case)', () {
    // 10 paise + 20 paise is exactly 30 paise, repeated a million times.
    var total = 0;
    for (var i = 0; i < 1000000; i++) {
      total += 10 + 20;
    }
    expect(total, 30000000);
    expect(formatInr(total), '₹3,00,000.00');
  });
}
