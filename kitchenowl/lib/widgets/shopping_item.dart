import 'package:collection/collection.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/cubits/shoppinglist_cubit.dart';
import 'package:kitchenowl/helpers/build_context_extension.dart';
import 'package:kitchenowl/helpers/category_color.dart';
import 'package:kitchenowl/helpers/default_units.dart';
import 'package:kitchenowl/helpers/quantity_description.dart';
import 'package:kitchenowl/item_icons.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/widgets/selectable_button_list_tile.dart';

/// Items added a moment ago, marked on the list; the newest is scrolled to.
class JustAdded extends InheritedWidget {
  final Set<String> names;
  final String? scrollTo;
  final VoidCallback onScrolled;

  const JustAdded({
    super.key,
    required this.names,
    required this.scrollTo,
    required this.onScrolled,
    required super.child,
  });

  static JustAdded? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<JustAdded>();

  @override
  bool updateShouldNotify(JustAdded old) =>
      !const SetEquality().equals(names, old.names) || scrollTo != old.scrollTo;
}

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
    final isRaised =
        raised ?? item is ShoppinglistItem || item is RecipeItem && selected;
    // Active rows are tinted by category; bought (struck) rows stay quiet.
    // Recipe ingredients stay plain: no category colour or name.
    final tinted = isRaised && !struckThrough && item is! RecipeItem;
    final category = item.category;
    final scheme = Theme.of(context).colorScheme;
    // Colours follow the household's category order; outside the list page
    // there is no cubit and they fall back to the category id.
    final listCubit = context.readOrNull<ShoppinglistCubit>();
    final categories = listCubit?.state.categories ?? const [];
    // Last editor from the server, else whoever added it if still a member.
    final listItem = item is ShoppinglistItem ? item as ShoppinglistItem : null;
    final author = listItem == null
        ? null
        : listItem.updatedBy ??
            listCubit?.household.member
                ?.firstWhereOrNull((m) => m.id == listItem.createdById);
    final just = item is ShoppinglistItem ? JustAdded.of(context) : null;
    final fresh = just?.names.contains(item.name) ?? false;
    if (just != null && just.scrollTo == item.name) {
      // shortcut: only rows already built (on screen or near) are scrolled
      // to; a far one in a long list is not, then only the card shows it.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        just.onScrolled();
        Scrollable.ensureVisible(
          context,
          alignment: 0.5,
          duration: const Duration(milliseconds: 300),
        );
      });
    }
    final trailing = author == null
        ? extraOption
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              UserCircleAvatar(user: author, radius: 11),
              if (extraOption != null) ...[
                const SizedBox(width: 12),
                extraOption!,
              ],
            ],
          );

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
            background: fresh
                ? (Theme.of(context).brightness == Brightness.dark
                    ? Colors.amber.shade900.withAlpha(110)
                    : Colors.amber.shade100)
                : !tinted
                    ? null
                    : category != null
                        ? categoryTint(context, category, categories)
                        : scheme.surface,
            accent: tinted && category != null
                ? categoryColor(context, category, categories)
                : null,
            // On-the-list rows in search get a primary outline; rows with
            // no category a hairline instead of a tint.
            border: fresh
                ? BorderSide(color: Colors.amber.shade600, width: 2)
                : selected
                    ? BorderSide(color: scheme.primary, width: 2)
                    : tinted && category == null
                        ? BorderSide(color: scheme.outlineVariant)
                        : null,
            titleDecoration: titleDecoration,
            selected: selected,
            icon: ItemIcons.get(item),
            listStyle: listStyle,
            raised: isRaised,
            description: tinted && category != null
                ? [category.name, description]
                    .where((s) => s.isNotEmpty)
                    .join(' · ')
                : description,
            onPressed: onPressed != null ? () => onPressed!(item) : null,
            onLongPressed:
                onLongPressed != null ? () => onLongPressed!(item) : null,
            extraOption: trailing,
          );
  }
}
