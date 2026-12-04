import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/helpers/string_scaler.dart';
import 'package:material_ui/material_ui.dart';

// x of the glyph at [i] when [text] is laid out right-to-left.
double xOf(String text, int i) {
  final p = TextPainter(
    text: TextSpan(text: text, style: const TextStyle(fontSize: 10)),
    textDirection: TextDirection.rtl,
  )..layout();
  final x = p
      .getBoxesForSelection(TextSelection(baseOffset: i, extentOffset: i + 1))
      .first
      .left;
  p.dispose();

  return x;
}

void main() {
  testWidgets('in Hebrew, ½ stays to the right of its number', (t) async {
    // The bug: without isolation the glyph lands left of the 1 ("½1").
    expect(xOf('1½ כוס', 1), lessThan(xOf('1½ כוס', 0)));
    final shown = StringScaler.shown('1.5 כוס');
    final one = shown.indexOf('1'), half = shown.indexOf('½');
    expect(xOf(shown, half), greaterThan(xOf(shown, one)));
  });
}
