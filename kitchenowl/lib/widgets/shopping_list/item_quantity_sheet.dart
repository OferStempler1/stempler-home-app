import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/helpers/category_color.dart';
import 'package:kitchenowl/helpers/default_units.dart';
import 'package:kitchenowl/models/category.dart';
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

  /// Null for an item not saved yet, which has no page.
  final VoidCallback? onOpenFullEditor;
  final List<Category> categories;

  /// Creates a category by name and returns it, or null on failure.
  final Future<Category?> Function(String name)? onCreateCategory;

  const ItemQuantitySheet({
    super.key,
    required this.item,
    this.onOpenFullEditor,
    this.categories = const [],
    this.onCreateCategory,
  });

  @override
  State<ItemQuantitySheet> createState() => _ItemQuantitySheetState();
}

class _ItemQuantitySheetState extends State<ItemQuantitySheet> {
  late final TextEditingController quantity, unit, note;
  late bool important, unavailable;
  // What saving untouched fields would write: means "no change".
  late final String _initial;
  late Category? category = widget.item.category;
  late final List<Category> _categories = List.of(widget.categories);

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
    Navigator.of(context).pop((
      description: result == _initial ? widget.item.description : result,
      category: category,
    ));
  }

  Widget _categoryChip(BuildContext context, Category c) {
    final selected = category?.id == c.id;
    final accent = categoryColor(context, c, _categories);

    return ChoiceChip(
      label: Text(c.name, style: TextStyle(color: accent)),
      selected: selected,
      checkmarkColor: accent,
      color: WidgetStatePropertyAll(categoryTint(context, c, _categories)),
      side: BorderSide(
        color: selected ? accent : Colors.transparent,
        width: 2,
      ),
      onSelected: (_) => setState(() => category = c),
    );
  }

  Future<void> _createCategory() async {
    final name = (await showDialog<String>(
      context: context,
      builder: (context) => TextDialog(
        title: AppLocalizations.of(context)!.addCategory,
        doneText: AppLocalizations.of(context)!.add,
        hintText: AppLocalizations.of(context)!.name,
        isInputValid: (s) => s.trim().isNotEmpty,
      ),
    ))
        ?.trim();
    if (name == null) return;
    final created = await widget.onCreateCategory!(name);
    if (created == null || !mounted) return;
    setState(() {
      _categories.add(created);
      category = created;
    });
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    // Scrolls: with the keyboard up the categories and flags do not fit.
    return SingleChildScrollView(
      child: Padding(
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
            const SizedBox(height: 12),
            Text(
              loc.category,
              style: Theme.of(context).textTheme.labelLarge!.copyWith(
                    // Stands out while the item has no category yet.
                    color: category == null
                        ? Theme.of(context).colorScheme.primary
                        : null,
                  ),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ChoiceChip(
                  label: Text(loc.uncategorized),
                  selected: category == null,
                  onSelected: (_) => setState(() => category = null),
                ),
                for (final c in _categories) _categoryChip(context, c),
                if (widget.onCreateCategory != null)
                  ActionChip(
                    avatar: const Icon(Icons.add_rounded),
                    label: Text(loc.addCategory),
                    onPressed: _createCategory,
                  ),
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
            if (widget.onOpenFullEditor != null)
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
      ),
    );
  }
}
