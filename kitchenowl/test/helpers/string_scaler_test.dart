import 'package:flutter_test/flutter_test.dart';
import 'package:fraction/fraction.dart';
import 'package:kitchenowl/helpers/string_scaler.dart';

void main() {
  test('amounts scale to decimals, never ½ glyphs (RTL flips them)', () {
    expect(StringScaler.scale('1 ליטר', Fraction(1, 2)), '0.5 ליטר');
    expect(StringScaler.scale('3 כפות', Fraction(1, 2)), '1.5 כפות');
    expect(StringScaler.scale('1 כוס', Fraction(1, 3)), '0.33 כוס');
    expect(StringScaler.scale('⅓ כוס', Fraction(1)), '0.33 כוס');
  });
}
