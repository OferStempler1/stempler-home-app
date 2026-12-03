import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/helpers/step_durations.dart';

void main() {
  Duration? d(String s) => durationOf(s);
  const min = Duration(minutes: 1);

  test('numbers with units, Hebrew and English', () {
    expect(d('מבשלים 20 דקות'), min * 20);
    expect(d('כ-10 דקות'), min * 10);
    expect(d('ל-2 שעות'), min * 120);
    expect(d('1.5 שעות'), min * 90);
    expect(d('10-12 דקות'), min * 10);
    expect(d('bake 25 minutes'), min * 25);
    expect(d('30 שניות'), const Duration(seconds: 30));
  });

  test('words', () {
    expect(d('מכניסים למקפיא לחצי שעה'), min * 30);
    expect(d('שעה וחצי בתנור'), min * 90);
    expect(d('רבע שעה'), min * 15);
    expect(d('כשעה'), min * 60);
    expect(d('עשר דקות'), min * 10);
    expect(d('חמש עשרה דקות'), min * 15);
    expect(d('half an hour'), min * 30);
  });

  test('not inside other words, not without a unit', () {
    expect(d('מוסיפים 2 ביצים'), isNull);
    expect(d('בשעתון'), isNull); // not a time
    expect(d('ארבעה'), isNull);
    expect(d('השעה'), isNull); // "the hour", not a duration prefix
    expect(d('מגישים בשעה שהאורחים מגיעים'), isNull);
    expect(d('pecan hour'), isNull);
  });

  test('fractions, and halves after the unit', () {
    expect(d('1/2 שעה'), min * 30);
    expect(d('2 שעות וחצי'), min * 150);
    expect(d('לשעה'), min * 60);
  });

  test('format', () {
    expect(formatTimer(min * 20), '20:00');
    expect(formatTimer(const Duration(seconds: 65)), '1:05');
    expect(formatTimer(min * 90), '1:30:00');
  });
}
