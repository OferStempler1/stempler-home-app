import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kitchenowl/cubits/household_cubit.dart';
import 'package:kitchenowl/cubits/shoppinglist_cubit.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/widgets/shopping_list/quantity_stepper.dart';
import 'package:kitchenowl/enums/update_enum.dart';
import 'package:kitchenowl/helpers/build_context_extension.dart';
import 'package:kitchenowl/helpers/category_color.dart';
import 'package:kitchenowl/helpers/default_units.dart';
import 'package:kitchenowl/helpers/url_launcher.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/category.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/shoppinglist.dart';
import 'package:kitchenowl/models/update_value.dart';
import 'package:kitchenowl/pages/item_page.dart';
import 'package:kitchenowl/services/transaction_handler.dart';
import 'package:kitchenowl/services/transactions/item.dart';
import 'package:kitchenowl/services/transactions/shoppinglist.dart';
import 'package:kitchenowl/services/api/api_service.dart';
import 'package:collection/collection.dart';
import 'package:kitchenowl/widgets/selectable_button_list_tile.dart';
import 'package:kitchenowl/widgets/shopping_item.dart';
import 'package:kitchenowl/widgets/shopping_list/item_quantity_sheet.dart';

/// A Sliver Grid or List depending on the shopping list style
class SliverItemGridList<T extends Item> extends StatelessWidget {
  final void Function()? onRefresh;
  final Nullable<void Function(T)>? onPressed;
  final Nullable<void Function(T)>? onLongPressed;
  final List<T> items;
  final List<Category>? categories; // forwarded to item page on long press
  final ShoppingList? shoppingList; // forwarded to item page on long press
  final bool Function(T)? selected;
  final bool isLoading;
  final Widget Function(T)? extraOption;
  final ShoppingListStyle shoppingListStyle;
  final EdgeInsetsGeometry padding;

  /// Search results: items not yet on the list get an add button, and typed
  /// text that is no saved item (no id) gets a "new item" row.
  final bool isSearch;

