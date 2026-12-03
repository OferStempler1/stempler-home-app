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

/// [quantity] plus [delta], never below zero; an empty result means none.
String stepQuantity(String quantity, int delta) {
  final value = (num.tryParse(quantity.replaceAll(',', '.')) ?? 0) + delta;
  if (value <= 0) return '';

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
