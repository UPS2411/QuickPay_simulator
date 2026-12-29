import 'package:flutter_test/flutter_test.dart';
import 'package:quickpay_app/format.dart';

void main() {
  test('money uses Indian grouping', () {
    expect(money(999), '₹999');
    expect(money(1000), '₹1,000');
    expect(money(1234567), '₹12,34,567');
  });
}
