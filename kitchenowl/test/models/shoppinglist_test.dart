import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/models/shoppinglist.dart';

void main() {
  Map<String, dynamic> item(int id, int createdAt) => {
        'id': id,
        'name': 'i$id',
        'description': '',
        'ordering': 0,
        'created_at': createdAt,
        'created_by': id,
      };

  test('last change prefers the server and falls back to the newest item', () {
    final old = ShoppingList.fromJson({
      'id': 1,
      'name': 'a',
      'items': [item(1, 1000), item(2, 3000), item(3, 2000)],
    });
    expect(old.lastChange!.at.millisecondsSinceEpoch, 3000);
    expect(old.lastChange!.byId, 2);
    expect(old.lastChange!.byName, null);

    final list = ShoppingList.fromJson({
      'id': 1,
      'name': 'a',
      'items': [item(1, 1000)],
      'updated_at': 5000,
      'updated_by': {'id': 7, 'name': 'Dana', 'username': 'dana'},
    });
    expect(list.lastChange!.at.millisecondsSinceEpoch, 5000);
    expect(list.lastChange!.byName, 'Dana');

    final cached = ShoppingList.fromJson(list.toJsonWithId());
    expect(cached.updatedAt, list.updatedAt);
    expect(cached.updatedBy!.id, 7);

    expect(const ShoppingList(name: 'b').lastChange, null);

    // A list stamp older than its newest item (rename-only servers, unsynced
    // adds) loses to the item.
    final stale = ShoppingList.fromJson({
      'id': 1,
      'name': 'a',
      'items': [item(4, 9000)],
      'updated_at': 5000,
      'updated_by': {'id': 7, 'name': 'Dana', 'username': 'dana'},
    });
    expect(stale.lastChange!.at.millisecondsSinceEpoch, 9000);
    expect(stale.lastChange!.byId, 4);
    expect(stale.lastChange!.byName, null);

    // Servers before the user object send an int: ignored, not a crash.
    final legacy = ShoppingList.fromJson({
      'id': 1,
      'name': 'a',
      'items': [item(1, 1000)..['updated_by'] = 2],
      'updated_at': 5000,
      'updated_by': 2,
    });
    expect(legacy.updatedBy, null);
    expect(legacy.items.single.updatedBy, null);
    expect(legacy.lastChange!.at.millisecondsSinceEpoch, 5000);
  });
}
