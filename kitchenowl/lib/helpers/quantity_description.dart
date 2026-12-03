/// Splits an item description of the form "<number> <unit>[, note]" into its
/// parts. Anything else is kept whole as the note.
({String quantity, String unit, String note}) parseQuantity(String text) {
  final m = RegExp(r'^\s*(\d+(?:[.,]\d+)?)\s*([^\d,]*?)\s*(?:,\s*(.*?))?\s*$')
      .firstMatch(text);
  if (m == null) return (quantity: '', unit: '', note: text.trim());

  return (quantity: m[1]!, unit: m[2]!, note: m[3] ?? '');
}

/// Inverse of [parseQuantity]: "2 ק״ג", "2 ק״ג, fresh" or just the note.
String formatQuantity(String quantity, String unit, String note) {
  final amount = quantity.trim().isEmpty
      ? ''
      : [quantity.trim(), unit.trim()].where((s) => s.isNotEmpty).join(' ');

  return [amount, note.trim()].where((s) => s.isNotEmpty).join(', ');
}

/// [quantity] (empty means one) plus [delta]; a step below one is ignored.
String stepQuantity(String quantity, int delta) {
  final value = (num.tryParse(quantity.replaceAll(',', '.')) ?? 1) + delta;
  if (value < 1) return quantity.isEmpty ? '1' : quantity;

  return value == value.roundToDouble()
      ? value.round().toString()
      : value.toString();
}

// shortcut: flags are hashtags inside the free-text description because the
// hosted server has no field for them, so other KitchenOwl clients show the
// raw tags. Move them to a real field once the family runs its own server.
const importantTag = '#חשוב', unavailableTag = '#לא_היה';
final _flagTag = RegExp(r'(^|\s)(#חשוב|#לא_היה)(?=\s|$)');

/// Splits the flag tags off a description; [text] is the rest.
({String text, bool important, bool unavailable}) parseFlags(String text) {
  final tags = _flagTag.allMatches(text).map((m) => m[2]).toSet();

  return (
    text: text.replaceAll(_flagTag, '').trim(),
    important: tags.contains(importantTag),
    unavailable: tags.contains(unavailableTag),
  );
}

/// Inverse of [parseFlags].
String withFlags(String text,
        {bool important = false, bool unavailable = false}) =>
    [text.trim(), if (important) importantTag, if (unavailable) unavailableTag]
        .where((s) => s.isNotEmpty)
        .join(' ');

/// The units a list amount can have: a closed set, picked from, never typed.
// shortcut: Hebrew units for this family's fork; add one here when needed.
const listUnits = ['יח׳', 'ק״ג', 'גרם', 'ליטר', 'מ״ל'];
const _unitAliases = {
  'יח׳': 'יח׳', 'יח': 'יח׳', 'יחידה': 'יח׳', 'יחידות': 'יח׳', //
  'חבילה': 'יח׳', 'חבילות': 'יח׳', // the family counts packs as pieces
  'ק״ג': 'ק״ג', 'קג': 'ק״ג', 'קילו': 'ק״ג', 'kg': 'ק״ג',
  'גרם': 'גרם', 'גרמים': 'גרם', 'גר׳': 'גרם', 'גר': 'גרם', 'g': 'גרם',
  'ליטר': 'ליטר', 'ליטרים': 'ליטר', 'l': 'ליטר',
  'מ״ל': 'מ״ל', 'מל': 'מ״ל', 'ml': 'מ״ל',
};

/// The [listUnits] entry [unit] stands for ("קג", "ק\"ג" → "ק״ג"), or null.
String? listUnit(String unit) => _unitAliases[
    unit.trim().replaceAll("'", '׳').replaceAll('"', '״').toLowerCase()];

/// The amount shown for [text]: one [defaultUnit] when it has none. A unit
/// outside [listUnits] ("2 עגבניות גדולות") shows as [defaultUnit], and its
/// text moves to the note so nothing is lost.
({String quantity, String unit, String note}) shownQuantity(
  String text,
  String defaultUnit,
) {
  final q = parseQuantity(text);
  final unit = listUnit(q.unit);

  return (
    quantity: q.quantity.isEmpty ? '1' : q.quantity,
    unit: unit ?? listUnit(defaultUnit) ?? listUnits.first,
    note: unit != null || q.unit.trim().isEmpty
        ? q.note
        : [q.unit.trim(), q.note].where((s) => s.isNotEmpty).join(', '),
  );
}

/// [description] with its shown quantity stepped by [delta]; unit, note and
/// flags are kept.
String stepDescription(String description, int delta,
    [String defaultUnit = '']) {
  final flags = parseFlags(description);
  final q = shownQuantity(flags.text, defaultUnit);

  return withFlags(
    formatQuantity(stepQuantity(q.quantity, delta), q.unit, q.note),
    important: flags.important,
    unavailable: flags.unavailable,
  );
}
