import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/domain/order_validation.dart';
import 'package:trading_app/domain/portfolio_models.dart';

void main() {
  group('parseQuantity', () {
    test('accepts whole positive numbers', () {
      expect(parseQuantity('1').quantity, 1);
      expect(parseQuantity(' 25 ').quantity, 25);
      expect(parseQuantity('+7').quantity, 7);
      expect(parseQuantity('007').quantity, 7);
      expect(parseQuantity('1000000').quantity, 1000000);
    });

    test('rejects fractional, negative, zero and junk with a message', () {
      expect(parseQuantity('').error, 'Enter a quantity');
      expect(parseQuantity('1.5').error, 'Quantity must be a whole number');
      expect(parseQuantity('2.0').error, 'Quantity must be a whole number');
      expect(parseQuantity('-3').error, 'Quantity cannot be negative');
      expect(parseQuantity('0').error, 'Quantity must be at least 1');
      expect(parseQuantity('abc').error, 'Enter a valid whole number');
      expect(parseQuantity('1e3').error, 'Enter a valid whole number');
      expect(parseQuantity('1000001').isValid, isFalse);
      expect(parseQuantity('99999999999999999999').isValid, isFalse);
    });
  });

  group('checkOrder', () {
    OrderCheck check(OrderSide side, String qty,
            {int ltp = 10000, int balance = 50000, int held = 0}) =>
        checkOrder(
          side: side,
          quantityText: qty,
          ltpPaise: ltp,
          balancePaise: balance,
          heldQuantity: held,
        );

    test('buy within balance is allowed and value is exact', () {
      final r = check(OrderSide.buy, '5'); // 5 x ₹100 = ₹500 = balance
      expect(r.canSubmit, isTrue);
      expect(r.valuePaise, 50000);
    });

    test('buy above balance is blocked with a clear error', () {
      final r = check(OrderSide.buy, '6');
      expect(r.canSubmit, isFalse);
      expect(r.valuePaise, 60000);
      expect(r.error, contains('Insufficient balance'));
    });

    test('sell more than held is blocked', () {
      final r = check(OrderSide.sell, '4', held: 3);
      expect(r.canSubmit, isFalse);
      expect(r.error, contains('at most 3'));
      expect(check(OrderSide.sell, '3', held: 3).canSubmit, isTrue);
    });

    test('sell with nothing held is blocked', () {
      expect(check(OrderSide.sell, '1').error,
          'You do not hold any shares of this stock');
    });

    test('invalid quantity text blocks both sides', () {
      expect(check(OrderSide.buy, '1.5').canSubmit, isFalse);
      expect(check(OrderSide.sell, '-1', held: 10).canSubmit, isFalse);
    });
  });
}
