import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/helpers/list_color.dart';
import 'package:kitchenowl/helpers/text_direction.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/shoppinglist.dart';
import 'package:kitchenowl/services/api/api_service.dart';
import 'package:kitchenowl/widgets/shopping_list/list_image.dart';
import 'package:kitchenowl/widgets/symbol_picker.dart';

/// Opens the list editor: name, colour and picture (a symbol or a photo).
/// Returns the edited list, or null when nothing is to be saved.
Future<ShoppingList?> showListEditSheet(
  BuildContext context,
  ShoppingList list,
) =>
    showModalBottomSheet<ShoppingList>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (context) => ListEditSheet(list: list),
    );

class ListEditSheet extends StatefulWidget {
  final ShoppingList list;

  const ListEditSheet({super.key, required this.list});

  @override
  State<ListEditSheet> createState() => _ListEditSheetState();
}

class _ListEditSheetState extends State<ListEditSheet> {
  late final TextEditingController name =
      TextEditingController(text: widget.list.name);
  late ShoppingList draft = widget.list;
  bool uploading = false;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> _pickSymbol() async {
    final slug = await showSymbolPicker(context, selected: draft.icon);
    if (slug == null || !mounted) return;
    // A symbol replaces a photo; "" clears the photo on the server.
    setState(() => draft = draft.copyWith(
          icon: slug,
          photo: (draft.photo?.isNotEmpty ?? false) ? '' : null,
        ));
  }

  Future<void> _pickPhoto() async {
    final file = await selectFile(
      context: context,
      title: AppLocalizations.of(context)!.photo,
    );
    if (file == null || file.isEmpty || !mounted) return;
    setState(() => uploading = true);
    final filename = await ApiService.getInstance().uploadBytes(file);
    if (!mounted) return;
    setState(() {
      uploading = false;
      if (filename != null) draft = draft.copyWith(photo: filename);
    });
    if (filename == null) {
      showSnackbar(
        context: context,
        content: Text(AppLocalizations.of(context)!.error),
      );
    }
  }

  void _save() {
    final newName = name.text.trim();
    final edited = draft.copyWith(name: newName.isEmpty ? null : newName);
    Navigator.of(context).pop(edited == widget.list ? null : edited);
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final current = listColor(draft);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              loc.shoppingListEdit,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            ValueListenableBuilder(
              valueListenable: name,
              builder: (context, value, _) => TextField(
                controller: name,
                textDirection: textDirectionOf(value.text),
                textCapitalization: TextCapitalization.sentences,
                style: const TextStyle(fontSize: 20),
                decoration: InputDecoration(labelText: loc.name),
              ),
            ),
            const SizedBox(height: 16),
            Text(loc.color, style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final entry in listPalette.entries)
                  Semantics(
                    label: listColorNames[entry.key] ?? entry.key,
                    selected: entry.value == current,
                    button: true,
                    child: InkResponse(
                      onTap: () => setState(
                        () => draft = draft.copyWith(color: entry.key),
                      ),
                      radius: 26,
                      child: CircleAvatar(
                        radius: 24,
                        backgroundColor: entry.value,
                        child: entry.value == current
                            ? const Icon(Icons.check_rounded,
                                color: Colors.white)
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(loc.photo, style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            Row(
              children: [
                SizedBox.square(
                  dimension: 56,
                  child: uploading
                      ? const Center(child: CircularProgressIndicator())
                      : ListImage.has(draft)
                          ? ListImage(draft, size: 56)
                          : DecoratedBox(
                              decoration: BoxDecoration(
                                color: listTint(context, draft),
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.emoji_symbols_rounded),
                        label: Text(loc.symbol),
                        onPressed: uploading ? null : _pickSymbol,
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.photo_camera_rounded),
                        label: Text(loc.photo),
                        onPressed: uploading ? null : _pickPhoto,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: uploading ? null : _save,
              child: Text(loc.save),
            ),
          ],
        ),
      ),
    );
  }
}
