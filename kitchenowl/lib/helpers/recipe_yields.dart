import 'package:fraction/fraction.dart';
import 'package:kitchenowl/helpers/string_scaler.dart';

/// The amount a recipe is written for; a recipe without one scales from 1.
int baseYields(int yields) => yields > 0 ? yields : 1;

/// One tap of − or +: half steps up to 2, whole steps above; never below ½.
double stepYields(double value, int direction) {
  final step = direction > 0 ? (value < 2 ? .5 : 1) : (value <= 2 ? .5 : 1);
  final next = value + direction * step;
  // Back onto the grid after a typed value such as 2.3.
  final snapped = next < 2 ? (next * 2).round() / 2 : next.roundToDouble();

  return snapped < .5 ? .5 : snapped;
}

/// The factor from the recipe's amount to the chosen one.
Fraction yieldsFactor(double selected, int yields) =>
    Fraction.fromDouble(selected) / Fraction(baseYields(yields));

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
    const glyphs = {
      '¼': .25,
      '½': .5,
      '¾': .75,
      '⅓': 1 / 3,
      '⅔': 2 / 3,
      '⅛': .125,
      '⅜': .375,
      '⅝': .625,
      '⅞': .875,
    };
    return (int.tryParse(glyph.group(1)!) ?? 0) + glyphs[glyph.group(2)]!;
  }
  final value = double.tryParse(t);

  return value != null && value.isFinite && value > 0 && value <= 999
      ? value
      : null;
}
