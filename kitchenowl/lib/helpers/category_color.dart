import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/models/category.dart';

const _palette = [
  Colors.green,
  Colors.blue,
  Colors.orange,
  Colors.purple,
  Colors.teal,
  Colors.pink,
  Colors.indigo,
  Colors.brown,
];

/// The same colour for a category on every phone, picked by its id; a
/// lighter shade in dark theme so it stays readable.
Color categoryColor(BuildContext context, Category category) {
  final color = _palette[(category.id ?? 0) % _palette.length];

  return Theme.of(context).brightness == Brightness.dark
      ? color.shade200
      : color.shade800;
}

/// Background and accent of the "add as a new item" row: yellow, a hue no
/// category or the app's primary colour uses.
({Color background, Color accent}) newItemColors(BuildContext context) {
  final surface = Theme.of(context).colorScheme.surface;

  return Theme.of(context).brightness == Brightness.dark
      ? (
          background:
              Color.alphaBlend(Colors.yellow.shade700.withAlpha(56), surface),
          accent: Colors.yellow.shade200,
        )
      : (
          background:
              Color.alphaBlend(Colors.yellow.shade200.withAlpha(170), surface),
          accent: Colors.yellow.shade900,
        );
}

/// A pale row background in the category's colour: a pastel in light theme,
/// a dark low-saturation wash in dark theme, so text keeps its contrast.
Color categoryTint(BuildContext context, Category category) {
  final color = _palette[(category.id ?? 0) % _palette.length];
  final surface = Theme.of(context).colorScheme.surface;

  return Theme.of(context).brightness == Brightness.dark
      ? Color.alphaBlend(color.shade700.withAlpha(56), surface)
      : Color.alphaBlend(color.shade100.withAlpha(140), surface);
}
