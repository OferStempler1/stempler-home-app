import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:kitchenowl/helpers/recipe_share.dart';
import 'package:kitchenowl/helpers/recipe_yields.dart';
import 'package:kitchenowl/router.dart';
import 'package:kitchenowl/widgets/recipe/add_ingredients_sheet.dart';
import 'package:kitchenowl/widgets/recipe/recipe_family.dart';
import 'package:kitchenowl/widgets/recipe/recipe_photos.dart';
import 'package:kitchenowl/widgets/recipe/yields_stepper.dart';
import 'package:kitchenowl/app.dart';
import 'package:kitchenowl/cubits/auth_cubit.dart';
import 'package:kitchenowl/cubits/recipe_cubit.dart';
import 'package:kitchenowl/enums/update_enum.dart';
import 'package:kitchenowl/helpers/share.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/pages/recipe_add_update_page.dart';
import 'package:kitchenowl/helpers/recipe_favorites.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/services/api/api_service.dart';
import 'package:kitchenowl/services/storage/storage.dart';
import 'package:kitchenowl/widgets/recipe_markdown_body.dart';
import 'package:kitchenowl/widgets/recipe_source_chip.dart';
import 'package:kitchenowl/widgets/sliver_with_pinned_footer.dart';
import 'package:kitchenowl/helpers/responsive.dart';
import 'package:sliver_tools/sliver_tools.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:tuple/tuple.dart';

class RecipePage extends StatefulWidget {
  final Household? household;
  final Recipe recipe;
  final bool updateOnPlanningEdit;
  final int? selectedYields;
  final bool showHousehold;

  const RecipePage({
    super.key,
    required this.recipe,
    this.household,
    this.updateOnPlanningEdit = false,
    this.selectedYields,
    this.showHousehold = true,
  });

  @override
  _RecipePageState createState() => _RecipePageState();
}

class _RecipePageState extends State<RecipePage> {
  late RecipeCubit cubit;

  /// Recipe text size, on top of the phone's own; a bit bigger by default.
  static const _textScales = [1.0, 1.25, 1.5, 1.75, 2.0, 2.5];
  double _textScale = 1.25;

  void _setTextScale(double scale) {
    setState(() => _textScale = scale);
    PreferenceStorage.getInstance()
        .writeDouble(key: 'recipeTextScale', value: scale)
        .catchError((_) {});
  }

  @override
  void initState() {
    super.initState();
    PreferenceStorage.getInstance()
        .readDouble(key: 'recipeTextScale')
        .then((v) {
      if (mounted && v != null && _textScales.contains(v)) {
        setState(() => _textScale = v);
      }
    }).catchError((_) {});
    cubit = RecipeCubit(
      widget.household,
      widget.recipe,
      widget.selectedYields,
    );
  }

  /// Saves a library recipe to this household's favourites (a copy).
  Future<void> _saveToMine(RecipeState state) async {
    if (state.household!.language == null ||
        state.household!.language != state.recipe.household?.language) {
      final res = await context.push(Uri(
        path: "/household/${state.household!.id}/recipes/scrape",
        queryParameters: {"url": "kitchenowl:///recipe/${state.recipe.id}"},
      ).toString());
      if (mounted && res != null && res == UpdateEnum.updated) {
        Navigator.of(context).pop(UpdateEnum.updated);
      }
    } else {
      final res = await cubit.addRecipeToHousehold();

      if (mounted && res?.id != null) {
        context.go(
          "/household/${state.household!.id}/recipes/details/${res!.id!}",
          extra: Tuple2(state.household!, res),
        );
      }
    }
  }

  /// The filled star: deletes the household's copy, after asking. The
  /// "go to our copy" button below still opens it.
  Future<void> _removeFromMine(Recipe saved) async {
    if (!await removeFromFavorites(context, cubit.state.household!, saved) ||
        !mounted) {
      return;
    }
    cubit.setUpdateState(UpdateEnum.updated);
    await cubit.refresh();
  }

