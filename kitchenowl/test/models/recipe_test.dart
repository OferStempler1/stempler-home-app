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
    expect(one.withYields(.5).items.single.description, "0.5 ליטר");
    expect(one.withYields(1.5).items.single.description, "1.5 ליטר");

    const none = Recipe(name: "foo", items: [milk]);
    expect(none.withYields(2).items.single.description, "2 ליטר");
  });

  test("scales the server's amounts from the exact yield (D30)", () {
    const rice = RecipeItem(
      name: "אורז",
      description: "1 כוס (200 גרם), שטוף",
      amount: 1,
      unit: "כוס",
      note: "(200 גרם), שטוף",
    );
    const salt =
        RecipeItem(name: "מלח", description: "לפי הטעם", note: "לפי הטעם");
    const soup = Recipe(
      name: "מרק",
      items: [rice, salt],
      yields: 2,
      yieldsAmount: 1.5,
      yieldsUnit: "ליטר",
    );
    final big = soup.withYields(3);
    expect(big.items.first.description, "2 כוס, שטוף");
    expect(big.items.last.description, "לפי הטעם");
    expect(soup.withYields(1.5), same(soup));
    expect(soup.withYields(.75).items.first.description, "0.5 כוס, שטוף");
    // A new whole yield from the edit page drops the exact one.
    expect(soup.copyWith(yields: 4).yieldsAmount, isNull);
    expect(soup.copyWith(yields: 4).yieldsUnit, isNull);
    expect(soup.copyWith(yields: 4).toJson()['yields_unit'], '');
    expect(soup.toJson()['yields_unit'], 'ליטר');
    expect(soup.copyWith(name: "x").yieldsAmount, 1.5);
  });
}
