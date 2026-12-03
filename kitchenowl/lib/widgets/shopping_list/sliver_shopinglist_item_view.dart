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
  final Nullable<void Function(ItemWithDescription)>? onRecentPressed;
  final ShoppinglistSorting sorting;
  final bool isLoading;
  final ShoppingListStyle shoppingListStyle;

  const SliverShopinglistItemView({
    super.key,
    this.shoppingList,
    required this.categories,
    this.onRefresh,
    this.onRecentPressed,
    required this.sorting,
    required this.isLoading,
    this.shoppingListStyle = const ShoppingListStyle(),
  });

  @override
  Widget build(BuildContext context) {
    // First load: a spinner, not empty rows under an empty "bought" header.
    if (isLoading &&
        (shoppingList?.items.isEmpty ?? true) &&
        (shoppingList?.recentItems.isEmpty ?? true)) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    dynamic main;
    if (sorting != ShoppinglistSorting.category ||
        isLoading && (shoppingList?.items.isEmpty ?? false)) {
      main = SliverItemGridList<ShoppinglistItem>(
        items: shoppingList?.items ?? [],
        categories: categories,
        shoppingList: shoppingList,
        isLoading: isLoading,
        onRefresh: onRefresh,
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

        // No header: each row shows its category; a gap ends the group.
        grids.add(SliverItemGridList<ShoppinglistItem>(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 12),
          items: items,
          categories: categories,
          shoppingList: shoppingList,
          isLoading: isLoading,
          onRefresh: onRefresh,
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
