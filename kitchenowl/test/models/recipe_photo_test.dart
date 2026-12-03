import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/models/recipe_photo.dart';

void main() {
  test('R21 entry', () {
    final p = RecipePhoto.fromJson({
      'id': 3,
      'photo': 'abc.webp',
      'user_id': 7,
      'created_at': 1764760000000,
      'household_id': 4,
    });
    expect(p.householdId, 4);
    expect((p.id, p.photo, p.userId), (3, 'abc.webp', 7));
    expect(p.createdAt.millisecondsSinceEpoch, 1764760000000);
    expect(RecipePhoto.fromJson({'id': 1, 'photo': 'x'}).userId, isNull);
  });
}
