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
const home = ShoppingList(id: 1, name: 'בית');
const market = ShoppingList(id: 2, name: 'שוק');
const recipe = Recipe(id: 7, name: 'מרק', items: [milk, salt], yields: 1);

class _Cubit extends RecipeCubit {
  ShoppingList? list;
  List<RecipeItem>? items;

  _Cubit() : super.forTesting(LocalOnlyTransactionHandler(), null, recipe, 1);

  void seed() => emit(RecipeState(
        recipe: recipe,
        selectedYields: 1,
        shoppingLists: const [home, market],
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
  testWidgets('scale, untick salt, type an amount, pick a list', (t) async {
    SharedPreferences.setMockInitialValues({});
    final cubit = _Cubit();
    await t.pump();
    cubit.seed();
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
    expect(find.text('1 ליטר'), findsOneWidget);

    await t.tap(find.byIcon(Icons.add_rounded).first); // 1 → 1½
    await t.pump();
    expect(find.text('1½ ליטר'), findsOneWidget);
    expect(find.text('קורט'), findsOneWidget);

    await t.tap(find.text('מלח'));
    await t.pump();
    expect(find.text('הוסף לבית'), findsOneWidget); // the default list
    expect(find.text('1'), findsOneWidget); // the count, on the button

    await t.tap(find.text('רשימה חדשה'));
    await t.pump();
    expect(find.widgetWithText(TextField, 'מרק'), findsOneWidget); // dish name
    expect(find.text('הוסף לרשימה חדשה'), findsOneWidget);
    await t.enterText(find.text('1½ ליטר'), '2 ליטר');
    await t.tap(find.text('שוק'));
    await t.pump();
    await t.tap(find.text('הוסף לשוק'));
    await t.pumpAndSettle();

    expect(cubit.list, market);
    // Next time the list used last comes first and is picked.
    expect(
        (await SharedPreferences.getInstance()).getInt('recipeIngredientsList'),
        market.id);
    expect(
        cubit.items!.map((i) => (i.name, i.description)), [('חלב', '2 ליטר')]);
    expect(t.takeException(), isNull);
  });
}
