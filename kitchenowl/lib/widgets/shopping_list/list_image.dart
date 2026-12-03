import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/models/shoppinglist.dart';
import 'package:kitchenowl/widgets/image_provider.dart';
import 'package:kitchenowl/widgets/symbol_picker.dart';

/// The list's photo, else its symbol; nothing when it has neither.
class ListImage extends StatelessWidget {
  final ShoppingList list;
  final double size;

  const ListImage(this.list, {super.key, this.size = 40});

  static bool has(ShoppingList list) =>
      (list.photo?.isNotEmpty ?? false) || list.icon != null;

  @override
  Widget build(BuildContext context) {
    if (list.photo?.isNotEmpty ?? false) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(size / 4),
        child: Image(
          image: getImageProvider(context, list.photo!),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stack) =>
              SizedBox.square(dimension: size),
        ),
      );
    }
    if (list.icon != null) return SymbolImage(list.icon!, size: size);

    return const SizedBox.shrink();
  }
}
