import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/helpers/category_color.dart';
import 'package:kitchenowl/helpers/default_units.dart';
import 'package:kitchenowl/helpers/quantity_description.dart';
import 'package:kitchenowl/item_icons.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/widgets/selectable_button_list_tile.dart';

class ShoppingItemWidget<T extends Item> extends StatelessWidget {
  final T item;
  final void Function(T)? onPressed;
  final void Function(T)? onLongPressed;
  final bool selected;
  final Widget? extraOption;

  /// Only applicable if gridStyle = false, raises the list items and makes them fully opaque.
  /// defaults to true for item is ShoppinglistItem || item is RecipeItem && selected
  final bool? raised;
  final bool gridStyle;
  final ListStyle listStyle;
  final bool struckThrough;

  const ShoppingItemWidget({
    super.key,
    required this.item,
    this.onPressed,
    this.onLongPressed,
    this.selected = false,
    this.gridStyle = true,
    this.listStyle = ListStyle.cards,
    this.raised,
    this.extraOption,
    this.struckThrough = false,
  });

  Widget _categoryTag(BuildContext context) {
    final color = categoryColor(context, item.category!);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: color.withAlpha(36),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        item.category!.name,
        maxLines: 1,
        style: Theme.of(context).textTheme.labelSmall!.copyWith(color: color),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final flags = parseFlags(item is ItemWithDescription
        ? (item as ItemWithDescription).description
        : '');
    // Items on a list always show an amount; the default is only displayed.
    final shown = shownQuantity(flags.text, guessUnit(item));
    final text = item is ShoppinglistItem
        ? formatQuantity(shown.quantity, shown.unit, shown.note)
        : flags.text;
    final title = flags.important ? '❗ ${item.name}' : item.name;
    final description = [
      if (flags.unavailable)
        '🚫 ${AppLocalizations.of(context)!.itemUnavailable}',
      text,
    ].where((s) => s.isNotEmpty).join(' · ');
    final titleDecoration = struckThrough ? TextDecoration.lineThrough : null;

    return gridStyle
        ? SelectableButtonCard(
            title: title,
            titleDecoration: titleDecoration,
            selected: selected,
            icon: ItemIcons.get(item),
            description: description,
            onPressed: onPressed != null ? () => onPressed!(item) : null,
            onLongPressed:
                onLongPressed != null ? () => onLongPressed!(item) : null,
            extraOption: extraOption,
          )
        : SelectableButtonListTile(
            title: title,
            tag: item.category == null ? null : _categoryTag(context),
            titleDecoration: titleDecoration,
            selected: selected,
            icon: ItemIcons.get(item),
            listStyle: listStyle,
            raised: raised ??
                item is ShoppinglistItem || item is RecipeItem && selected,
            description: description,
            onPressed: onPressed != null ? () => onPressed!(item) : null,
            onLongPressed:
                onLongPressed != null ? () => onLongPressed!(item) : null,
            extraOption: extraOption,
          );
  }
}
