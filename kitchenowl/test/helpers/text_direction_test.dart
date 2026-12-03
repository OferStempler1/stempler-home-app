import 'dart:ui' show Locale, TextDirection;

import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/helpers/text_direction.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(binding.platformDispatcher.clearLocalesTestValue);

  test("Hebrew is right-to-left", () {
    expect(textDirectionOf("חלב 3."), TextDirection.rtl);
  });

  test("English is left-to-right", () {
    expect(textDirectionOf("Milk 3."), TextDirection.ltr);
  });

  test("Leading digits and punctuation are skipped", () {
    expect(textDirectionOf("3 חלב"), TextDirection.rtl);
    expect(textDirectionOf("(2) Milk"), TextDirection.ltr);
  });

  test("No strong character inherits without an RTL system language", () {
    binding.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    expect(textDirectionOf(""), isNull);
    expect(textDirectionOf("3, 4."), isNull);
  });

  test("No strong character is RTL with an RTL system language", () {
    binding.platformDispatcher.localesTestValue = const [
      Locale('en', 'US'),
      Locale('he', 'IL'),
    ];
    expect(textDirectionOf(""), TextDirection.rtl);
    expect(textDirectionOf("Milk"), TextDirection.ltr);
  });
}
