import 'package:collection/collection.dart';
import 'package:kitchenowl/helpers/item_name.dart';
import 'package:kitchenowl/models/item.dart';

/// Splits search text "name, description" into its parts.
({String name, String? description}) splitQuery(String query) {
  final i = query.indexOf(',');
  if (i < 0) return (name: query.trim(), description: null);

  return (
    name: query.substring(0, i).trim(),
    description: query.substring(i + 1).trim(),
  );
}

/// The rows for a search on [name]: an "add as new item" row first unless a
/// saved item matches exactly, then the [previous] rows that still match
/// (kept in place so they don't jump under the finger), then the newly
/// [found] items. Items in [onList] appear as list entries.
List<Item> searchResult(
  String name,
  String? description, {
  List<Item> previous = const [],
  Iterable<Item> found = const [],
  List<ShoppinglistItem> onList = const [],
}) {
  final key = normalizeItemName(name);
  final fresh = {for (final i in found) i.id: i};
  final seen = <String>{};
  final rows = <Item>[];
  void add(Item item, {required bool trusted}) {
    final itemKey = normalizeItemName(item.name);
    if (item.id == null || !seen.add(itemKey)) return;
    if (!trusted && !fresh.containsKey(item.id) && !itemKey.contains(key)) {
      seen.remove(itemKey);
      return;
    }
    rows.add(onList.firstWhereOrNull((e) => e.id == item.id) ??
        ItemWithDescription.fromItem(
          item: fresh[item.id] ?? item,
          description: description ?? '',
        ));
  }

  for (final item in previous) {
    add(item, trusted: false);
  }
  for (final item in found) {
    add(item, trusted: true);
  }
  if (!rows.any((e) => normalizeItemName(e.name) == key)) {
    rows.insert(
        0, ItemWithDescription(name: name, description: description ?? ''));
  }

  return rows;
}
