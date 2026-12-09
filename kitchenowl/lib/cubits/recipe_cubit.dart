import 'package:collection/collection.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fraction/fraction.dart';
import 'package:kitchenowl/models/nullable.dart';
import 'package:kitchenowl/helpers/recipe_yields.dart';
import 'package:kitchenowl/app.dart';
import 'package:kitchenowl/enums/update_enum.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/planner.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/models/shoppinglist.dart';
import 'package:kitchenowl/services/api/api_service.dart';
import 'package:kitchenowl/services/transaction_handler.dart';
import 'package:kitchenowl/services/transactions/household.dart';
import 'package:kitchenowl/services/transactions/planner.dart';
import 'package:kitchenowl/services/transactions/recipe.dart';
import 'package:kitchenowl/services/transactions/shoppinglist.dart';

class RecipeCubit extends Cubit<RecipeState> {
  final TransactionHandler _transactionHandler;

  RecipeCubit(Household? household, Recipe recipe, num? selectedYields)
      : this.forTesting(TransactionHandler.getInstance(), household, recipe,
            selectedYields);

  RecipeCubit.forTesting(TransactionHandler transactionHandler,
      Household? household, Recipe recipe, num? selectedYields)
      : _transactionHandler = transactionHandler,
        super(RecipeState(
          recipe: recipe,
          selectedYields: selectedYields?.toDouble(),
          household: household,
        )) {
    refresh();
  }

  void itemSelected(RecipeItem item) {
    final Set<String> selectedItems = Set.from(state.selectedItems);
    if (!selectedItems.remove(item.name)) {
      selectedItems.add(item.name);
    }
    emit(state.copyWith(selectedItems: selectedItems));
  }

  void setSelectedYields(double selectedYields) {
    emit(state.copyWith(
      selectedYields: selectedYields,
    ));
  }

  bool _cookBusy = false;

  /// Logs (or undoes) a cook of this recipe. True when the server took it.
  Future<bool> setCooked(bool cooked) async {
    if (_cookBusy) return false; // a double tap is one cook
    _cookBusy = true;
    final res = await ApiService.getInstance()
        .setRecipeCooked(state.recipe, cooked)
        .catchError((_) => null)
        .whenComplete(() => _cookBusy = false);
    if (res == null || isClosed) return false;
    emit(state.copyWith(
      recipe: state.recipe.copyWith(
        cookedCount: res.$1,
        lastCookedAt: Nullable(res.$2),
      ),
    ));
    setUpdateState(UpdateEnum.updated);

    return true;
  }

  /// Likes or unlikes for a member: yourself, or anyone as an admin.
  Future<bool> toggleLike(int userId) async {
    final liked = !state.recipe.likedBy.contains(userId);
    final res = await ApiService.getInstance()
        .setRecipeLike(state.recipe, userId, liked)
        .catchError((_) => null);
    if (res == null || isClosed) return false;
    emit(state.copyWith(recipe: state.recipe.copyWith(likedBy: res)));
    setUpdateState(UpdateEnum.updated);

    return true;
  }

  void setUpdateState(UpdateEnum updateState) {
    emit(state.copyWith(updateState: updateState));
  }

  Future<void> refresh() async {
    final recipeFuture = _transactionHandler
        .runTransaction(TransactionRecipeGetRecipe(recipe: state.recipe));
    Future<List<ShoppingList>>? shoppingLists;
    Future<Household?>? household;
    if (state.household != null) {
      shoppingLists = _transactionHandler.runTransaction(
        TransactionShoppingListGet(household: state.household!),
        forceOffline: true,
      );
      household = _transactionHandler.runTransaction(
        TransactionHouseholdGet(household: state.household!),
      );
    }
    final (recipe, statusCode) = await recipeFuture;
    if (recipe == null) {
      emit(RecipeErrorState(recipe: state.recipe));
      return;
    }

    Recipe? inHouseholdRecipe;
    if (state.household != null && recipe.householdId != state.household!.id) {
      final allRecipes = await TransactionHandler.getInstance().runTransaction(
        TransactionRecipeGetRecipes(household: state.household!),
        forceOffline: true,
      );
      inHouseholdRecipe = allRecipes.firstWhereOrNull((r) {
        if (r.source.trim().isEmpty) return false;
        final match = RegExp(
                """(kitchenowl:\/\/|${App.currentServer})\/recipe\/${recipe.id}\$""")
            .matchAsPrefix(r.source.trim());

        return match != null;
      });
    }

    final fresh = RecipeState(
      recipe: recipe,
      updateState: state.updateState,
      selectedYields: state.selectedYields ?? baseYields(recipe.madeAmount),
      shoppingLists: shoppingLists != null ? await shoppingLists : const [],
      household: (await household) ?? state.household,
      inHouseholdRecipe: inHouseholdRecipe,
    );
    // The user's ticks stay while the ingredients are the same ones.
    final same = const SetEquality<String>().equals(
      state.recipe.items.map((e) => e.name).toSet(),
      recipe.items.map((e) => e.name).toSet(),
    );
    emit(same ? fresh.copyWith(selectedItems: state.selectedItems) : fresh);
  }

