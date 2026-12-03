import 'package:collection/collection.dart';
import 'package:kitchenowl/helpers/item_name.dart';
import 'package:kitchenowl/helpers/quantity_description.dart';
import 'package:kitchenowl/models/item.dart';

// shortcut: the units understood with an amount ("2 ק״ג עגבניות", "חלב 500
// גרם"). Any other word next to a number stays part of the name ("חלב 3%",
// "2 in 1"). Extend the set when a unit is missed.
const _units = {
  'יח׳',
  'יח',
  'ק״ג',
  'קג',
  'קילו',
  'גרם',
  'ליטר',
  'מ״ל',
  'מל',
  'חבילה',
  'חבילות',
  'kg',
  'g',
  'l',
  'ml',
};
// Saved as the list's own unit: "2 חבילות" → "2 יח׳", "2 קג" → "2 ק״ג".
String _unit(String u) => listUnit(u) ?? u;
const _number = r'\d+(?:[.,]\d+)?';
final _leading = RegExp('^($_number)\\s+(\\S+)(?:\\s+(.+))?\$');
final _trailing = RegExp('^(.+?)\\s+($_number)(?:\\s*(\\S+))?\$');
// A comma between digits is a decimal comma, not "name, description".
final _separator = RegExp(r',(?!\d)|(?<!\d),');

/// Splits search text into name and description: "name, description", or an
/// amount typed before or after the name ("2 חלב", "חלב 2", "חלב 500 גרם").
/// A saved item named exactly like the whole text in [known] keeps it whole
/// ("קוקה קולה 1.5").
({String name, String? description}) splitQuery(
  String query, {
  Iterable<Item> known = const [],
}) {
  final text = query.trim();
  final whole = (name: text, description: null);
  final key = normalizeItemName(text);
  if (known.any((e) => normalizeItemName(e.name) == key)) return whole;
  final i = query.indexOf(_separator);
  if (i < 0) {
    final lead = _leading.firstMatch(text);
    if (lead != null) {
      final unit = lead.group(2)!;
      if (_units.contains(unit)) {
        // "2 ק״ג" alone is still being typed: no name yet.
        if (lead.group(3) == null) return whole;
        return (
          name: lead.group(3)!,
          description: '${lead.group(1)} ${_unit(unit)}'
        );
      }
      final rest = text.substring(lead.group(1)!.length).trim();
      return (name: rest, description: lead.group(1));
    }
    final trail = _trailing.firstMatch(text);
    // A name with its own number ("ג׳ל 2 in 1") keeps the last one too.
    if (trail != null && !trail.group(1)!.contains(RegExp(r'\d'))) {
      final unit = trail.group(3);
      if (unit == null) {
        return (name: trail.group(1)!, description: trail.group(2));
      }
      if (_units.contains(unit)) {
        return (
          name: trail.group(1)!,
          description: '${trail.group(2)} ${_unit(unit)}'
        );
      }
    }

    return whole;
  }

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
