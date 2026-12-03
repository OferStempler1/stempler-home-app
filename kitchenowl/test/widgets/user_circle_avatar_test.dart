import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/widgets/user_circle_avatar.dart';

void main() {
  test('initials take the first letters of the first two words', () {
    expect(userInitials('עפר סטמפלר'), 'עס');
    expect(userInitials('  Tom  Bursch Jr '), 'TB');
    expect(userInitials('Avital'), 'A');
    expect(userInitials(''), '');
  });
}
