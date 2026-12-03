import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/helpers/item_search.dart';
import 'package:kitchenowl/models/item.dart';

const carrot = ItemWithDescription(id: 1, name: "גזר", description: "2 ק״ג");
const zucchini = Item(id: 2, name: "קישוא");
const nuts = Item(id: 3, name: "גזרים");

List<String> names(List<Item> rows) =>
    rows.map((e) => e.id == null ? "+${e.name}" : e.name).toList();

void main() {
  test("New text comes first, before partial matches", () {
    expect(names(searchResult("גז", null, found: [carrot])), ["+גז", "גזר"]);
    expect(names(searchResult("גזר", null, found: [carrot])), ["גזר"]);
  });

  test("Typing keeps earlier rows in place and drops non-matches", () {
    final first = searchResult("ג", null, found: [nuts, carrot, zucchini]);
    final next = searchResult("גז", null, previous: first);
    expect(names(next), ["+גז", "גזרים", "גזר"]);
    // The server's answer adds rows at the end instead of reordering.
    expect(
        names(searchResult("גז", null,
            previous: next, found: [carrot, zucchini])),
        ["+גז", "גזרים", "גזר", "קישוא"]);
  });

  test("Rows carry the typed description and list entries stay entries", () {
    const onList = ShoppinglistItem(id: 1, name: "גזר", description: "1 ק״ג");
    final rows =
        searchResult("גזר", "3", found: [carrot, nuts], onList: [onList]);
    expect(rows.first, onList);
    expect((rows[1] as ItemWithDescription).description, "3");
    expect(splitQuery("חלב, 2 ליטר"), (name: "חלב", description: "2 ליטר"));
  });

  test('splitQuery takes an amount typed before or after the name', () {
    expect(splitQuery('2 חלב'), (name: 'חלב', description: '2'));
    // Packages are pieces.
    expect(splitQuery('2 חבילות פסטה'), (name: 'פסטה', description: '2 יח׳'));
    expect(splitQuery('פסטה 1 חבילה'), (name: 'פסטה', description: '1 יח׳'));
    expect(splitQuery('חלב 2'), (name: 'חלב', description: '2'));
    expect(splitQuery('חלב 500 גרם'), (name: 'חלב', description: '500 גרם'));
    expect(
        splitQuery('2 ק״ג עגבניות'), (name: 'עגבניות', description: '2 ק״ג'));
    expect(
        splitQuery('3 גבינה צהובה'), (name: 'גבינה צהובה', description: '3'));
    expect(splitQuery('מים 1.5 ליטר'), (name: 'מים', description: '1.5 ליטר'));
    expect(splitQuery('חלב'), (name: 'חלב', description: null));
    expect(splitQuery('7up'), (name: '7up', description: null));
    expect(splitQuery('2'), (name: '2', description: null));
  });

  test('splitQuery keeps product numbers and decimal commas', () {
    expect(splitQuery('חלב 3%'), (name: 'חלב 3%', description: null));
    expect(splitQuery('ג׳ל 2 in 1'), (name: 'ג׳ל 2 in 1', description: null));
    expect(splitQuery('2 ק״ג'), (name: '2 ק״ג', description: null));
    expect(splitQuery('מים 1,5'), (name: 'מים', description: '1,5'));
    expect(splitQuery('1,5 ליטר מים'), (name: 'מים', description: '1,5 ליטר'));
    expect(splitQuery('חלב, 2'), (name: 'חלב', description: '2'));
    expect(
      splitQuery('קוקה קולה 1.5', known: [const Item(name: 'קוקה קולה 1.5')]),
      (name: 'קוקה קולה 1.5', description: null),
    );
    expect(
        splitQuery('קוקה קולה 1.5'), (name: 'קוקה קולה', description: '1.5'));
  });
}
