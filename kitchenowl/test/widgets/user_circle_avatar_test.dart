import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/widgets/user_circle_avatar.dart';

void main() {
  test('initials take the first letters of the first two words', () {
    expect(userInitials('עפר סטמפלר'), 'עס');
    expect(userInitials('  Tom  Bursch Jr '), 'TB');
    expect(userInitials('Avital'), 'A');
    expect(userInitials(''), '');
  });

  test('updated_by is parsed and survives the cache round-trip', () {
    final item = ShoppinglistItem.fromJson({
      'id': 1,
      'name': 'חלב',
      'description': '',
      'ordering': 0,
      'created_by': 3,
      'updated_by': {
        'id': 2,
        'name': 'Dana',
        'username': 'dana',
        'photo': null
      },
    });
    expect(item.updatedBy!.name, 'Dana');
    final again = ShoppinglistItem.fromJson(item.toJsonWithId());
    expect(again.updatedBy!.id, 2);
    expect(again.createdById, 3);
    expect(item.copyWith(description: '2').updatedBy!.id, 2);
    expect(
        ShoppinglistItem.fromJson({
          'id': 1,
          'name': 'a',
          'description': '',
          'ordering': 0,
          'updated_by': null
        }).updatedBy,
        null);
  });
}
