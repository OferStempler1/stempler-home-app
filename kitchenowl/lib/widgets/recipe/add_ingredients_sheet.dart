import 'package:collection/collection.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kitchenowl/app.dart';
import 'package:kitchenowl/cubits/recipe_cubit.dart';
import 'package:kitchenowl/helpers/list_color.dart';
import 'package:kitchenowl/helpers/recipe_yields.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/shoppinglist.dart';
import 'package:kitchenowl/services/api/api_service.dart';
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

        return Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            16 + MediaQuery.viewInsetsOf(context).bottom,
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
                      Row(
                        children: [
                          Checkbox(
                            value: state.selectedItems.contains(item.name),
                            onChanged: (_) => cubit.itemSelected(item),
                          ),
                          Expanded(
                            child: InkWell(
                              onTap: () => cubit.itemSelected(item),
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                child: Text(
                                  item.name,
                                  style:
                                      Theme.of(context).textTheme.titleMedium,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 120,
                            child: TextField(
                              controller: _amounts.putIfAbsent(
                                item.name,
                                () => TextEditingController(
                                  text: item.description,
                                ),
                              ),
                              onChanged: (_) => _typed.add(item.name),
                              textAlign: TextAlign.center,
                              decoration: const InputDecoration(
                                isDense: true,
                                hintText: '—',
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const Divider(),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final l in state.shoppingLists)
                    ChoiceChip(
                      avatar: CircleAvatar(backgroundColor: listColor(l)),
                      label: Text(l.name),
                      selected: !_newList && l.id == _list?.id,
                      onSelected: (_) => setState(() {
                        _list = l;
                        _newList = false;
                      }),
                    ),
                  if (!widget.offline)
                    ChoiceChip(
                      avatar: const Icon(Icons.add_rounded),
                      label: Text(loc.shoppingListNew),
                      selected: _newList,
                      onSelected: (_) => setState(() => _newList = true),
                    ),
                ],
              ),
              if (_newList)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TextField(
                    controller: _newName,
                    autofocus: true,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(hintText: loc.shoppingListName),
                  ),
                ),
              const SizedBox(height: 12),
              LoadingElevatedButton(
                onPressed: ready ? () => _add(cubit) : null,
                child: Text(loc.recipeAddNumberToList(count)),
              ),
            ],
          ),
        );
      },
    );
  }
}
