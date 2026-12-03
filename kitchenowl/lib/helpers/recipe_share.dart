import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kitchenowl/cubits/auth_cubit.dart';
import 'package:kitchenowl/cubits/household_cubit.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/services/api/api_service.dart';
import 'package:material_ui/material_ui.dart';

/// Only household admins (and owners) may share a recipe with everyone.
bool canShareRecipes(BuildContext context, Household? household) {
  final user = context.read<AuthCubit>().getUser();
  final h = context.read<HouseholdCubit?>()?.state.household ?? household;
  return user != null && h != null && h.hasAdminRights(user);
}

bool isShared(Recipe recipe) => recipe.isPublic;

/// Shares or unshares; sharing asks once what it means. True when saved.
Future<bool> setRecipeShared(
  BuildContext context,
  Recipe recipe,
  bool shared,
) async {
  final loc = AppLocalizations.of(context)!;
  if (shared &&
      !await askForConfirmation(
        context: context,
        title: Text(loc.recipeShareAll),
        content: Text(loc.recipeShareAllExplain),
        confirmText: loc.recipeShareAll,
        confirmBackgroundColor: Theme.of(context).colorScheme.primary,
        confirmForegroundColor: Theme.of(context).colorScheme.onPrimary,
      )) {
    return false;
  }
  final ok = await ApiService.getInstance().setRecipePublic(recipe, shared);
  if (!ok && context.mounted) {
    showSnackbar(context: context, content: Text(loc.error));
  }
  return ok;
}
