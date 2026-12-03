import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/recipe.dart';

const tomato = RecipeItem(name: "Tomato", description: "2");

void main() {
  test("withYields scales the items", () {
    const recipe = Recipe(name: "foo", items: [tomato], yields: 2);

    expect(recipe.withYields(4).items.single.description, "4");
  });

  test("withYields(1) leaves a recipe without servings as it is", () {
    // yields defaults to 0; scaling it used to throw
    // "FractionException: Denominator cannot be zero."
    const recipe = Recipe(name: "foo", items: [tomato]);

    expect(recipe.withYields(1), same(recipe));
  });

  test("withYields ignores missing or non-positive yields", () {
    const recipe = Recipe(name: "foo", items: [tomato], yields: 2);

    expect(recipe.withYields(null), same(recipe));
    expect(recipe.withYields(0), same(recipe));
    expect(recipe.withYields(2), same(recipe));
  });

  test("withYields takes halves, and doubles a recipe without servings", () {
    const milk = RecipeItem(name: "Milk", description: "1 ליטר");
    const one = Recipe(name: "foo", items: [milk], yields: 1);
    expect(one.withYields(.5).items.single.description, "½ ליטר");
    expect(one.withYields(1.5).items.single.description, "1½ ליטר");

    const none = Recipe(name: "foo", items: [milk]);
    expect(none.withYields(2).items.single.description, "2 ליטר");
  });
}
