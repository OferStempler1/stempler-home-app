import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/helpers/default_units.dart';
import 'package:kitchenowl/helpers/quantity_description.dart';
import 'package:kitchenowl/models/item.dart';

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

  test("Stepping starts at one and stops at one", () {
    expect(stepQuantity("", 1), "2");
    expect(stepQuantity("2", 1), "3");
    expect(stepQuantity("1", -1), "1");
    expect(stepQuantity("", -1), "1");
    expect(stepQuantity("1.5", 1), "2.5");
  });

  test("Flags round-trip next to quantity and note", () {
    final d = withFlags("2 ק״ג, טרי", important: true, unavailable: true);
    expect(d, "2 ק״ג, טרי #חשוב #לא_היה");
    final f = parseFlags(d);
    expect(f, (text: "2 ק״ג, טרי", important: true, unavailable: true));
    expect(parseQuantity(f.text), (quantity: "2", unit: "ק״ג", note: "טרי"));
    expect(
        parseFlags("#חשוב"), (text: "", important: true, unavailable: false));
    // A tag glued to other text is the user's text, not a flag.
    expect(parseFlags("x#חשוב").important, false);
    expect(withFlags(""), "");
  });

  test("Stepping a description keeps unit, note and flags", () {
    expect(stepDescription("", 1, "ק״ג"), "2 ק״ג");
    expect(stepDescription("2 ק״ג, טרי #חשוב", 1), "3 ק״ג, טרי #חשוב");
    expect(stepDescription("1 ק״ג #לא_היה", -1), "1 ק״ג #לא_היה");
    expect(stepDescription("טרי", 1, "יח׳"), "2 יח׳, טרי");
  });

  test("No amount shows one of the guessed unit", () {
    const tomato = Item(name: "עגבניות", defaultKey: "tomatoes");
    expect(shownQuantity("", guessUnit(tomato)),
        (quantity: "1", unit: "ק״ג", note: ""));
    expect(guessUnit(const Item(name: "גבינה", defaultKey: "feta")), "גרם");
    expect(guessUnit(const Item(name: "סבון")), "יח׳");
    // The family's own habit beats the guess.
    expect(
      guessUnit(tomato, const [
        ItemWithDescription(name: "חלב", description: "2 ליטר"),
        ItemWithDescription(name: "עגבניות", description: "3 חבילה #חשוב"),
      ]),
      "חבילה",
    );
  });

  test('only list units show; other text after the number is a note', () {
    expect(shownQuantity('2 עגבניות גדולות', 'יח׳'),
        (quantity: '2', unit: 'יח׳', note: 'עגבניות גדולות'));
    expect(shownQuantity('2 קג, טרי', 'יח׳'),
        (quantity: '2', unit: 'ק״ג', note: 'טרי'));
    expect(shownQuantity('3 חבילות', 'ק״ג'),
        (quantity: '3', unit: 'יח׳', note: ''));
    expect(shownQuantity('1', 'משהו ארוך'),
        (quantity: '1', unit: 'יח׳', note: ''));
    expect(
        stepDescription('2 עגבניות גדולות', 1, 'יח׳'), '3 יח׳, עגבניות גדולות');
  });
}
