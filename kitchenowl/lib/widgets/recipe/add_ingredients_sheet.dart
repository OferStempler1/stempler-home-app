import 'package:collection/collection.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kitchenowl/app.dart';
import 'package:kitchenowl/cubits/recipe_cubit.dart';
import 'package:kitchenowl/helpers/list_color.dart';
import 'package:kitchenowl/helpers/recipe_yields.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/shoppinglist.dart';
import 'package:kitchenowl/services/api/api_service.dart';
import 'package:kitchenowl/services/storage/storage.dart';
import 'package:kitchenowl/widgets/recipe/yields_stepper.dart';
import 'package:material_ui/material_ui.dart';

/// Picks which ingredients, how much of each and which list; returns the
/// list they went to.
Future<ShoppingList?> showAddIngredientsSheet(
  BuildContext context,
  RecipeCubit cubit,
) =>
    showModalBottomSheet<ShoppingList>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: AddIngredientsSheet(offline: App.isOffline),
      ),
    );

class AddIngredientsSheet extends StatefulWidget {
  final bool offline; // no new list without the server

  const AddIngredientsSheet({super.key, this.offline = false});

  @override
  State<AddIngredientsSheet> createState() => _AddIngredientsSheetState();
}

class _AddIngredientsSheetState extends State<AddIngredientsSheet> {
  final _amounts = <String, TextEditingController>{};
  final _typed =
      <String>{}; // amounts changed by hand stay when servings change
  final _newName = TextEditingController();
  ShoppingList? _list;
  bool _newList = false;
  bool _allLists = false;
  int? _lastListId; // the list used last time comes first

  static const _lastListKey = 'recipeIngredientsList';

  @override
  void initState() {
    super.initState();
    final state = context.read<RecipeCubit>().state;
    _list = state.shoppingLists.firstWhereOrNull(
          (l) => l.id == state.household?.defaultShoppingList?.id,
        ) ??
        state.shoppingLists.firstOrNull;
    _newList = _list == null && !widget.offline;
    _newName.text = state.recipe.name; // a new list is named after the dish
    PreferenceStorage.getInstance().readInt(key: _lastListKey).then((id) {
      if (!mounted || id == null) return;
      final last = context
          .read<RecipeCubit>()
          .state
          .shoppingLists
          .firstWhereOrNull((l) => l.id == id);
      setState(() {
        _lastListId = id;
        if (last != null && !_newList) _list = last;
      });
    }).catchError((_) {});
  }

  @override
  void dispose() {
    for (final c in _amounts.values) {
      c.dispose();
    }
    _newName.dispose();
    super.dispose();
  }

  Future<ShoppingList?> _createList(RecipeState state, String name) async {
    final api = ApiService.getInstance();
    if (!await api.addShoppingList(
        state.household!, ShoppingList(name: name))) {
      return null;
    }

    return (await api.getShoppingLists(state.household!))
        ?.where((l) => l.name == name)
        .sortedBy<num>((l) => l.id ?? 0)
        .lastOrNull;
  }

