import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kitchenowl/widgets/symbol_picker.dart';
import 'package:kitchenowl/cubits/household_add_update/household_update_cubit.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/shoppinglist.dart';
import 'package:kitchenowl/pages/settings_household/household_settings_shoppinglist_locations_page.dart';
import 'package:kitchenowl/widgets/dismissible_card.dart';
import 'package:sliver_tools/sliver_tools.dart';

enum _ShoppinglistAction {
  rename,
  symbol,
  locations,
  delete;
}

class HouseholdSettingsShoppinglistPage extends StatelessWidget {
  const HouseholdSettingsShoppinglistPage({super.key});

  static Future<bool> confirmDeleteShoppingList(
      BuildContext context, ShoppingList shoppinglist) async {
    return await askForConfirmation(
        context: context,
        title: Text(
          AppLocalizations.of(context)!.shoppingListDelete,
        ),
        content: SingleChildScrollView(
          child: ListBody(
            children: [
              Text(
                AppLocalizations.of(context)!.shoppingListDeleteConfirmation(
                  shoppinglist.name,
                ),
              ),
              if (shoppinglist.items.length > 0) const SizedBox(height: 20),
              if (shoppinglist.items.length > 0)
                Text(AppLocalizations.of(context)!
                    .shoppingListContainsEntries(shoppinglist.items.length))
            ],
          ),
        ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            title: Text(AppLocalizations.of(context)!.shoppingLists),
            actions: [
              IconButton(
                icon: const Icon(Icons.add),
                tooltip: AppLocalizations.of(context)!.addShoppingList,
                onPressed: () async {
                  final res = await showDialog<String>(
                    context: context,
                    builder: (BuildContext context) {
                      return TextDialog(
                        title: AppLocalizations.of(context)!.addShoppingList,
                        doneText: AppLocalizations.of(context)!.add,
                        hintText: AppLocalizations.of(context)!.name,
                        isInputValid: (s) => s.isNotEmpty,
                      );
                    },
                  );
                  if (res == null || !context.mounted) return;
                  final icon = await showSymbolPicker(context);
                  if (!context.mounted) return;
                  BlocProvider.of<HouseholdUpdateCubit>(context)
                      .addShoppingList(res, icon: icon);
                },
              ),
            ],
          ),
          SliverCrossAxisConstrained(
            maxCrossAxisExtent: 600,
            child: BlocBuilder<HouseholdUpdateCubit, HouseholdUpdateState>(
              buildWhen: (prev, curr) =>
                  prev.shoppingLists != curr.shoppingLists ||
                  prev is LoadingHouseholdUpdateState,
              builder: (context, state) {
                if (state is LoadingHouseholdUpdateState) {
                  return const SliverToBoxAdapter(
                    child: Center(child: CircularProgressIndicator()),
                  );
                }

                return SliverList(
                  delegate: SliverChildBuilderDelegate(
                    childCount: state.shoppingLists.length,
                    (context, i) => DismissibleCard(
                      key: ValueKey<String>(
                        state.shoppingLists.elementAt(i).name,
                      ),
                      isDismissable: i != 0,
                      confirmDismiss: (direction) async =>
                          await confirmDeleteShoppingList(
                              context, state.shoppingLists.elementAt(i)),
                      onDismissed: (direction) {
                        BlocProvider.of<HouseholdUpdateCubit>(context)
                            .deleteShoppingList(
                          state.shoppingLists.elementAt(i),
                        );
                      },
                      title: Text(
                        state.shoppingLists.elementAt(i).name,
                      ),
                      subtitle: _buildSubtitle(
                        context,
                        state.shoppingLists.elementAt(i),
                        i == 0,
                      ),
                      onTap: () => showActions(
                        context,
                        BlocProvider.of<HouseholdUpdateCubit>(context),
                        state.shoppingLists.elementAt(i),
                        isDefault: i == 0,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget? _buildSubtitle(
    BuildContext context,
    ShoppingList shoppingList,
    bool isDefault,
  ) {
    final parts = [
      if (isDefault) '(${AppLocalizations.of(context)!.defaultWord})',
      if (shoppingList.locations.isNotEmpty)
        AppLocalizations.of(context)!
            .shoppingListLocationsCount(shoppingList.locations.length),
    ];

    return parts.isEmpty ? null : Text(parts.join(' · '));
  }

  /// Rename / locations / delete sheet for [shoppingList], also used by the
  /// shopping list page.
  //ignore: long-method
  static Future<void> showActions(
    BuildContext context,
    HouseholdUpdateCubit cubit,
    ShoppingList shoppingList, {
    required bool isDefault,
  }) async {
    final action = await showKitchenOwlBottomSheet<_ShoppinglistAction>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  shoppingList.name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const Divider(),
              Wrap(
                alignment: WrapAlignment.start,
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.edit_rounded),
                    label: Text(AppLocalizations.of(context)!.rename),
                    onPressed: () =>
                        Navigator.of(context).pop(_ShoppinglistAction.rename),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.emoji_symbols_rounded),
                    label: Text(AppLocalizations.of(context)!.symbol),
                    onPressed: () =>
                        Navigator.of(context).pop(_ShoppinglistAction.symbol),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.location_on_rounded),
                    label: Text(
                      AppLocalizations.of(context)!.shoppingListLocations,
                    ),
                    onPressed: () => Navigator.of(context)
                        .pop(_ShoppinglistAction.locations),
                  ),
                  if (!isDefault)
                    ActionChip(
                      avatar: const Icon(Icons.delete_rounded),
                      label: Text(AppLocalizations.of(context)!.delete),
                      onPressed: () =>
                          Navigator.of(context).pop(_ShoppinglistAction.delete),
                    ),
                ],
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
    if (action == null || !context.mounted) return;
    switch (action) {
      case _ShoppinglistAction.rename:
        final res = await showDialog<String>(
          context: context,
          builder: (BuildContext context) {
            return TextDialog(
              title: AppLocalizations.of(context)!.shoppingListEdit,
              doneText: AppLocalizations.of(context)!.rename,
              hintText: AppLocalizations.of(context)!.name,
              initialText: shoppingList.name,
              isInputValid: (s) =>
                  s.trim().isNotEmpty && s != shoppingList.name,
            );
          },
        );

        if (res != null &&
            !await cubit.updateShoppingList(shoppingList.copyWith(name: res))) {
          _showFailed(context);
        }
        break;
      case _ShoppinglistAction.symbol:
        final icon =
            await showSymbolPicker(context, selected: shoppingList.icon);
        if (icon != null &&
            !await cubit
                .updateShoppingList(shoppingList.copyWith(icon: icon))) {
          _showFailed(context);
        }
        break;
      case _ShoppinglistAction.locations:
        await Navigator.of(context).push(MaterialPageRoute(
          builder: (context) => BlocProvider.value(
            value: cubit,
            child: HouseholdSettingsShoppinglistLocationsPage(
              shoppingListId: shoppingList.id!,
            ),
          ),
        ));
        break;
      case _ShoppinglistAction.delete:
        if (await confirmDeleteShoppingList(context, shoppingList) &&
            !await cubit.deleteShoppingList(shoppingList)) {
          _showFailed(context);
        }
        break;
    }
  }

  // Saves fail silently otherwise (e.g. a dropped connection).
  static void _showFailed(BuildContext context) {
    if (!context.mounted) return;
    showSnackbar(
      context: context,
      content: Text(AppLocalizations.of(context)!.error),
    );
  }
}
