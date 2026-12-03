import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/helpers/default_units.dart';
import 'package:kitchenowl/helpers/quantity_description.dart';
import 'package:kitchenowl/helpers/text_direction.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/item.dart';

/// Quick quantity / unit / note editor for a shopping list item.
/// Pops with the new description, or null when cancelled.
class ItemQuantitySheet extends StatefulWidget {
  // shortcut: Hebrew units for this family's fork, localize if shared.
  static const units = ['יח׳', 'ק״ג', 'גרם', 'ליטר', 'מ״ל', 'חבילה'];

  final ItemWithDescription item;
  final VoidCallback onOpenFullEditor;

  const ItemQuantitySheet({
    super.key,
    required this.item,
    required this.onOpenFullEditor,
  });

  @override
  State<ItemQuantitySheet> createState() => _ItemQuantitySheetState();
}

class _ItemQuantitySheetState extends State<ItemQuantitySheet> {
  late final TextEditingController quantity, unit, note;
  late bool important, unavailable;
  // What saving untouched fields would write: means "no change".
  late final String _initial;

  @override
  void initState() {
    super.initState();
    final flags = parseFlags(widget.item.description);
    important = flags.important;
    unavailable = flags.unavailable;
    final parsed = shownQuantity(flags.text, guessUnit(widget.item));
    quantity = TextEditingController(text: parsed.quantity);
    unit = TextEditingController(text: parsed.unit);
    note = TextEditingController(text: parsed.note);
    _initial = _result();
  }

  @override
  void dispose() {
    quantity.dispose();
    unit.dispose();
    note.dispose();
    super.dispose();
  }

  void _step(int delta) => quantity.text = stepQuantity(quantity.text, delta);

  String _result() => withFlags(
        formatQuantity(quantity.text, unit.text, note.text),
        important: important,
        unavailable: unavailable,
      );

  void _save() {
    final result = _result();
    Navigator.of(context)
        .pop(result == _initial ? widget.item.description : result);
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.item.name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              TextButton(onPressed: _save, child: Text(loc.save)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: quantity,
                  autofocus: true,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: loc.itemQuantity),
                  onSubmitted: (_) => _save(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ValueListenableBuilder(
                  valueListenable: unit,
                  builder: (context, value, _) => TextField(
                    controller: unit,
                    textDirection: textDirectionOf(value.text),
                    decoration: InputDecoration(labelText: loc.itemUnit),
                  ),
                ),
              ),
              IconButton.outlined(
                onPressed: () => _step(-1),
                icon: const Icon(Icons.remove),
              ),
              IconButton.filled(
                onPressed: () => _step(1),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final u in ItemQuantitySheet.units)
                ActionChip(label: Text(u), onPressed: () => unit.text = u),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              FilterChip(
                avatar: const Text('❗'),
                label: Text(loc.itemImportant),
                selected: important,
                onSelected: (v) => setState(() => important = v),
              ),
              FilterChip(
                avatar: const Text('🚫'),
                label: Text(loc.itemUnavailable),
                selected: unavailable,
                onSelected: (v) => setState(() => unavailable = v),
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
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: widget.onOpenFullEditor,
              icon: const Icon(Icons.edit_outlined),
              label: Text(loc.edit),
            ),
          ),
        ],
      ),
    );
  }
}