  Future<void> _addIngredients(RecipeState state) async {
    final list = await showAddIngredientsSheet(context, cubit);
    if (list == null || !mounted) return;
    final loc = AppLocalizations.of(context)!;
    showSnackbar(
      context: context,
      width: null,
      duration: const Duration(seconds: 5),
      content: Text(loc.recipeAddedToList(list.name)),
      action: SnackBarAction(
        label: loc.recipeOpenList,
        onPressed: () => router
            .go('/household/${state.household!.id}/items?list=${list.id}'),
      ),
    );
  }

  bool _cooking = false;
  bool _wasAwake = false;
  Timer? _cookedTimer;

  /// Keeps the screen on. Ten minutes of it count as having cooked the
  /// recipe (once per visit, with an undo).
  Future<void> _setCooking(bool on) async {
    setState(() => _cooking = on);
    if (on) {
      // The shopping list may keep the screen on too; leave that as it was.
      _wasAwake = await WakelockPlus.enabled;
      WakelockPlus.enable();
    } else if (!_wasAwake) {
      WakelockPlus.disable();
    }
    if (!mounted) return;
    _cookedTimer?.cancel();
    _cookedTimer = null;
    if (!on) return;
    final loc = AppLocalizations.of(context)!;
    showSnackbar(
        context: context, width: null, content: Text(loc.cookingModeOn));
    if (!_loggedCooked && cubit.state.isOwningHousehold) {
      _cookedTimer = Timer(const Duration(minutes: 10), _logCooked);
    }
  }

  bool _loggedCooked = false;

  Future<void> _logCooked() async {
    if (_loggedCooked || !mounted) return;
    _loggedCooked = true;
    // Already logged for this meal (by hand or an earlier visit).
    if (cookedRecently(cubit.state.recipe.lastCookedAt, DateTime.now())) return;
    if (!await cubit.setCooked(true) || !mounted) return;
    final loc = AppLocalizations.of(context)!;
    showSnackbar(
      context: context,
      width: null,
      duration: const Duration(seconds: 6),
      content: Text(loc.recipeCookedLogged),
      action: SnackBarAction(
        label: loc.undo,
        onPressed: () {
          _loggedCooked = false;
          cubit.setCooked(false);
        },
      ),
    );
  }

