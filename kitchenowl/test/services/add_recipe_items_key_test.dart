import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/shoppinglist.dart';
import 'package:kitchenowl/services/transactions/shoppinglist.dart';

void main() {
  test('a queued add keeps its idempotency key', () {
    final t = TransactionShoppingListAddRecipeItems(
      household: const Household(id: 1),
      shoppinglist: const ShoppingList(id: 2, name: 'בית'),
      items: const [RecipeItem(name: 'חלב', description: '1 ליטר')],
    );
    expect(
      t.idempotencyKey,
      matches(RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')),
    );
    final again =
        TransactionShoppingListAddRecipeItems.fromJson(t.toJson(), t.timestamp);
    expect(again.idempotencyKey, t.idempotencyKey);
    expect(
      TransactionShoppingListAddRecipeItems(
        household: const Household(id: 1),
        shoppinglist: const ShoppingList(id: 2, name: 'x'),
        items: const [],
      ).idempotencyKey,
      isNot(t.idempotencyKey),
    );
  });
}
