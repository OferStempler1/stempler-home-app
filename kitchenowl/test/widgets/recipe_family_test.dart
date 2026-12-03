import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/widgets/recipe/recipe_family.dart';

void main() {
  test('a cook in the last 8 hours is this meal', () {
    final now = DateTime(2026, 12, 3, 20);
    expect(cookedRecently(null, now), isFalse);
    expect(cookedRecently(now.subtract(const Duration(hours: 2)), now), isTrue);
    expect(
        cookedRecently(now.subtract(const Duration(hours: 8)), now), isFalse);
    expect(cookedRecently(now.subtract(const Duration(days: 1)), now), isFalse);
  });
}
