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
}
