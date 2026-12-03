import 'package:kitchenowl/helpers/quantity_description.dart';
import 'package:kitchenowl/helpers/recipe_to_list.dart';
import 'package:kitchenowl/helpers/text_direction.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:material_ui/material_ui.dart';

/// Amount, a unit from [listUnits] and the family's note for a list entry.
/// Flags and recipe lines in [description] are kept as they are; every edit
/// reports the whole new description to [onChanged].
// shortcut: the search's add sheet (ItemQuantitySheet) still has its own copy
// of these fields; merge them if both keep changing.
class ListAmountEditor extends StatefulWidget {
  final String description;
  final String defaultUnit;
  final ValueChanged<String> onChanged;

  const ListAmountEditor({
    super.key,
    required this.description,
    required this.defaultUnit,
    required this.onChanged,
  });

  @override
  State<ListAmountEditor> createState() => _ListAmountEditorState();
}

class _ListAmountEditorState extends State<ListAmountEditor> {
  late final ({String text, bool important, bool unavailable}) _flags =
      parseFlags(widget.description);
  late final _shown = shownQuantity(_flags.text, widget.defaultUnit);
  late final _split = splitRecipeNote(_shown.note);
  late final quantity = TextEditingController(text: _shown.quantity);
  late final note = TextEditingController(text: _split.note);
  late String unit = _shown.unit;

  @override
  void dispose() {
    quantity.dispose();
    note.dispose();
    super.dispose();
  }

  void _changed() => widget.onChanged(withFlags(
        formatQuantity(
          quantity.text.trim().isEmpty ? '1' : quantity.text,
          unit,
          [note.text.trim(), for (final r in _split.recipes) '$recipeMark$r']
              .where((s) => s.isNotEmpty)
              .join(', '),
        ),
        important: _flags.important,
        unavailable: _flags.unavailable,
      ));

  void _step(int delta) {
    quantity.text = stepQuantity(quantity.text, delta);
    _changed();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: quantity,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: loc.itemQuantity),
                onChanged: (_) => _changed(),
              ),
            ),
            IconButton.outlined(
              tooltip: '-1',
              onPressed: () => _step(-1),
              icon: const Icon(Icons.remove),
            ),
            IconButton.filled(
              tooltip: '+1',
              onPressed: () => _step(1),
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final u in listUnits)
              ChoiceChip(
                label: Text(u),
                selected: unit == u,
                onSelected: (_) {
                  setState(() => unit = u);
                  _changed();
                },
              ),
          ],
        ),
        const SizedBox(height: 8),
        ValueListenableBuilder(
          valueListenable: note,
          builder: (context, value, _) => TextField(
            controller: note,
            textDirection: textDirectionOf(value.text),
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: loc.itemNote),
            onChanged: (_) => _changed(),
          ),
        ),
      ],
    );
  }
}
