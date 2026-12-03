/// Finds times in recipe steps ("20 דקות", "חצי שעה", "10-12 minutes") so
/// they can start a timer.
library;

const _he = 'א-ת';
const _words = {
  'שתי': 2,
  'שני': 2,
  'שלוש': 3,
  'ארבע': 4,
  'חמש': 5,
  'שש': 6,
  'שבע': 7,
  'שמונה': 8,
  'תשע': 9,
  'עשר': 10,
  'חמש עשרה': 15,
  'עשרים': 20,
  'עשרים וחמש': 25,
  'שלושים': 30,
  'ארבעים': 40,
  'ארבעים וחמש': 45,
  'חמישים': 50,
};
// Longest first, so "שעה וחצי" wins over "שעה".
const _phrases = {
  'שלושת רבעי שעה': 45 * 60,
  'שעתיים וחצי': 150 * 60,
  'שעה וחצי': 90 * 60,
  'שעה ורבע': 75 * 60,
  'חצי שעה': 30 * 60,
  'רבע שעה': 15 * 60,
  'שעתיים': 120 * 60,
  'חצי דקה': 30,
  'דקותיים': 120,
  'שעה': 3600,
  'דקה': 60,
  'half an hour': 30 * 60,
  'an hour': 3600,
};
const _units = {
  'שניות': 1,
  'שנייה': 1,
  'דקות': 60,
  "דק'": 60,
  'דק׳': 60,
  'דקה': 60,
  'שעות': 3600,
  'שעה': 3600,
  'seconds': 1,
  'second': 1,
  'secs': 1,
  'sec': 1,
  'minutes': 60,
  'minute': 60,
  'mins': 60,
  'min': 60,
  'hours': 3600,
  'hour': 3600,
  'hrs': 3600,
  'hr': 3600,
};

String _alt(Iterable<String> xs) =>
    (xs.toList()..sort((a, b) => b.length - a.length))
        .map(RegExp.escape)
        .join('|');

final _number = '\\d+/\\d+|\\d+(?:[.,]\\d+)?|${_alt(_words.keys)}';
const _bare = {'שעה', 'דקה'}; // "בשעה ש…", "דקה הליכה" are no timers

/// One pattern for all forms. A Hebrew word may carry one prefix letter
/// ("לחצי שעה", "כ-10 דקות") but must not sit inside another word or
/// start inside a number ("1/2 שעה").
final stepDurationPattern = '(?<![${_he}a-z\\d/.,])(?:'
    '(?:[כלבו]-?)?(?:(?<n>$_number)\\s*(?:(?:-|–|עד)\\s*(?:$_number)\\s*)?'
    '(?<u>${_alt(_units.keys)})(?<half>\\s*וחצי)?'
    '|(?<p>${_alt(_phrases.keys.where((p) => !_bare.contains(p)))}))'
    '|(?:[כל]-?)?(?<b>${_alt(_bare)}))'
    '(?![$_he\\w])';

final _re = RegExp(stepDurationPattern, caseSensitive: false);

/// The time a matched text stands for (the lower end of a range).
Duration? durationOf(String text) {
  final m = _re.firstMatch(text);
  if (m == null) return null;
  final phrase = m.namedGroup('p') ?? m.namedGroup('b');
  if (phrase != null) return Duration(seconds: _phrases[phrase.toLowerCase()]!);
  final n = m.namedGroup('n')!;
  final parts = n.split('/');
  final value = parts.length == 2
      ? int.parse(parts[0]) / int.parse(parts[1])
      : num.tryParse(n.replaceAll(',', '.')) ?? _words[n]!;
  final half = m.namedGroup('half') != null ? .5 : 0;
  final seconds =
      ((value + half) * _units[m.namedGroup('u')!.toLowerCase()]!).round();

  return seconds > 0 ? Duration(seconds: seconds) : null;
}

/// "20:00", "1:05:00": how a timer shows its time.
String formatTimer(Duration d) {
  final s = d.inSeconds.abs();
  String two(int x) => x.toString().padLeft(2, '0');
  final h = s ~/ 3600, m = s % 3600 ~/ 60, sec = s % 60;

  return h > 0 ? '$h:${two(m)}:${two(sec)}' : '$m:${two(sec)}';
}