  const SliverItemGridList({
    super.key,
    this.onRefresh,
    this.onPressed,
    this.onLongPressed,
    this.items = const [],
    this.categories,
    this.shoppingList,
    this.selected,
    this.isLoading = false,
    this.extraOption,
    this.shoppingListStyle = const ShoppingListStyle(),
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
    this.isSearch = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!isLoading && items.isEmpty) {
      return const SliverToBoxAdapter(child: SizedBox(height: 0));
    }

    final delegate = SliverChildBuilderDelegate(
      childCount: items.length + (isLoading ? 1 : 0),
      (context, i) => i >= items.length
          ? ShimmerShoppingItemWidget(
              key: ValueKey(i),
              gridStyle: !shoppingListStyle.isList,
            )
          : _buildItem(context, items[i]),
    );

    return SliverPadding(
      padding: padding,
      sliver: !shoppingListStyle.isList
          ? SliverLayoutBuilder(
              builder: (context, constraints) => SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: DynamicStyling.itemCrossAxisCount(
                    constraints.crossAxisExtent,
                    shoppingListStyle.gridSize,
                  ),
                  childAspectRatio: 1,
                ),
                delegate: delegate,
              ),
            )
          : SliverList(delegate: delegate),
    );
  }

  Widget _buildItem(BuildContext context, T item) {
    final cubit = context.readOrNull<ShoppinglistCubit>();
    final household = context.readOrNull<HouseholdCubit>()?.state.household;
    // Rows on the list: tap opens the amount sheet, swipes buy or delete.
    final onList = item is ShoppinglistItem &&
        shoppingList != null &&
        cubit != null &&
        household != null &&
        shoppingListStyle.isList;
    // By name: a row added a moment ago keeps its stepper when its id arrives.
    final key = ValueKey('item-${item.name}');
    final add = isSearch && !onList && item is! ShoppinglistItem
        ? (onPressed ?? Nullable((item) => openMenu(context, item))).value
        : null;
    if (add != null && item.id == null) return _newItemRow(context, item, add);
    // In a search, the name opens the amount sheet; only "+" adds.
    void Function(T)? addWithSheet = add == null
        ? null
        : (item) => _openQuantitySheet(context, _withDescription(item),
            addWith: (d) => add(_withDescription(item, d) as T));

    final tile = ShoppingItemWidget<T>(
      key: onList ? null : ObjectKey(item),
      item: item,
      selected: selected?.call(item) ?? false,
      gridStyle: !shoppingListStyle.isList,
      listStyle: shoppingListStyle.listStyle,
      // On a list a tap does nothing (no edits by accident while scrolling);
      // long press opens the item page.
      onPressed: onList
          ? null
          : addWithSheet ??
              (onPressed ?? Nullable((item) => openMenu(context, item))).value,
      raised: add != null ? true : shoppingListStyle.allRaised,
      struckThrough: shoppingListStyle.struckThrough,
      // The item page, or first a choice when the note is a link.
      onLongPressed: onList
          ? (item) => openMenu(context, item)
          : (onLongPressed ?? Nullable((item) => openMenu(context, item)))
              .value,
      extraOption: onList
          ? QuantityStepper(
              description: item.description,
              defaultUnit: guessUnit(item),
              onSave: (d) =>
                  _saveDescription(context, cubit, household, item, d),
              // In a search, "−" at 1 undoes the add.
              onRemove: isSearch ? () => _delete(context, cubit, item) : null,
            )
          : add != null
              ? _addButton(context, () => add(item))
              : extraOption?.call(item),
    );
    if (!onList) return tile;

    Widget swipeBackground(Color color, IconData icon, bool atStart) =>
        Container(
          alignment: atStart
              ? AlignmentDirectional.centerStart
              : AlignmentDirectional.centerEnd,
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 24),
          margin: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: Colors.white),
        );

    return Dismissible(
      key: key,
      // start-to-end (a right-to-left swipe in Hebrew) is bought.
      background: swipeBackground(Colors.green, Icons.check_rounded, true),
      secondaryBackground:
          swipeBackground(Colors.red, Icons.delete_rounded, false),
      onDismissed: (direction) {
        if (direction == DismissDirection.startToEnd) {
          cubit.remove(item);
          return;
        }
        cubit.delete(item);
      },
      child: tile,
    );
  }

  Widget _newItemRow(BuildContext context, T item, void Function(T) add) {
    final colors = newItemColors(context);

    // Same + as saved items: one tap creates and adds it with the typed
    // amount, then the row turns into the stepper.
    return SelectableButtonListTile(
      title: AppLocalizations.of(context)!.itemAddNew(item.name),
      icon: Icons.fiber_new_rounded,
      selected: false,
      background: colors.background,
      accent: colors.accent,
      listStyle: shoppingListStyle.listStyle,
      description: item is ItemWithDescription ? item.description : null,
      onPressed: () => _openQuantitySheet(context, _withDescription(item),
          addWith: (d) => add(_withDescription(item, d) as T)),
      extraOption: _addButton(context, () => add(item)),
    );
  }

  // A big, filled + so small fingers find it.
  Widget _addButton(BuildContext context, VoidCallback onPressed) =>
      IconButton.filledTonal(
        icon: const Icon(Icons.add_rounded, size: 28),
        tooltip: AppLocalizations.of(context)!.add,
        style: IconButton.styleFrom(minimumSize: const Size(52, 52)),
        onPressed: onPressed,
      );

  Future<void> _saveDescription(
    BuildContext context,
    ShoppinglistCubit? cubit,
    Household household,
    ShoppinglistItem item,
    String description,
  ) async {
    if (description == item.description) return;
    final listed = await _listed(context, cubit, item);
    if (listed == null) return;
    item = listed;
    cubit?.addLocally(item.copyWith(description: description));
    await TransactionHandler.getInstance()
        .runTransaction(TransactionShoppingListUpdateItem(
      household: household,
      shoppinglist: shoppingList!,
      item: item,
      description: description,
    ));
    onRefresh?.call();
  }

  /// [item] with its server id: one created by "+" a moment ago has none
  /// until the list reloads.
  Future<ShoppinglistItem?> _listed(
    BuildContext context,
    ShoppinglistCubit? cubit,
    ShoppinglistItem item,
  ) async {
    if (item.id != null) return item;
    ShoppinglistItem? find() => cubit?.state.selectedShoppinglist?.items
        .firstWhereOrNull((e) => e.id != null && e.name == item.name);
    // The add may still be on its way (slow network): a few short waits.
    for (var i = 0; i < 3 && find() == null; i++) {
      await Future<void>.delayed(const Duration(seconds: 1));
      await cubit?.refresh();
    }
    final found = find();
    if (found == null && context.mounted) {
      showSnackbar(
        context: context,
        content: Text(AppLocalizations.of(context)!.itemNotSavedYet),
      );
    }
    return found;
  }

  Future<void> _delete(
    BuildContext context,
    ShoppinglistCubit cubit,
    ShoppinglistItem item,
  ) async {
    final listed = await _listed(context, cubit, item);
    if (listed != null) await cubit.delete(listed);
  }

  static ItemWithDescription _withDescription(Item item, [String? d]) =>
      ItemWithDescription.fromItem(
        item: item,
        description: d ?? (item is ItemWithDescription ? item.description : ''),
      );

  Future<void> openMenu(BuildContext context, Item item) async {
    final url =
        item is ItemWithDescription ? extractSingleUrl(item.description) : null;
    if (url == null) return _openItemPage(context, item);

    await showKitchenOwlBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useRootNavigator: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(AppLocalizations.of(ctx)!.edit),
              onTap: () {
                Navigator.of(ctx).pop();
                _openItemPage(context, item);
              },
            ),
            ListTile(
              leading: const Icon(Icons.open_in_new_rounded),
              title: Text(AppLocalizations.of(ctx)!.openUrl),
              onTap: () {
                Navigator.of(ctx).pop();
                openUrl(context, url);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  /// The amount, unit and note sheet. With [addWith] the item is not on the
  /// list yet and saving adds it with that description.
  Future<void> _openQuantitySheet(
    BuildContext context,
    ItemWithDescription item, {
    void Function(String description)? addWith,
  }) async {
    final household = context.readOrNull<HouseholdCubit>()?.state.household;
    final cubit = context.readOrNull<ShoppinglistCubit>();
    final result = await showKitchenOwlBottomSheet<
        ({String description, Category? category})>(
      context: context,
      showDragHandle: true,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ItemQuantitySheet(
          item: item,
          categories: categories ?? const [],
          onCreateCategory: household == null
              ? null
              : (name) async {
                  final api = ApiService.getInstance();
                  if (!await api.addCategory(
                    household,
                    Category(name: name),
                  )) {
                    return null;
                  }

                  return (await api.getCategories(household))
                      ?.lastWhereOrNull((c) => c.name == name);
                },
          onOpenFullEditor: item.id == null
              ? null
              : () {
                  Navigator.of(ctx).pop();
                  _openItemPage(context, item);
                },
        ),
      ),
    );
    if (result == null || household == null) return;
    // The description belongs to this list entry; the category to the item
    // itself, everywhere it appears, so it goes through the item update.
    var target = item;
    if (addWith != null) {
      addWith(result.description);
      // A new item gets its id from the add; the category needs it.
      if (item.id == null && result.category?.id != item.category?.id) {
        target = await _listed(
                context, cubit, ShoppinglistItem.fromItem(item: item)) ??
            item;
      }
    } else if (item is ShoppinglistItem) {
      await _saveDescription(
          context, cubit, household, item, result.description);
    }
    if (target.id != null && result.category?.id != item.category?.id) {
      await TransactionHandler.getInstance().runTransaction(
        TransactionItemUpdate(
          item: target.copyWith(category: Nullable(result.category)),
        ),
      );
      onRefresh?.call();
    }
  }

  Future<void> _openItemPage(BuildContext context, Item item) async {
    final res = await Navigator.of(context, rootNavigator: true)
        .push<UpdateValue<Item>>(
      MaterialPageRoute(builder: (ctx) {
        Widget page = ItemPage(
          item: item,
          shoppingList: shoppingList,
          categories: categories ?? const [],
          advancedView: shoppingListStyle.advancedItemView,
        );
        final householdCubit = context.readOrNull<HouseholdCubit>();
        if (householdCubit != null)
          page = BlocProvider.value(
            value: householdCubit,
            child: page,
          );

        return page;
      }),
    );
    if (onRefresh != null &&
        res != null &&
        (res.state == UpdateEnum.deleted || res.state == UpdateEnum.updated)) {
      onRefresh!();
    }
  }
}
