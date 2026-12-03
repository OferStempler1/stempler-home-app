import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/cubits/recipe_cubit.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/models/shoppinglist.dart';
import 'package:kitchenowl/widgets/recipe/add_ingredients_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../cubits/local_only_transaction_handler.dart';

const milk = RecipeItem(name: 'חלב', description: '1 ליטר');
const salt = RecipeItem(name: 'מלח', description: 'קורט');
const water = RecipeItem(name: 'מים רותחים', description: '½ כוס');
const home = ShoppingList(id: 1, name: 'בית');
const market = ShoppingList(id: 2, name: 'שוק');
const shop = ShoppingList(id: 3, name: 'סופר');
const party = ShoppingList(id: 4, name: 'מסיבה');
const recipe =
    Recipe(id: 7, name: 'מרק', items: [milk, salt, water], yields: 2);

class _Cubit extends RecipeCubit {
  ShoppingList? list;
  List<RecipeItem>? items;

  _Cubit() : super.forTesting(LocalOnlyTransactionHandler(), null, recipe, 2);

  void seed() => emit(RecipeState(
        recipe: recipe,
        selectedYields: 3,
        shoppingLists: const [home, market, shop, party],
        household: const Household(id: 1, defaultShoppingList: home),
      ));

  @override
  Future<void> addItemsToList(
      [ShoppingList? shoppingList, List<RecipeItem>? items]) async {
    list = shoppingList;
    this.items = items;
  }
}

void main() {
  test('tap water starts unticked, other water does not', () {
    for (final n in [
      'מים',
      'מים רותחים',
      'מי ברז',
      'מים  קרים',
      'Cold water'
    ]) {
      expect(isTapWater(n), isTrue, reason: n);
    }
    for (final n in ['מים מינרליים', 'מי ורדים', 'מי סודה', 'watermelon']) {
      expect(isTapWater(n), isFalse, reason: n);
    }
  });

  testWidgets('one tap on a list adds the ticked items, scaled', (t) async {
    SharedPreferences.setMockInitialValues({'recipeIngredientsList': 3});
    final cubit = _Cubit();
    await t.pump();
    cubit.seed();
    expect(cubit.state.selectedItems, {'חלב', 'מלח'}); // water left out
    cubit.itemSelected(salt); // untick salt on the recipe page
    await t.pumpWidget(MaterialApp(
      localizationsDelegates: [
        ...AppLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('he'),
      home: Scaffold(
        body: BlocProvider<RecipeCubit>.value(
          value: cubit,
          child: const AddIngredientsSheet(),
        ),
      ),
    ));
    await t.pump();
    expect(find.text('מצרך אחד'), findsOneWidget);
    // Last used (סופר) first, then the default (בית); the rest folded.
    expect(find.text('סופר'), findsOneWidget);
    expect(find.text('בית'), findsOneWidget);
    expect(find.text('שוק'), findsNothing);
    await t.tap(find.text('רשימות אחרות (2)'));
    await t.pump();
    await t.tap(find.text('שוק'));
    await t.pumpAndSettle();

    expect(cubit.list, market);
    expect(cubit.items!.map((i) => (i.name, i.description)),
        [('חלב', '1.5 ליטר, 🍴מרק: 1.5 ליטר')]);
    expect(
        (await SharedPreferences.getInstance()).getInt('recipeIngredientsList'),
        market.id);
    expect(t.takeException(), isNull);
  });
}
