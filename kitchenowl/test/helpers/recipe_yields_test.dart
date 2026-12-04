import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/helpers/recipe_yields.dart';
import 'package:kitchenowl/helpers/string_scaler.dart';

void main() {
  test('steps: halves up to 2, wholes above, never below ½', () {
    expect(stepYields(1, 1), 1.5);
    expect(stepYields(1.5, 1), 2);
    expect(stepYields(2, 1), 3);
    expect(stepYields(3, -1), 2);
    expect(stepYields(2, -1), 1.5);
    expect(stepYields(.5, -1), .5);
    expect(stepYields(2.3, 1), 3);
    expect(stepYields(1.3, -1), 1);
  });

  test('friendly numbers', () {
    expect(friendlyNumber(.5), '0.5');
    expect(friendlyNumber(1.5), '1.5');
    expect(friendlyNumber(2), '2');
    expect(friendlyNumber(.25), '0.25');
  });

  test('typed amounts', () {
    expect(parseYields('1,5'), 1.5);
    expect(parseYields('½'), .5);
    expect(parseYields('1½'), 1.5);
    expect(parseYields('1 1/2'), 1.5);
    expect(parseYields('3'), 3);
    expect(parseYields('0'), isNull);
    expect(parseYields('אבג'), isNull);
    expect(parseYields(''), isNull);
    expect(parseYields('1e999'), isNull);
    expect(parseYields('NaN'), isNull);
  });

  test('scaling 1 ליטר to 2 and to ½; words without numbers stay', () {
    expect(StringScaler.scale('1 ליטר', yieldsFactor(2, 1)), '2 ליטר');
    expect(StringScaler.scale('1 ליטר', yieldsFactor(.5, 1)), '0.5 ליטר');
    expect(StringScaler.scale('3 כפות', yieldsFactor(1, 2)), '1.5 כפות');
    expect(StringScaler.scale('קורט', yieldsFactor(2, 1)), 'קורט');
    expect(StringScaler.scale('לפי הטעם', yieldsFactor(3, 1)), 'לפי הטעם');
    expect(StringScaler.scaleAmount('2 כוסות (200 גרם)', yieldsFactor(2, 1)),
        '4 כוסות');
    expect(StringScaler.scaleAmount('2 כוסות (200 גרם)', yieldsFactor(1, 1)),
        '2 כוסות (200 גרם)');
    expect(StringScaler.scaleAmount('⅓ כוס', yieldsFactor(1, 1)), '0.33 כוס');
    // On screen only: kitchen fractions, isolated so RTL can't flip them.
    String shown(String s) =>
        StringScaler.shown(s).replaceAll(RegExp('[\u2066\u2069]'), '');
    expect(shown('0.667 כוס'), '⅔ כוס');
    expect(shown('1.5 ליטר, 0.25 כפית'), '1½ ליטר, ¼ כפית');
    expect(shown('1.37 ק״ג'), '1.37 ק״ג');
    expect(shown('0.999 כוס'), '1 כוס');
    expect(shown('1,500 גרם'), '1,500 גרם');
    expect(shown('0.5 כוס (1,250 גרם)'), '½ כוס (1,250 גרם)');
    expect(StringScaler.shown('⅓ כוס'), '\u2066⅓\u2069 כוס');
    expect(StringScaler.scale('1 כוס', yieldsFactor(1, 3)), '0.33 כוס');
  });

  test('amounts for the list: dot decimals', () {
    expect(toListAmount('1½ כוסות, שטופות'), '1.5 כוסות, שטופות');
    expect(toListAmount('⅓ כוס'), '0.333 כוס');
    expect(toListAmount('⅙ כוס'), '0.167 כוס');
    expect(StringScaler.scale('250 גרם', yieldsFactor(6, 1)), '1500 גרם');
    expect(toListAmount('2 כוסות'), '2 כוסות');
    expect(toListAmount('לפי הטעם'), 'לפי הטעם');
  });
}
