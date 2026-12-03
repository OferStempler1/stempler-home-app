import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/helpers/quantity_description.dart';

void main() {
  test("Quantity and unit round-trip", () {
    for (final text in ["2 ק״ג", "2", "1.5 ליטר", "2 ק״ג, טרי", "3 חבילה"]) {
      final p = parseQuantity(text);
      expect(formatQuantity(p.quantity, p.unit, p.note), text);
    }
    expect(parseQuantity("2 ק״ג"), (quantity: "2", unit: "ק״ג", note: ""));
    expect(parseQuantity("200g"), (quantity: "200", unit: "g", note: ""));
  });

  test("Unparseable text stays a note", () {
    expect(parseQuantity("טרי מהשוק"),
        (quantity: "", unit: "", note: "טרי מהשוק"));
    expect(parseQuantity(""), (quantity: "", unit: "", note: ""));
    expect(formatQuantity("", "ק״ג", "טרי"), "טרי");
  });

  test("Stepping never goes below zero", () {
    expect(stepQuantity("", 1), "1");
    expect(stepQuantity("2", 1), "3");
    expect(stepQuantity("1", -1), "");
    expect(stepQuantity("1.5", 1), "2.5");
  });

  test("Flags round-trip next to quantity and note", () {
    final d = withFlags("2 ק״ג, טרי", important: true, unavailable: true);
    expect(d, "2 ק״ג, טרי #חשוב #לא_היה");
    final f = parseFlags(d);
    expect(f, (text: "2 ק״ג, טרי", important: true, unavailable: true));
    expect(parseQuantity(f.text), (quantity: "2", unit: "ק״ג", note: "טרי"));
    expect(parseFlags("#חשוב"), (text: "", important: true, unavailable: false));
    // A tag glued to other text is the user's text, not a flag.
    expect(parseFlags("x#חשוב").important, false);
    expect(withFlags(""), "");
  });

  test("Stepping a description keeps unit, note and flags", () {
    expect(stepDescription("", 1), "1");
    expect(stepDescription("2 ק״ג, טרי #חשוב", 1), "3 ק״ג, טרי #חשוב");
    expect(stepDescription("1 ק״ג #לא_היה", -1), "#לא_היה");
    expect(stepDescription("טרי", 1), "1, טרי");
    expect(isDeleted("2 ק״ג #נמחק"), true);
    expect(isDeleted("#נמחקים"), false);
  });
}
