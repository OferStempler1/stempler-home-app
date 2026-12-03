import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/models/shoppinglist.dart';

// The server's list palette (GET /list-colors.json), a different family from
// the pastel item categories. shortcut: bundled, not fetched; refetch if the
// server's palette starts to change.
const listPalette = {
  'terracotta': Color(0xFFB5543A),
  'olive': Color(0xFF6B7A2A),
  'mustard': Color(0xFFC99A1E),
  'plum': Color(0xFF7B3F6E),
  'slate': Color(0xFF4A5D73),
  'sage': Color(0xFF7A9A82),
  'coral': Color(0xFFE07A5F),
  'navy': Color(0xFF22356F),
  'sand': Color(0xFFB89A6A),
  'wine': Color(0xFF8E2C3E),
};

/// Hebrew colour names, for screen readers.
const listColorNames = {
  'terracotta': 'טרקוטה',
  'olive': 'זית',
  'mustard': 'חרדל',
  'plum': 'שזיף',
  'slate': 'צפחה',
  'sage': 'מרווה',
  'coral': 'אלמוג',
  'navy': 'כחול כהה',
  'sand': 'חול',
  'wine': 'יין',
};

/// The list's colour: its own, else (servers before list colours) one
/// picked from its id so every phone shows the same colour.
Color listColor(ShoppingList list) {
  final c = list.color;
  if (c != null) {
    if (listPalette[c] != null) return listPalette[c]!;
    final hex = int.tryParse(c.replaceFirst('#', ''), radix: 16);
    if (c.startsWith('#') && c.length == 7 && hex != null) {
      return Color(0xFF000000 | hex);
    }
  }
  final colors = listPalette.values.toList();

  return colors[(list.id ?? 0) % colors.length];
}

/// A soft wash of the list colour for cards and the list header.
Color listTint(BuildContext context, ShoppingList list) => Color.alphaBlend(
      listColor(list).withAlpha(
        Theme.of(context).brightness == Brightness.dark ? 90 : 45,
      ),
      Theme.of(context).colorScheme.surface,
    );

/// Text and icon colour in the list colour, readable on [listTint].
Color listAccent(BuildContext context, ShoppingList list) {
  final c = listColor(list);

  return Theme.of(context).brightness == Brightness.dark
      ? Color.lerp(c, Colors.white, 0.55)!
      : c;
}
