import 'package:collection/collection.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kitchenowl/app.dart';
import 'package:kitchenowl/cubits/recipe_cubit.dart';
import 'package:kitchenowl/helpers/list_color.dart';
import 'package:kitchenowl/helpers/recipe_to_list.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/shoppinglist.dart';
import 'package:kitchenowl/services/api/api_service.dart';
import 'package:kitchenowl/services/storage/storage.dart';
import 'package:material_ui/material_ui.dart';

/// Asks only which list: the ingredients ticked on the recipe page, at the
/// servings picked there, go to the list tapped. Returns that list.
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
  final _newName = TextEditingController();
  bool _newList = false;
  bool _allLists = false;
  bool _saving = false;
  ShoppingList? _created; // a retry after a failed lookup must not create twice
  int? _lastListId; // the list used last time comes first

  static const _lastListKey = 'recipeIngredientsList';

  @override
  void initState() {
    super.initState();
    _newName.text = context.read<RecipeCubit>().state.recipe.name;
    PreferenceStorage.getInstance().readInt(key: _lastListKey).then((id) {
      if (mounted && id != null) setState(() => _lastListId = id);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _newName.dispose();
    super.dispose();
  }

  Future<ShoppingList?> _createList(RecipeState state, String name) async {
    final api = ApiService.getInstance();
    if (_created?.name != name) {
      if (!await api.addShoppingList(
          state.household!, ShoppingList(name: name))) {
        return null;
      }
      _created = ShoppingList(name: name); // made; its id is still unknown
    }

    return (await api.getShoppingLists(state.household!))
        ?.where((l) => l.name == name)
        .sortedBy<num>((l) => l.id ?? 0)
        .lastOrNull;
  }

  Future<void> _save(RecipeCubit cubit, ShoppingList? picked) async {
    if (_saving) return;
    setState(() => _saving = true);
    final state = cubit.state;
    final list = picked ?? await _createList(state, _newName.text.trim());
    if (picked == null) cubit.refresh(); // the new list shows next time
    if (!mounted) return;
    if (list == null) {
      setState(() => _saving = false);
      showSnackbar(
        context: context,
        content: Text(AppLocalizations.of(context)!.error),
      );
      return;
    }
    await cubit.addItemsToList(
      list,
      toListItems(
        state.recipe.name,
        state.dynamicRecipe.items
            .where((i) => state.selectedItems.contains(i.name)),
        // shortcut: the household's items as its lists know them (on them
        // or bought); an item on no list is not matched by name.
        known: [
          for (final l in state.shoppingLists) ...[
            ...l.items,
            ...l.recentItems,
          ],
        ],
        onList: list.items,
      ),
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
    final state = context.watch<RecipeCubit>().state; // lists may still load
    final count = state.dynamicRecipe.items
        .where((i) => state.selectedItems.contains(i.name))
        .length;
    // Last used, then the household's default, then the rest.
    final defaultId = state.household?.defaultShoppingList?.id;
    final lists = state.shoppingLists.sortedBy<num>(
        (l) => l.id == _lastListId ? 0 : (l.id == defaultId ? 1 : 2));
    final shown = _allLists || lists.length <= 3 ? lists : lists.take(2);
    const big = TextStyle(fontSize: 19);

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
          Text(
            loc.recipeWhichList,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(
            loc.recipeIngredientsCount(count),
            textAlign: TextAlign.center,
            style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          if (_saving) const LinearProgressIndicator(),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final l in shown)
                  ListTile(
                    enabled: !_saving,
                    leading: CircleAvatar(
                      radius: 8,
                      backgroundColor: listColor(l),
                    ),
                    title: Text(l.name, style: big),
                    onTap: () => _save(cubit, l),
                  ),
                if (shown.length < lists.length)
                  ListTile(
                    leading: const Icon(Icons.expand_more_rounded),
                    title:
                        Text(loc.recipeOtherLists(lists.length - shown.length)),
                    onTap: () => setState(() => _allLists = true),
                  ),
                if (!widget.offline && !_newList)
                  ListTile(
                    enabled: !_saving,
                    leading: const Icon(Icons.add_rounded),
                    title: Text(loc.shoppingListNew, style: big),
                    onTap: () => setState(() => _newList = true),
                  ),
                if (_newList)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _newName,
                            autofocus: true,
                            style: big,
                            onChanged: (_) => setState(() {}),
                            onSubmitted: (_) => _newName.text.trim().isEmpty
                                ? null
                                : _save(cubit, null),
                            decoration: InputDecoration(
                              labelText: loc.shoppingListName,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: _saving || _newName.text.trim().isEmpty
                              ? null
                              : () => _save(cubit, null),
                          child: Text(loc.recipeCreateAndAdd),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
