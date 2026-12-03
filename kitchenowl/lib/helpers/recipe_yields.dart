import 'package:fraction/fraction.dart';
import 'package:kitchenowl/helpers/string_scaler.dart';

const _glyphs = {
  '¼': .25,
  '½': .5,
  '¾': .75,
  '⅓': 1 / 3,
  '⅔': 2 / 3,
  '⅛': .125,
  '⅜': .375,
  '⅝': .625,
  '⅞': .875,
  '⅕': .2,
  '⅖': .4,
  '⅗': .6,
  '⅘': .8,
  '⅙': 1 / 6,
  '⅚': 5 / 6,
  '⅐': 1 / 7,
  '⅑': 1 / 9,
  '⅒': .1,
};

/// The amount a recipe is written for; a recipe without one scales from 1.
double baseYields(num yields) => yields > 0 ? yields.toDouble() : 1;

/// One tap of − or +: half steps up to 2, whole steps above; never below ½.
double stepYields(double value, int direction) {
  final step = direction > 0 ? (value < 2 ? .5 : 1) : (value <= 2 ? .5 : 1);
  final next = value + direction * step;
  // Back onto the grid after a typed value such as 2.3.
  final snapped = next < 2 ? (next * 2).round() / 2 : next.roundToDouble();

  return snapped < .5 ? .5 : snapped;
}

/// The factor from the recipe's amount to the chosen one.
Fraction yieldsFactor(double selected, num yields) =>
    Fraction.fromDouble(selected) / Fraction.fromDouble(baseYields(yields));

/// 0.5 → ½, 1.5 → 1½, 2 → 2, 1.3 → 1.3: how amounts are shown.
String friendlyNumber(double value) =>
    StringScaler.scale(value.toString(), Fraction(1));

/// A typed amount ("1,5", "½", "1 1/2") as a number, or null.
double? parseYields(String text) {
  if (text.trim().isEmpty) return null;
  try {
    return _parseYields(text);
  } catch (_) {
    return null; // "1e999" and the like
  }
}

double? _parseYields(String text) {
  final t = StringScaler.scale(text.trim(), Fraction(1))
      .replaceAll(',', '.')
      .replaceAll(RegExp(r'\s'), '');
  final glyph = RegExp(r'^(\d*)([¼½¾⅓⅔⅛⅜⅝⅞])$').firstMatch(t);
  if (glyph != null) {
    return (int.tryParse(glyph.group(1)!) ?? 0) + _glyphs[glyph.group(2)]!;
  }
  final value = double.tryParse(t);

  return value != null && value.isFinite && value > 0 && value <= 999
      ? value
      : null;
}

/// An amount as R11 reads it: a leading "1½" or "⅓" becomes "1.5" or
/// "0.333" (a dot decimal, at most 3 places); the rest stays as typed.
String toListAmount(String text) {
  final t = text.trim();
  final m = RegExp('^(\\d*)\\s?([${_glyphs.keys.join()}])').firstMatch(t);
  if (m == null) return t;
  final value = (int.tryParse(m[1]!) ?? 0) + _glyphs[m[2]]!;
  final n = value.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');

  return '$n${t.substring(m.end)}';
}
