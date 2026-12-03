import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/shoppinglist.dart';
import 'package:kitchenowl/widgets/symbol_picker.dart';

void main() {
  test('manifest keeps order and groups by first appearance', () {
    final groups = parseSymbolManifest('''[
      {"slug":"butterfly","group":"winged","he":"פרפר","label":"Butterfly"},
      {"slug":"owl","group":"winged","he":"ינשוף","label":"Owl"},
      {"slug":"fox","group":"animal","he":"שועל","label":"Fox"}
    ]''');
    expect(groups.keys, ['winged', 'animal']);
    expect(groups['winged']!.map((s) => s.slug), ['butterfly', 'owl']);
    expect(groups['animal']!.single.he, 'שועל');
  });

  test('icon round-trips and is only sent when set', () {
    final list = ShoppingList.fromJson({'id': 1, 'name': 'a', 'icon': 'fox'});
    expect(list.icon, 'fox');
    expect(list.toJson()['icon'], 'fox');
    expect(ShoppingList.fromJson(list.toJsonWithId()).icon, 'fox');
    expect(const ShoppingList(name: 'b').toJson().containsKey('icon'), false);

    final household =
        Household.fromJson({'id': 1, 'name': 'h', 'icon': 'butterfly'});
    expect(household.icon, 'butterfly');
    expect(household.copyWith(name: 'x').toJson()['icon'], 'butterfly');
    expect(const Household(id: 1).toJson().containsKey('icon'), false);
  });
}