  @override
  void dispose() {
    cubit.close();
    _cookedTimer?.cancel();
    if (_cooking && !_wasAwake) WakelockPlus.disable();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: cubit.state.updateState == UpdateEnum.unchanged,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) Navigator.of(context).pop(cubit.state.updateState);
      },
      child: BlocProvider.value(
        value: cubit,
        child: BlocConsumer<RecipeCubit, RecipeState>(
          bloc: cubit,
          listenWhen: (previous, current) => current is RecipeErrorState,
          listener: (context, state) {
            if (state is RecipeErrorState) {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              } else {
                context.go("/");
              }
            }
          },
          builder: (context, state) {
            final left = <Widget>[
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                sliver: SliverList(
                  delegate: SliverChildListDelegate(
                    [
                      Wrap(
                        runSpacing: 8,
                        spacing: 5,
                        children: [
                          if (state.recipe.source.isNotEmpty)
                            RecipeSourceChip(
                              source: state.recipe.source,
                            ),
                          if ((state.recipe.time) > 0)
                            Chip(
                              avatar: Icon(
                                Icons.alarm_rounded,
                                color: Theme.of(context).colorScheme.onPrimary,
                              ),
                              label: Text(
                                "${state.recipe.time} ${AppLocalizations.of(context)!.minutesAbbrev}",
                                style: TextStyle(
                                  color:
                                      Theme.of(context).colorScheme.onPrimary,
                                ),
                              ),
                              backgroundColor:
                                  Theme.of(context).colorScheme.primary,
                              elevation: 3,
                            ),
                          ...state.recipe.tags.map((e) => Chip(
                                key: Key(e.name),
                                label: Text(e.name),
                              )),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (state.recipe.prepTime > 0)
                        Text(
                          "${AppLocalizations.of(context)!.preparationTime}: ${state.recipe.prepTime} ${AppLocalizations.of(context)!.minutesAbbrev}",
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      if (state.recipe.cookTime > 0)
                        Text(
                          "${AppLocalizations.of(context)!.cookingTime}: ${state.recipe.cookTime} ${AppLocalizations.of(context)!.minutesAbbrev}",
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      if (state.recipe.prepTime + state.recipe.cookTime > 0)
                        const SizedBox(height: 16),
                      if (state.isOwningHousehold) const RecipeFamily(),
                      if (state.household != null && state.recipe.id != null)
                        RecipePhotos(
                          key: ValueKey(state.recipe.id),
                          recipe: state.recipe,
                          household: state.household!,
                          me: BlocProvider.of<AuthCubit>(context).getUser(),
                        ),
                    ],
                  ),
                ),
              ),
              if (widget.showHousehold &&
                  BlocProvider.of<AuthCubit>(context).getUser() != null &&
                  !state.isOwningHousehold &&
                  state.recipe.household != null)
                SliverList(
                  delegate: SliverChildListDelegate(
                    [
                      ListTile(
                        leading: HouseholdCircleAvatar(
                          household: state.recipe.household!,
                          radius: 16,
                        ),
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(
                                state.recipe.household!.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (state.recipe.household!.verified)
                              Icon(
                                Icons.verified_rounded,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                          ],
                        ),
                        subtitle: state.recipe.household!.description != null
                            ? Text(
                                state.recipe.household!.description!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              )
                            : null,
                        trailing: const Icon(Icons.arrow_forward_ios_rounded),
                        onTap: () => context.push(
                          "/household/about/${state.recipe.household!.id}",
                          extra: state.recipe.household!,
                        ),
                      ),
                      Divider(),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(
                  child: RecipeMarkdownBody(
                    recipe: state.recipe,
                    timerRoute: state.household != null
                        ? "/household/${state.household!.id}/recipes/details/${state.recipe.id}"
                        : "/recipe/${state.recipe.id}",
                  ),
                ),
              ),
            ];

            final right = SliverWithPinnedFooter(
              sliver: SliverMainAxisGroup(slivers: [
                if (state.recipe.items.isNotEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    sliver: SliverToBoxAdapter(
                      child: YieldsStepper(
                        value: state.selectedYields ??
                            baseYields(state.recipe.madeAmount),
                        made: state.recipe.madeAmount,
                        unit: state.recipe.yieldsUnit,
                        onChanged: cubit.setSelectedYields,
                      ),
                    ),
                  ),
                if (state.recipe.items.where((e) => !e.optional).isNotEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.all(16),
                    sliver: SliverToBoxAdapter(
                      child: Text(
                        '${AppLocalizations.of(context)!.ingredients}:',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                  ),
                if (state.recipe.items.where((e) => !e.optional).isNotEmpty)
                  SliverItemGridList(
                    items: state.dynamicRecipe.items
                        .where((e) => !e.optional)
                        .toList(),
                    selected: (item) => state.selectedItems.contains(item.name),
                    onPressed: Nullable(cubit.itemSelected),
                    onLongPressed:
                        const Nullable<void Function(RecipeItem)>.empty(),
                    // Full-width rows: long names and amounts fit.
                    shoppingListStyle: const ShoppingListStyle(isList: true),
                  ),
                if (state.recipe.items.where((e) => e.optional).isNotEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.all(16),
                    sliver: SliverToBoxAdapter(
                      child: Text(
                        '${AppLocalizations.of(context)!.ingredientsOptional}:',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                  ),
                if (state.recipe.items.where((e) => e.optional).isNotEmpty)
                  SliverItemGridList(
                    items: state.dynamicRecipe.items
                        .where((e) => e.optional)
                        .toList(),
                    selected: (item) => state.selectedItems.contains(item.name),
                    onPressed: Nullable(cubit.itemSelected),
                    onLongPressed:
                        const Nullable<void Function(RecipeItem)>.empty(),
                    // Full-width rows: long names and amounts fit.
                    shoppingListStyle: const ShoppingListStyle(isList: true),
                  ),
              ]),
              footer: Container(
                color: Theme.of(context).colorScheme.surface,
                child: Column(
                  children: [
                    // Any recipe we see, ours or not, can fill our lists.
                    if (state.household != null &&
                        state.recipe.items.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        // The ticked ingredients, at the servings above.
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(52),
                          ),
                          icon: const Icon(Icons.add_shopping_cart_rounded),
                          label: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  AppLocalizations.of(context)!
                                      .recipeAddIngredients,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              _CountPill(state.dynamicRecipe.items
                                  .where((i) =>
                                      state.selectedItems.contains(i.name))
                                  .length),
                            ],
                          ),
                          onPressed: !state.dynamicRecipe.items.any(
                                  (i) => state.selectedItems.contains(i.name))
                              ? null
                              : () => _addIngredients(state),
                        ),
                      ),
                    if (!App.isOffline &&
                        state.household != null &&
                        !state.isOwningHousehold &&
                        state.inHouseholdRecipe == null)
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        width: double.infinity,
                        child: LoadingTextButton(
                          onPressed: () => _saveToMine(state),
                          child: Text(
                            AppLocalizations.of(context)!.recipeSaveToMine,
                          ),
                        ),
                      ),
                    if (state.household != null &&
                        !state.isOwningHousehold &&
                        state.inHouseholdRecipe != null)
                      Container(
                        padding: const EdgeInsets.all(16),
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () async {
                            if (mounted && state.inHouseholdRecipe != null) {
                              final res = await context.push<UpdateEnum>(
                                "/household/${state.household!.id}/recipes/details/${state.inHouseholdRecipe!.id}",
                                extra: Tuple2(
                                    state.household!, state.inHouseholdRecipe!),
                              );
                              // Removed there: the star here empties.
                              if (res == UpdateEnum.deleted) {
                                await cubit.refresh();
                              }
                            }
                          },
                          child: Text(
                            AppLocalizations.of(context)!
                                .recipeGoToInHousehold(state.household!.name),
                          ),
                        ),
                      ),
                    if (state.isOwningHousehold &&
                        (state.household!.featurePlanner ?? false))
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Row(
                          children: [
                            Expanded(
                              child: LoadingElevatedButton(
                                child: Text(
                                  state.plannerYields != null
                                      ? AppLocalizations.of(context)!
                                          .addRecipeToPlanner(
                                          state.plannerYields!,
                                        )
                                      : AppLocalizations.of(context)!
                                          .addRecipeToPlannerShort,
                                ),
                                onPressed: () async {
                                  await cubit.addRecipeToPlanner(
                                    updateOnAdd: widget.updateOnPlanningEdit,
                                  );
                                  if (!mounted) return;
                                  Navigator.of(context).pop(
                                    widget.updateOnPlanningEdit
                                        ? UpdateEnum.updated
                                        : UpdateEnum.unchanged,
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            LoadingElevatedButton(
                              child: const Icon(Icons.calendar_month_rounded),
                              onPressed: () async {
                                final DateTime? cookingDate =
                                    await showDatePicker(
                                  context: context,
                                  initialDate: DateTime.now(),
                                  firstDate: DateTime(2000),
                                  lastDate: DateTime.now()
                                      .add(const Duration(days: 400)),
                                );
                                if (cookingDate != null) {
                                  await cubit.addRecipeToPlanner(
                                    cookingDate:
                                        cookingDate.millisecondsSinceEpoch > 0
                                            ? DateTime.utc(
                                                cookingDate.year,
                                                cookingDate.month,
                                                cookingDate.day)
                                            : null,
                                    updateOnAdd: widget.updateOnPlanningEdit,
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    if (!state.isOwningHousehold &&
                        state.household == null &&
                        BlocProvider.of<AuthCubit>(context).getUser() == null)
                      Container(
                        padding: const EdgeInsets.all(16),
                        width: double.infinity,
                        child: ElevatedButton(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Text(
                              AppLocalizations.of(context)!
                                  .loginToAddToShoppingList,
                              textAlign: TextAlign.center,
                            ),
                          ),
                          onPressed: () => context.go("/signin"),
                        ),
                      ),
                    SizedBox(
                      height: MediaQuery.paddingOf(context).bottom,
                    ),
                  ],
                ),
              ),
            );

            return Scaffold(
              body: Align(
                alignment: Alignment.topCenter,
                child: CustomScrollView(
                  primary: true,
                  slivers: [
                    SliverImageAppBar(
                      title: state.recipe.name,
                      imageUrl: state.recipe.image,
                      imageHash: state.recipe.imageHash,
                      popValue: () => cubit.state.updateState,
                      actions: (isCollapsed) => [
                        if (state.recipe.visibility != RecipeVisibility.private)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: LoadingIconButton(
                              tooltip: AppLocalizations.of(context)!.share,
                              variant: state.recipe.image == null ||
                                      state.recipe.image!.isEmpty ||
                                      isCollapsed
                                  ? LoadingIconButtonVariant.standard
                                  : LoadingIconButtonVariant.filledTonal,
                              onPressed: () async {
                                final uri = Uri.tryParse(App.currentServer +
                                    '/recipe/${widget.recipe.id}');
                                if (uri == null) return;

                                Share.shareUri(context, uri);
                              },
                              icon: Icon(Icons.adaptive.share_rounded),
                            ),
                          ),
                        MenuAnchor(
                          // − and + in the menu, which stays open between taps.
                          menuChildren: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton.outlined(
                                    tooltip: AppLocalizations.of(context)!
                                        .textSmaller,
                                    onPressed: _textScale == _textScales.first
                                        ? null
                                        : () => _setTextScale(_textScales[
                                            _textScales.indexOf(_textScale) -
                                                1]),
                                    icon: const Icon(Icons.remove_rounded),
                                  ),
                                  SizedBox(
                                    width: 72,
                                    child: Text(
                                      // Isolated, or RTL shows "%125".
                                      '\u2066${(_textScale * 100).round()}%\u2069',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  IconButton.filledTonal(
                                    tooltip: AppLocalizations.of(context)!
                                        .textBigger,
                                    onPressed: _textScale == _textScales.last
                                        ? null
                                        : () => _setTextScale(_textScales[
                                            _textScales.indexOf(_textScale) +
                                                1]),
                                    icon: const Icon(Icons.add_rounded),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          builder: (context, controller, child) => IconButton(
                            tooltip: AppLocalizations.of(context)!.textSize,
                            style: !(state.recipe.image == null ||
                                    state.recipe.image!.isEmpty ||
                                    isCollapsed)
                                ? IconButton.styleFrom(
                                    backgroundColor: Theme.of(context)
                                        .colorScheme
                                        .secondaryContainer,
                                  )
                                : null,
                            onPressed: () => controller.isOpen
                                ? controller.close()
                                : controller.open(),
                            icon: const Icon(Icons.format_size_rounded),
                          ),
                        ),
                        // Cooking mode: the screen stays on while you cook.
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: IconButton(
                            tooltip: AppLocalizations.of(context)!.cookingMode,
                            isSelected: _cooking,
                            style: _cooking ||
                                    !(state.recipe.image == null ||
                                        state.recipe.image!.isEmpty ||
                                        isCollapsed)
                                ? IconButton.styleFrom(
                                    backgroundColor: _cooking
                                        ? Theme.of(context).colorScheme.primary
                                        : Theme.of(context)
                                            .colorScheme
                                            .secondaryContainer,
                                    foregroundColor: _cooking
                                        ? Theme.of(context)
                                            .colorScheme
                                            .onPrimary
                                        : null,
                                  )
                                : null,
                            onPressed: () => _setCooking(!_cooking),
                            icon: const Icon(
                                Icons.local_fire_department_outlined),
                            selectedIcon:
                                const Icon(Icons.local_fire_department_rounded),
                          ),
                        ),
                        // Our copy of a library recipe: the filled star takes
                        // it out of the favourites and goes back.
                        if (!App.isOffline &&
                            state.isOwningHousehold &&
                            isFavoriteCopy(state.recipe))
                          LoadingIconButton(
                            tooltip: AppLocalizations.of(context)!
                                .recipeRemoveFromMineAction,
                            variant: state.recipe.image == null ||
                                    state.recipe.image!.isEmpty ||
                                    isCollapsed
                                ? LoadingIconButtonVariant.standard
                                : LoadingIconButtonVariant.filledTonal,
                            icon: const Icon(Icons.star_rounded),
                            onPressed: () async {
                              if (await removeFromFavorites(context,
                                      state.household!, state.recipe) &&
                                  mounted) {
                                Navigator.of(context).pop(UpdateEnum.deleted);
                              }
                            },
                          ),
                        if (!App.isOffline && state.isOwningHousehold)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: LoadingIconButton(
                              tooltip: AppLocalizations.of(context)!.recipeEdit,
                              variant: state.recipe.image == null ||
                                      state.recipe.image!.isEmpty ||
                                      isCollapsed
                                  ? LoadingIconButtonVariant.standard
                                  : LoadingIconButtonVariant.filledTonal,
                              onPressed: () async {
                                final res = await Navigator.of(context)
                                    .push<UpdateEnum>(MaterialPageRoute(
                                  builder: (context) => AddUpdateRecipePage(
                                    household: state.household!,
                                    recipe: state.recipe,
                                  ),
                                ));
                                if (res == UpdateEnum.updated) {
                                  cubit.setUpdateState(UpdateEnum.updated);
                                  await cubit.refresh();
                                }
                                if (res == UpdateEnum.deleted) {
                                  if (!mounted) return;
                                  Navigator.of(context).pop(UpdateEnum.deleted);
                                }
                              },
                              icon: const Icon(Icons.edit),
                            ),
                          ),
                        if (!App.isOffline &&
                            state.isOwningHousehold &&
                            canShareRecipes(context, state.household))
                          MenuAnchor(
                            menuChildren: [
                              CheckboxMenuButton(
                                value: isShared(state.recipe),
                                onChanged: (shared) async {
                                  if (await setRecipeShared(
                                      context, state.recipe, shared ?? false)) {
                                    cubit.setUpdateState(UpdateEnum.updated);
                                    await cubit.refresh();
                                  }
                                },
                                child: Text(AppLocalizations.of(context)!
                                    .recipeShareAll),
                              ),
                            ],
                            builder: (context, controller, child) => Padding(
                              padding: const EdgeInsetsDirectional.only(end: 8),
                              child: LoadingIconButton(
                                tooltip: AppLocalizations.of(context)!.more,
                                variant: state.recipe.image == null ||
                                        state.recipe.image!.isEmpty ||
                                        isCollapsed
                                    ? LoadingIconButtonVariant.standard
                                    : LoadingIconButtonVariant.filledTonal,
                                onPressed: () async => controller.isOpen
                                    ? controller.close()
                                    : controller.open(),
                                icon: Icon(Icons.adaptive.more_rounded),
                              ),
                            ),
                          ),
                        // A library recipe: a star saves it to the favourites;
                        // once saved, a filled star opens the family's copy.
                        if (!App.isOffline &&
                            state.household != null &&
                            !state.isOwningHousehold)
                          LoadingIconButton(
                            tooltip: state.inHouseholdRecipe == null
                                ? AppLocalizations.of(context)!.recipeSaveToMine
                                : AppLocalizations.of(context)!
                                    .recipeRemoveFromMineAction,
                            variant: state.recipe.image == null ||
                                    state.recipe.image!.isEmpty ||
                                    isCollapsed
                                ? LoadingIconButtonVariant.standard
                                : LoadingIconButtonVariant.filledTonal,
                            icon: Icon(state.inHouseholdRecipe == null
                                ? Icons.star_border_rounded
                                : Icons.star_rounded),
                            onPressed: () async {
                              final saved = state.inHouseholdRecipe;
                              if (saved == null) return _saveToMine(state);
                              return _removeFromMine(saved);
                            },
                          ),
                        // Server admins only: edit or delete someone's recipe.
                        if (!state.isOwningHousehold &&
                            !App.isOffline &&
                            (context
                                    .read<AuthCubit>()
                                    .getUser()
                                    ?.hasServerAdminRights() ??
                                false))
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: MenuAnchor(
                              menuChildren: [
                                if (context
                                        .read<AuthCubit>()
                                        .getUser()
                                        ?.hasServerAdminRights() ??
                                    false) ...[
                                  MenuItemButton(
                                    child: Text(AppLocalizations.of(context)!
                                        .recipeEdit),
                                    leadingIcon: Icon(Icons.edit_rounded),
                                    onPressed: () async {
                                      if (state.recipe.household != null) {
                                        final res = await Navigator.of(context)
                                            .push<UpdateEnum>(MaterialPageRoute(
                                          builder: (context) =>
                                              AddUpdateRecipePage(
                                            household: state.recipe.household!,
                                            recipe: state.recipe,
                                          ),
                                        ));
                                        if (res == UpdateEnum.updated)
                                          cubit.refresh();
                                        if (res == UpdateEnum.deleted) {
                                          if (!mounted) return;
                                          Navigator.of(context)
                                              .pop(UpdateEnum.deleted);
                                        }
                                      }
                                    },
                                  ),
                                  MenuItemButton(
                                    child: Text(AppLocalizations.of(context)!
                                        .recipeDelete),
                                    leadingIcon:
                                        Icon(Icons.delete_forever_rounded),
                                    onPressed: () async {
                                      final confirmed =
                                          await askForConfirmation(
                                        context: context,
                                        title: Text(
                                          AppLocalizations.of(context)!
                                              .recipeDelete,
                                        ),
                                        content: Text(
                                          AppLocalizations.of(context)!
                                              .recipeDeleteConfirmation(
                                                  state.recipe.name),
                                        ),
                                      );
                                      if (confirmed) {
                                        ApiService.getInstance()
                                            .deleteRecipe(state.recipe);
                                        if (!mounted) return;
                                        Navigator.of(context)
                                            .pop(UpdateEnum.deleted);
                                      }
                                    },
                                  ),
                                ],
                              ],
                              builder: (context, controller, child) => Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: LoadingIconButton(
                                  tooltip: AppLocalizations.of(context)!.more,
                                  variant: state.recipe.image == null ||
                                          state.recipe.image!.isEmpty ||
                                          isCollapsed
                                      ? LoadingIconButtonVariant.standard
                                      : LoadingIconButtonVariant.filledTonal,
                                  onPressed: () async {
                                    if (controller.isOpen) {
                                      controller.close();
                                    } else {
                                      controller.open();
                                    }
                                  },
                                  icon: Icon(Icons.adaptive.more_rounded),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    // The recipe itself in the chosen text size.
                    MediaQuery(
                      data: MediaQuery.of(context).copyWith(
                        textScaler: TextScaler.linear(
                          MediaQuery.textScalerOf(context).scale(10) /
                              10 *
                              _textScale,
                        ),
                      ),
                      child: SliverCrossAxisConstrained(
                        maxCrossAxisExtent: 1600,
                        child: getValueForScreenType<Widget>(
                          context: context,
                          mobile: SliverMainAxisGroup(
                            slivers: left + [right],
                          ),
                          tablet: SliverCrossAxisGroup(
                            slivers: [
                              SliverMainAxisGroup(
                                slivers: left +
                                    [
                                      SliverToBoxAdapter(
                                        child: SizedBox(
                                          height: MediaQuery.paddingOf(context)
                                              .bottom,
                                        ),
                                      ),
                                    ],
                              ),
                              right,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// How many ingredients the button adds.
class _CountPill extends StatelessWidget {
  final int count;

  const _CountPill(this.count);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      constraints: const BoxConstraints(minWidth: 26),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: scheme.onPrimary.withAlpha(count == 0 ? 90 : 255),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Text(
        '$count',
        textAlign: TextAlign.center,
        style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w700),
      ),
    );
  }
}
