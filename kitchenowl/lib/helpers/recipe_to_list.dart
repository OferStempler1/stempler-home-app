import 'dart:math';

import 'package:collection/collection.dart';
import 'package:kitchenowl/helpers/item_name.dart';
import 'package:kitchenowl/helpers/quantity_description.dart';
import 'package:kitchenowl/helpers/recipe_yields.dart';
import 'package:kitchenowl/models/item.dart';

/// Starts the part of a list note that says which recipe needs how much:
/// "1 יח׳, 🍴שקשוקה: 2 כפות".
const recipeMark = '🍴';

// Cooking measures: the list needs some, and nothing more if it is there.
final _some = RegExp(
    r'^(כפית|כפיות|כף|כפות|כוס|כוסות|קורט|קמצוץ|שן|שיני|שיניים|חופן|צרור|ענף|ענפים|טיפה|טיפות)$');
// Measured by weight or volume in a recipe, bought as one pack.
const _pack = {
  'גרם', 'גרמים', 'גר', 'גר׳', 'ג׳', 'ג', 'g', 'gr', //
  'מ״ל', 'מל', 'מיליליטר', 'ml',
};
// Units the list itself sells by: kept as written.
const _keep = {'ק״ג', 'קג', 'קילו', 'ליטר', 'ליטרים', 'kg'};
const _finals = {'ך': 'כ', 'ם': 'מ', 'ן': 'נ', 'ף': 'פ', 'ץ': 'צ'};

/// A name's key with Hebrew singular and plural endings dropped from each
/// word: "עגבניה" and "עגבניות" both give "עגבני".
// shortcut: suffix rules only, so irregular plurals (אישה/נשים) don't meet;
// add an alias table if the family hits one.
String nameStem(String name) =>
    normalizeItemName(name).trim().split(RegExp(r'\s+')).map((w) {
      final s = w.length > 3 ? w.replaceFirst(RegExp(r'(ות|ים|ה|י)$'), '') : w;
      // After the ending goes: "לימון" and "לימונ(ים)" then meet.
      return s.split('').map((c) => _finals[c] ?? c).join();
    }).join(' ');

/// The household item a recipe ingredient [name] is: the same name, else the
/// one name that differs only in singular / plural. Null when none or unsure.
// A plural or construct ending on some word: only then may two names meet by
// stem, so two singulars ("לבן" / "לבנה", "חלב" / "חלבה") stay apart.
bool _plural(String name) => normalizeItemName(name)
    .trim()
    .split(RegExp(r'\s+'))
    .any((w) => w.length > 3 && RegExp(r'(ות|ים|י)$').hasMatch(w));

T? matchItem<T>(String name, Iterable<T> known, String Function(T) nameOf) {
  final key = normalizeItemName(name).trim();
  final same =
      known.firstWhereOrNull((k) => normalizeItemName(nameOf(k)).trim() == key);
  if (same != null) return same;
  final stem = nameStem(name);
  final hits = known
      .where((k) =>
          nameStem(nameOf(k)) == stem && (_plural(name) || _plural(nameOf(k))))
      .toList();

  return hits.map(nameOf).toSet().length == 1 ? hits.first : null;
}

/// What an ingredient of [recipe] puts on a list: an amount to buy and a note
/// with what the recipe asks for. [description] is the recipe's own ("1 כפית",
/// "2", "500 גרם"). A cooking measure of an item already [onList] adds no
/// amount, only the note; so does anything for an item on the list without
/// an amount ([listHasAmount] false), whose note the server would append to.
String toListDescription(String recipe, String description,
    {required bool onList, bool listHasAmount = true}) {
  final text = description.trim();
  final q = parseQuantity(text);
  // Commas and colons split list notes; a decimal comma ("1,5") stays.
  final clean = (String s) =>
      s.replaceAll(RegExp(r'\s*:\s*|\s*,(?!\d)\s*'), ' · ').trim();
  final note =
      [recipeMark + clean(recipe), if (text.isNotEmpty) clean(text)].join(': ');
  final amount = num.tryParse(q.quantity.replaceAll(',', '.'));
  final word = q.unit
      .trim()
      .split(' ')
      .first
      .replaceAll("'", '׳')
      .replaceAll('"', '״')
      .toLowerCase();
  if (onList && !listHasAmount) return note;
  if (amount == null || amount <= 0 || _some.hasMatch(word)) {
    return onList ? note : '1 יח׳, $note';
  }
  if (_keep.contains(word)) return '${q.quantity} $word, $note';
  // An unknown unit with a big amount is a measure too ("100 מנות"): one pack.
  final pieces = _pack.contains(word) || amount >= 10 && word.isNotEmpty
      ? 1
      : max(1, amount.ceil());

  return '$pieces יח׳, $note';
}

/// A list note split into the family's own text and the recipe lines
/// ("שקשוקה: 2 כפות").
({String note, List<String> recipes}) splitRecipeNote(String note) {
  // A decimal comma ("1,5 כוסות") is part of the amount, not a split.
  final parts = note.split(RegExp(r',(?!\d)\s*'));
  final recipes = [
    for (final p in parts)
      if (p.trim().startsWith(recipeMark))
        p.trim().substring(recipeMark.length).trim(),
  ];

  return (
    note: parts
        .where((p) => !p.trim().startsWith(recipeMark))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .join(', '),
    recipes: recipes,
  );
}

/// The recipe's name in a recipe line.
String recipeTitle(String line) => line.split(': ').first;

/// The names of the recipes a list entry's [description] came from.
List<String> recipeTitles(String description) =>
    splitRecipeNote(parseFlags(description).text)
        .recipes
        .map(recipeTitle)
        .toSet()
        .toList();

/// [items] of [recipe] as they go on a list: under the household's own name
/// for the item when one of [known] matches, with [toListDescription]. An
/// item already in [onList] (by its list name) gets a measure note only.
List<RecipeItem> toListItems(
  String recipe,
  Iterable<RecipeItem> items, {
  required Iterable<Item> known,
  required Iterable<Item> onList,
}) {
  final on = {
    for (final i in onList)
      normalizeItemName(i.name).trim(): i is ItemWithDescription &&
          parseQuantity(parseFlags(i.description).text).quantity.isNotEmpty,
  };

  return [
    for (final i in items)
      () {
        final m = matchItem<Item>(i.name, known, (k) => k.name);
        final key = normalizeItemName(m?.name ?? i.name).trim();
        final d = toListDescription(recipe, toListAmount(i.description),
            onList: on.containsKey(key), listHasAmount: on[key] ?? true);

        return m == null
            ? i.copyWith(description: d)
            : RecipeItem(
                id: m.id,
                name: m.name,
                description: d,
                category: m.category,
                icon: m.icon,
              );
      }(),
  ];
}