  Future<void> _add(RecipeCubit cubit) async {
    final state = cubit.state;
    final list =
        _newList ? await _createList(state, _newName.text.trim()) : _list;
    if (_newList) {
      // Show the new list as a chip next time; a retry then picks it.
      cubit.refresh();
      if (list != null) _newList = false;
    }
    if (!mounted) return;
    if (list == null) {
      showSnackbar(
        context: context,
        content: Text(AppLocalizations.of(context)!.error),
      );
      return;
    }
    await cubit.addItemsToList(
      list,
      state.dynamicRecipe.items
          .where((i) => state.selectedItems.contains(i.name))
          .map((i) => i.copyWith(
                description:
                    toListAmount(_amounts[i.name]?.text ?? i.description),
              ))
          .toList(),
    );
    if (list.id != null) {
      PreferenceStorage.getInstance()
          .writeInt(key: _lastListKey, value: list.id!)
          .catchError((_) {});
    }
    if (mounted) Navigator.of(context).pop(list);
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final cubit = context.read<RecipeCubit>();

    return BlocConsumer<RecipeCubit, RecipeState>(
      listenWhen: (a, b) => a.dynamicRecipe != b.dynamicRecipe,
      listener: (context, state) {
        for (final item in state.dynamicRecipe.items) {
          if (!_typed.contains(item.name)) {
            _amounts[item.name]?.text = item.description;
          }
        }
      },
      builder: (context, state) {
        final items = [
          ...state.dynamicRecipe.items.where((i) => !i.optional),
          ...state.dynamicRecipe.items.where((i) => i.optional),
        ];
        final count =
            items.where((i) => state.selectedItems.contains(i.name)).length;
        final ready = count > 0 &&
            (_newList ? _newName.text.trim().isNotEmpty : _list != null);

        // Last used, then the household's default, then the rest.
        final defaultId = state.household?.defaultShoppingList?.id;
        final lists =
            state.shoppingLists.sortedBy<num>((l) => l.id == _lastListId
                ? 0
                : l.id == defaultId
                    ? 1
                    : 2);
        final shown = _allLists || lists.length <= 3
            ? lists
            : [
                ...lists.take(2),
                // Compared by id: a refresh brings new copies of the same lists.
                if (!_newList &&
                    _list != null &&
                    !lists.take(2).any((l) => l.id == _list!.id))
                  lists.firstWhereOrNull((l) => l.id == _list!.id) ?? _list!,
              ];
        final bigText = Theme.of(context).textTheme.titleLarge;

        return Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            16 +
                // Above the keyboard, else above the system navigation bar.
                (MediaQuery.viewInsetsOf(context).bottom >
                        MediaQuery.viewPaddingOf(context).bottom
                    ? MediaQuery.viewInsetsOf(context).bottom
                    : MediaQuery.viewPaddingOf(context).bottom),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Text(
                  loc.recipeAddIngredients,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: 8),
              YieldsStepper(
                value:
                    state.selectedYields ?? baseYields(state.recipe.madeAmount),
                made: state.recipe.madeAmount,
                unit: state.recipe.yieldsUnit,
                onChanged: cubit.setSelectedYields,
              ),
              const Divider(),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final item in items)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Checkbox(
                              value: state.selectedItems.contains(item.name),
                              onChanged: (_) => cubit.itemSelected(item),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  InkWell(
                                    onTap: () => cubit.itemSelected(item),
                                    child: Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Text(item.name, style: bigText),
                                    ),
                                  ),
                                  TextField(
                                    controller: _amounts.putIfAbsent(
                                      item.name,
                                      () => TextEditingController(
                                        text: item.description,
                                      ),
                                    ),
                                    onChanged: (_) => _typed.add(item.name),
                                    style: const TextStyle(fontSize: 18),
                                    decoration: const InputDecoration(
                                      isDense: true,
                                      hintText: '—',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const Divider(),
              Text(loc.recipeWhichList,
                  style: Theme.of(context).textTheme.titleMedium),
              RadioGroup<int?>(
                groupValue: _newList ? -1 : _list?.id,
                onChanged: (id) => setState(() {
                  _newList = id == -1;
                  if (!_newList) {
                    _list = lists.firstWhereOrNull((l) => l.id == id) ?? _list;
                  }
                }),
                child: Column(
                  children: [
                    for (final l in shown)
                      RadioListTile<int?>(
                        value: l.id,
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Row(
                          children: [
                            CircleAvatar(
                              radius: 7,
                              backgroundColor: listColor(l),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(l.name,
                                  style: const TextStyle(fontSize: 18)),
                            ),
                          ],
                        ),
                      ),
                    if (shown.length < lists.length)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton(
                          onPressed: () => setState(() => _allLists = true),
                          child: Text(
                            loc.recipeOtherLists(lists.length - shown.length),
                          ),
                        ),
                      ),
                    if (!widget.offline)
                      RadioListTile<int?>(
                        value: -1,
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(loc.shoppingListNew,
                            style: const TextStyle(fontSize: 18)),
                      ),
                  ],
                ),
              ),
              if (_newList)
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 48),
                  child: TextField(
                    controller: _newName,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(fontSize: 18),
                    decoration: InputDecoration(
                      isDense: true,
                      labelText: loc.shoppingListName,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              LoadingFilledButton(
                onPressed: ready ? () => _add(cubit) : null,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        _newList
                            ? loc.recipeAddToNewList
                            : loc.recipeAddToList(_list?.name ?? ''),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    // How many go: on the button, not in its sentence.
                    Opacity(
                      opacity: ready ? 1 : 0.38, // greyed with the button
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 26),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.onPrimary,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Text(
                          '$count',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
