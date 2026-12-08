import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/data/models/order.dart';
import 'package:trading_app/domain/order_ticket.dart';

void main() {
  OrderValidation validate({
    OrderSide side = OrderSide.buy,
    String quantity = '1',
    String ltp = '100.00',
    String balance = '10000.00',
    int held = 0,
  }) => OrderTicket.validate(
    symbol: 'RELIANCE',
    side: side,
    quantityText: quantity,
    ltp: Decimal.parse(ltp),
    walletBalance: Decimal.parse(balance),
    quantityHeld: held,
  );

  group('quantity rules', () {
    test('rejects empty, zero, negative and fractional quantities', () {
      expect(validate(quantity: '').rejection, OrderRejection.emptyQuantity);
      expect(validate(quantity: '0').rejection, OrderRejection.notPositive);
      expect(validate(quantity: '-5').rejection, OrderRejection.notPositive);
      expect(validate(quantity: '2.5').rejection, OrderRejection.notAWholeNumber);
      expect(validate(quantity: 'ten').rejection, OrderRejection.invalidNumber);
    });

    test('caps absurd quantities', () {
      expect(
        validate(quantity: '99999999', balance: '999999999999').rejection,
        OrderRejection.aboveMaxQuantity,
      );
    });
  });

  group('buy rules', () {
    test('allows an order that exactly spends the balance', () {
      expect(validate(quantity: '100', ltp: '100.00', balance: '10000.00').isValid, isTrue);
    });

    test('blocks an order one paise beyond the balance', () {
      final result = validate(quantity: '100', ltp: '100.00', balance: '9999.99');
      expect(result.rejection, OrderRejection.insufficientFunds);
      expect(result.error, contains('short by'));
    });
  });

  group('sell rules', () {
    test('blocks selling more than held', () {
      final result = validate(side: OrderSide.sell, quantity: '11', held: 10);
      expect(result.rejection, OrderRejection.insufficientHoldings);
      expect(result.error, contains('10'));
    });

    test('blocks selling with no position', () {
      expect(
        validate(side: OrderSide.sell, quantity: '1', held: 0).rejection,
        OrderRejection.noHoldings,
      );
    });

    test('allows selling the entire position', () {
      expect(validate(side: OrderSide.sell, quantity: '10', held: 10).isValid, isTrue);
    });
  });

  test('order value is exact for prices that a double would round', () {
    expect(
      OrderTicket.orderValue(3, Decimal.parse('1642.85')),
      Decimal.parse('4928.55'),
    );
  });
}
