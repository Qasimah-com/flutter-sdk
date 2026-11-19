import 'package:flutter_test/flutter_test.dart';
import 'package:qasimha_checkout/src/promo/money_format.dart';

void main() {
  test('groups thousands and drops zero halalas', () {
    expect(formatAmount(1200), '1,200');
    expect(formatAmount(300.5), '300.50');
    expect(formatAmount(1234567.891), '1,234,567.89');
    expect(formatAmount(0), '0');
    expect(formatAmount(99.999), '100');
    expect(formatAmount(5.05), '5.05');
    expect(formatAmount(-42.1), '-42.10');
  });

  test('never contains a currency word or code', () {
    for (final value in [0, 1, 1200, 300.5, 999999999.99]) {
      final text = formatAmount(value);
      expect(text, isNot(contains('SAR')));
      expect(text, isNot(contains('ريال')));
      expect(text, isNot(contains('﷼')));
    }
  });

  test('the query amount has two decimals', () {
    expect(amountParam(1200), '1200.00');
    expect(amountParam(300.5), '300.50');
    expect(amountParam(0.1 + 0.2), '0.30');
  });
}
