import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/models/category.dart';

// 12 hues whose pale tints stay apart (checked as CIELAB distance); the
// near pairs (purple/deep purple, cyan/teal, red/deep orange) are never
// neighbours. Yellow is kept for the "new item" row.
const _palette = [
  Colors.green,
  Colors.blue,
  Colors.orange,
  Colors.purple,
  Colors.teal,
  Colors.pink,
  Colors.indigo,
  Colors.brown,
  Colors.cyan,
  Colors.red,
  Colors.deepPurple,
  Colors.deepOrange,
];

/// The category's hue: by its position in the household's [categories]
/// (the server's order), so the first 12 never share one and every phone
/// agrees. Colours shift when categories are added, removed or reordered.
MaterialColor _hue(Category category, List<Category> categories) {
  final i = categories.indexWhere((c) => c.id == category.id);

  return _palette[(i >= 0 ? i : category.id ?? 0) % _palette.length];
}

/// Text and icon colour for a category: dark in light theme, light in dark.
Color categoryColor(
  BuildContext context,
  Category category,
  List<Category> categories,
) {
  final color = _hue(category, categories);

  return Theme.of(context).brightness == Brightness.dark
      ? color.shade200
      : color.shade800;
}

/// The row background for a category: a pastel in light theme, a dark wash
/// in dark theme, so the text keeps its contrast.
Color categoryTint(
  BuildContext context,
  Category category,
  List<Category> categories,
) {
  final color = _hue(category, categories);
  final surface = Theme.of(context).colorScheme.surface;

  return Theme.of(context).brightness == Brightness.dark
      ? Color.alphaBlend(color.shade700.withAlpha(100), surface)
      : Color.alphaBlend(color.shade200.withAlpha(180), surface);
}

/// Background and accent of the "add as a new item" row: yellow, a hue no
/// category or the app's primary colour uses.
({Color background, Color accent}) newItemColors(BuildContext context) {
  final surface = Theme.of(context).colorScheme.surface;

  return Theme.of(context).brightness == Brightness.dark
      ? (
          background:
              Color.alphaBlend(Colors.yellow.shade700.withAlpha(100), surface),
          accent: Colors.yellow.shade200,
        )
      : (
          background:
              Color.alphaBlend(Colors.yellow.shade200.withAlpha(180), surface),
          accent: Colors.yellow.shade900,
        );
}
