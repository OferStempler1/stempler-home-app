import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/services/api/api_service.dart';
import 'package:kitchenowl/services/transaction_handler.dart';
import 'package:kitchenowl/services/transactions/recipe.dart';
import 'package:material_ui/material_ui.dart';

/// A household recipe saved from the library or the community: its source
/// names the original, so removing it loses nothing the library does not have.
bool isFavoriteCopy(Recipe recipe) =>
    recipe.source.trim().startsWith('kitchenowl:///recipe/');

/// "הסרה מהמועדפים": asks, deletes the household's recipe and reloads the
/// stored recipe list (pages read it offline). True when it was removed.
Future<bool> removeFromFavorites(
    BuildContext context, Household household, Recipe recipe) async {
  final loc = AppLocalizations.of(context)!;
  final confirmed = await askForConfirmation(
    context: context,
    title: Text(loc.recipeRemoveFromMine),
    content: Text(isFavoriteCopy(recipe)
        ? loc.recipeRemoveFromMineConfirmation
        : loc.recipeRemoveOwnConfirmation),
    confirmText: loc.recipeRemoveFromMineAction,
  );
  if (!confirmed) return false;
  if (!await ApiService.getInstance().deleteRecipe(recipe)) {
    if (context.mounted) {
      showSnackbar(context: context, content: Text(loc.error));
    }
    return false;
  }
  await TransactionHandler.getInstance()
      .runTransaction(TransactionRecipeGetRecipes(household: household));
  return true;
}
