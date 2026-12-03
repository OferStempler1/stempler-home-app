import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/app.dart';
import 'package:kitchenowl/enums/shoppinglist_sorting.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/category.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/shoppinglist.dart';
import 'package:kitchenowl/widgets/home_page/sliver_category_item_grid_list.dart';

class SliverShopinglistItemView extends StatelessWidget {
  final ShoppingList? shoppingList;
  final List<Category> categories;
  final void Function()? onRefresh;
  final Nullable<void Function(ShoppinglistItem)>? onPressed;
  final Nullable<void Function(ItemWithDescription)>? onRecentPressed;
  final ShoppinglistSorting sorting;
  final bool isLoading;
  final List<ShoppinglistItem> selectedListItems;
  final ShoppingListStyle shoppingListStyle;

  const SliverShopinglistItemView({
    super.key,
    this.shoppingList,
    required this.categories,
    this.onRefresh,
    this.onPressed,
    this.onRecentPressed,
    required this.sorting,
    required this.isLoading,
    required this.selectedListItems,
    this.shoppingListStyle = const ShoppingListStyle(),
  });

  @override
  Widget build(BuildContext context) {
    dynamic main;
    if (sorting != ShoppinglistSorting.category ||
        isLoading && (shoppingList?.items.isEmpty ?? false)) {
      main = SliverItemGridList<ShoppinglistItem>(
        items: shoppingList?.items ?? [],
        categories: categories,
        shoppingList: shoppingList,
        selected: (item) =>
            App.settings.shoppingListTapToRemove &&
                !App.settings.shoppingListListView ||
            !App.settings.shoppingListTapToRemove &&
                App.settings.shoppingListListView ^
                    !selectedListItems.contains(item),
        isLoading: isLoading,
        onRefresh: onRefresh,
        onPressed: onPressed,
        shoppingListStyle: shoppingListStyle,
      );
    } else {
      List<Widget> grids = [];
      // add items from categories
      for (int i = 0; i < categories.length + 1; i++) {
        Category? category = i < categories.length ? categories[i] : null;
        final List<ShoppinglistItem> items =
            shoppingList?.items.where((e) => e.category == category).toList() ??
                [];
        if (items.isEmpty) continue;

        grids.add(SliverCategoryItemGridList<ShoppinglistItem>(
          name: category?.name ?? AppLocalizations.of(context)!.uncategorized,
          items: items,
          categories: categories,
          shoppingList: shoppingList,
          selected: (item) =>
              App.settings.shoppingListTapToRemove &&
                  !App.settings.shoppingListListView ||
              !App.settings.shoppingListTapToRemove &&
                  App.settings.shoppingListListView ^
                      !selectedListItems.contains(item),
          isLoading: isLoading,
          onRefresh: onRefresh,
          onPressed: onPressed,
          shoppingListStyle: shoppingListStyle,
        ));
      }
      main = grids;
    }
    final bought = shoppingList?.recentItems
            .take(App.settings.recentItemsCount)
            .toList() ??
        <ItemWithDescription>[];

    return SliverMainAxisGroup(slivers: [
      if (main is List) ...main,
      if (main is! List) main,
      if (bought.isNotEmpty || isLoading)
        // Bought items are the server's recent items: newest first, but
        // without the time they were bought, so no grouping by trip.
        SliverCategoryItemGridList<ItemWithDescription>(
          name: AppLocalizations.of(context)!.itemsBought(bought.length),
          items: bought,
          startCollapsed: true,
          onPressed: onRecentPressed,
          categories: categories,
          shoppingList: shoppingList,
          onRefresh: onRefresh,
          isLoading: isLoading,
          shoppingListStyle: ShoppingListStyle(
            listStyle: shoppingListStyle.listStyle,
            isList: shoppingListStyle.isList,
            gridSize: shoppingListStyle.gridSize,
            allRaised: shoppingListStyle.allRaised,
            advancedItemView: shoppingListStyle.advancedItemView,
            struckThrough: true,
          ),
          splitByCategories: App.settings.recentItemsCategorize &&
              !(sorting != ShoppinglistSorting.category ||
                  isLoading && (shoppingList?.items.isEmpty ?? false)),
        ),
    ]);
  }
}
