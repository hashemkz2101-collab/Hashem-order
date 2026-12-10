import 'package:flutter_test/flutter_test.dart';
import 'package:hashem_order/core/format.dart';

void main() {
  test('money and digits', () {
    expect(money(1500000, withUnit: false), '۱٬۵۰۰٬۰۰۰');
    expect(parseInt('۱۲٬۰۰۰'), 12000);
    expect(enDigits('۱۵-۲'), '15-2');
  });
}