  /// Adds [items] (default: the ticked ones, scaled) to [shoppingList].
  Future<void> addItemsToList(
      [ShoppingList? shoppingList, List<RecipeItem>? items]) async {
    shoppingList ??= state.household?.defaultShoppingList;
    if (shoppingList != null) {
      await _transactionHandler
          .runTransaction(TransactionShoppingListAddRecipeItems(
        household: state.household!,
        shoppinglist: shoppingList,
        items: items ??
            state.dynamicRecipe.items
                .where((item) => state.selectedItems.contains(item.name))
                .toList(),
      ));
    }
  }

  Future<void> addRecipeToPlanner(
      {DateTime? cookingDate, bool updateOnAdd = false}) async {
    if (state.household != null) {
      await _transactionHandler.runTransaction(TransactionPlannerAddRecipe(
        household: state.household!,
        recipePlan: RecipePlan(
          recipe: state.recipe,
          cookingDate: cookingDate,
          // The planner keeps whole servings.
          yields: state.plannerYields,
        ),
      ));
      if (updateOnAdd) setUpdateState(UpdateEnum.updated);
    }
  }

  Future<Recipe?> addRecipeToHousehold() async {
    if (state.household != null) {
      final res = await ApiService.getInstance().addRecipe(
        state.household!,
        state.recipe.copyWith(
          source: "kitchenowl:///recipe/${state.recipe.id}",
          visibility: RecipeVisibility.private,
        ),
      );
      if (res != null) setUpdateState(UpdateEnum.updated);
      return res;
    }
    return null;
  }
}

final class RecipeState extends Equatable {
  final Set<String> selectedItems;
  final Recipe recipe;
  final Recipe dynamicRecipe;
  final double? selectedYields;
  final UpdateEnum updateState;
  final List<ShoppingList> shoppingLists;
  final Household? household;
  final Recipe? inHouseholdRecipe;

  RecipeState.custom({
    required this.recipe,
    required this.selectedItems,
    this.selectedYields = 0,
    this.updateState = UpdateEnum.unchanged,
    this.shoppingLists = const [],
    this.household,
    this.inHouseholdRecipe,
  }) : dynamicRecipe = recipe.withYields(selectedYields);

  RecipeState({
    required this.recipe,
    this.updateState = UpdateEnum.unchanged,
    double? selectedYields,
    this.shoppingLists = const [],
    this.household,
    this.inHouseholdRecipe,
  })  : selectedYields = selectedYields,
        dynamicRecipe = recipe.withYields(selectedYields),
        selectedItems = recipe.items
            .where((e) => !e.optional && !isTapWater(e.name))
            .map((e) => e.name)
            .toSet();

  RecipeState copyWith({
    Recipe? recipe,
    Set<String>? selectedItems,
    double? selectedYields,
    UpdateEnum? updateState,
    List<ShoppingList>? shoppingLists,
    Household? household,
    Recipe? inHouseholdRecipe,
  }) =>
      RecipeState.custom(
        recipe: recipe ?? this.recipe,
        selectedItems: selectedItems ?? this.selectedItems,
        selectedYields: selectedYields ?? this.selectedYields,
        shoppingLists: shoppingLists ?? this.shoppingLists,
        updateState: updateState ?? this.updateState,
        household: household ?? this.household,
        inHouseholdRecipe: inHouseholdRecipe ?? this.inHouseholdRecipe,
      );

  @override
  List<Object?> get props => [
        recipe,
        selectedItems,
        selectedYields,
        dynamicRecipe,
        shoppingLists,
        updateState,
        household,
        inHouseholdRecipe,
      ];

  /// Shown for another amount than the recipe is written for.
  bool get isScaled =>
      selectedYields != null &&
      selectedYields! > 0 &&
      selectedYields != baseYields(recipe.madeAmount);

  Fraction? get scaleFactor =>
      isScaled ? yieldsFactor(selectedYields!, recipe.madeAmount) : null;

  /// The planner keeps whole servings.
  /// The plan counts servings, so an amount in litres is turned back into
  /// servings of the recipe.
  int? get plannerYields => isScaled
      ? (selectedYields! /
              baseYields(recipe.madeAmount) *
              baseYields(recipe.yields))
          .round()
          .clamp(1, 999)
      : null;

  bool get isOwningHousehold =>
      household != null && recipe.householdId == household!.id;
}

final class RecipeErrorState extends RecipeState {
  RecipeErrorState({required super.recipe});
}

/// Plain water comes from the tap: it starts unticked, so it does not land on
/// a shopping list unless asked. Mineral water, soda or rose water do not match.
bool isTapWater(String name) => RegExp(
      r'^(מי ברז|מים( (קרים|חמים|חמימים|רותחים|פושרים|מהברז|קרים מאוד))?'
      r'|(cold |warm |hot |boiling |lukewarm |tap )?water)$',
      caseSensitive: false,
    ).hasMatch(name.trim().replaceAll(RegExp(r'\s+'), ' '));
