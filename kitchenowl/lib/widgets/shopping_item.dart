import 'dart:math';

import 'package:collection/collection.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/cubits/shoppinglist_cubit.dart';
import 'package:kitchenowl/helpers/build_context_extension.dart';
import 'package:kitchenowl/helpers/category_color.dart';
import 'package:kitchenowl/helpers/default_units.dart';
import 'package:kitchenowl/helpers/quantity_description.dart';
import 'package:kitchenowl/helpers/string_scaler.dart';
import 'package:kitchenowl/helpers/recipe_to_list.dart';
import 'package:kitchenowl/item_icons.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/user.dart';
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
        // Bought rows keep their own note; recipe lines belong to the list.
        : StringScaler.shown(splitRecipeNote(flags.text).note);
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

    if (listItem != null && !gridStyle) {
      // shown.note: text outside the unit list ("2 עגבניות גדולות") is kept.
      final own = splitRecipeNote(shown.note);
      return _ListCard(
        title: title,
        titleDecoration: titleDecoration,
        icon: selected ? Icons.check_rounded : ItemIcons.get(item),
        // The amount is in the stepper; here only the kind and own notes.
        description: [
          if (tinted && category != null) category.name,
          if (flags.unavailable)
            '🚫 ${AppLocalizations.of(context)!.itemUnavailable}',
          own.note,
        ].where((s) => s.isNotEmpty).join(' · '),
        recipes: own.recipes,
        author: author,
        background: fresh
            ? (Theme.of(context).brightness == Brightness.dark
                ? Colors.amber.shade900.withAlpha(110)
                : Colors.amber.shade100)
            : tinted
                ? category != null
                    ? categoryTint(context, category, categories)
                    : scheme.surface
                : null,
        accent: tinted && category != null
            ? categoryColor(context, category, categories)
            : null,
        border: fresh
            ? BorderSide(color: Colors.amber.shade600, width: 2)
            : selected
                ? BorderSide(color: scheme.primary, width: 2)
                : tinted && category == null
                    ? BorderSide(color: scheme.outlineVariant)
                    : null,
        dim: !isRaised,
        onPressed: onPressed != null ? () => onPressed!(item) : null,
        onLongPressed:
            onLongPressed != null ? () => onLongPressed!(item) : null,
        trailing: extraOption,
      );
    }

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

/// A list row: every card the same height. Icon, text and stepper are centred
/// on it; the name, kind and recipe lines are one line each, cut with "…",
/// and a cut line shows in full on hover. Long press opens the item.
class _ListCard extends StatelessWidget {
  final String title, description;
  final List<String> recipes;
  final TextDecoration? titleDecoration;
  final IconData? icon;
  final User? author;
  final Color? background, accent;
  final BorderSide? border;
  final bool dim;
  final VoidCallback? onPressed, onLongPressed;
  final Widget? trailing;

  const _ListCard({
    required this.title,
    required this.description,
    required this.recipes,
    this.titleDecoration,
    this.icon,
    this.author,
    this.background,
    this.accent,
    this.border,
    this.dim = false,
    this.onPressed,
    this.onLongPressed,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme.bodyMedium!.color!;
    final soft = accent ?? text.withAlpha(dim ? 85 : 170);
    // Fits the stepper (two 48dp targets and the amount); grows with the
    // phone's text size so nothing is cut at large text.
    final height = max(120.0, MediaQuery.textScalerOf(context).scale(84) + 36);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      elevation: dim || background != null ? 0 : null,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: border ?? BorderSide.none,
      ),
      color: background,
      child: InkWell(
        onTap: onPressed,
        onLongPress: onLongPressed,
        child: SizedBox(
          height: height,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 14, end: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 28,
                  child: icon == null ? null : Icon(icon, color: soft),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: _OneLine(
                              title,
                              style: theme.textTheme.bodyMedium!.copyWith(
                                fontSize: 24,
                                fontWeight: FontWeight.w600,
                                height: 1.2,
                                decoration: titleDecoration,
                                color: accent != null
                                    ? theme.colorScheme.onSurface
                                    : text.withAlpha(dim ? 85 : 170),
                              ),
                            ),
                          ),
                          if (author != null) ...[
                            const SizedBox(width: 8),
                            UserCircleAvatar(user: author!, radius: 11),
                          ],
                        ],
                      ),
                      if (description.isNotEmpty)
                        _OneLine(
                          description,
                          style: theme.textTheme.bodySmall!
                              .copyWith(fontSize: 17, color: soft),
                        ),
                      if (recipes.isNotEmpty)
                        Row(
                          children: [
                            Icon(Icons.restaurant_rounded,
                                size: 16, color: soft),
                            const SizedBox(width: 4),
                            Flexible(
                              child: _OneLine(
                                recipes.join(' · '),
                                // Hover names the recipes, which may be long.
                                hover: recipes.map(recipeTitle).join('\n'),
                                style: theme.textTheme.bodySmall!.copyWith(
                                    fontSize: 15,
                                    color: theme.colorScheme.onSurfaceVariant),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 8),
                  trailing!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One line cut with "…"; when it is cut, hovering shows [hover] (default:
/// the whole text).
class _OneLine extends StatelessWidget {
  final String text;
  final String? hover;
  final TextStyle style;

  const _OneLine(this.text, {required this.style, this.hover});

  @override
  Widget build(BuildContext context) {
    final line = Text(text,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: style);

    return LayoutBuilder(builder: (context, box) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        maxLines: 1,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: box.maxWidth);
      final cut = painter.didExceedMaxLines;
      painter.dispose();

      // Hover only: a long press belongs to the card (it opens the item).
      return cut
          ? Tooltip(
              message: hover ?? text,
              triggerMode: TooltipTriggerMode.manual,
              child: line,
            )
          : line;
    });
  }
}
