import 'dart:ui' show TextDirection;

import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/helpers/text_direction.dart';

void main() {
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

  test("No strong character inherits", () {
    expect(textDirectionOf(""), isNull);
    expect(textDirectionOf("3, 4."), isNull);
  });
}
