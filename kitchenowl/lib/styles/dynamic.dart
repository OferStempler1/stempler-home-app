enum GridSize {
  small,
  normal,
  large,
}

/// How suggestions show while adding items: a fixed row of chips with the
/// list still in view, or a fixed panel that floats over the list.
enum AddItemStyle {
  chips,
  panel,
}

/// What a suggestion shows of its category: nothing, its colour, or its
/// colour and name. An item of no known category is marked either way.
enum SuggestionCategoryStyle {
  none,
  color,
  colorAndName,
}

enum ListStyle {
  minimalist,
  cards,
}

class DynamicStyling {
  static int itemCrossAxisCount(double availableSpace, GridSize? sizing) =>
      (availableSpace ~/ 115).clamp(1, 9) - ((sizing?.index ?? 1) - 1);
}

class ShoppingListStyle {
  final bool advancedItemView;
  final bool isList;
  final bool? allRaised;
  final GridSize gridSize;
  final ListStyle listStyle;
  final bool struckThrough;

  const ShoppingListStyle({
    this.advancedItemView = false,
    this.isList = false,
    this.allRaised,
    this.gridSize = GridSize.normal,
    this.listStyle = ListStyle.cards,
    this.struckThrough = false,
  });
}
