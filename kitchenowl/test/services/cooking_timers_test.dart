import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/services/cooking_timers.dart';

void main() {
  test('runs, pauses, edits and rings once', () {
    var now = DateTime(2026, 12, 3, 18);
    final timers = CookingTimers(now: () => now);
    final rang = <String>[];
    timers.onDone = (t) => rang.add(t.label);
    const min = Duration(minutes: 1);

    final soup = timers.start('מרק', min * 20, '/r/1');
    final dough = timers.start('בצק', min * 30, '/r/2');
    now = now.add(min * 5);
    expect(soup.left(now), min * 15);

    timers.pause(soup);
    now = now.add(min * 10);
    expect(soup.left(now), min * 15); // paused
    timers.add(soup, min); // +1 while paused
    expect(soup.left(now), min * 16);
    expect(soup.running, isFalse);
    timers.resume(soup);

    timers.set(dough, const Duration(seconds: 30)); // typed by hand
    now = now.add(const Duration(seconds: 31));
    timers.check();
    timers.check();
    expect(rang, ['בצק']);
    expect(dough.done, isTrue);

    timers.add(dough, min * 2); // again, after it rang
    expect(dough.done, isFalse);
    expect(dough.left(now), min * 2);

    timers.add(soup, min * -30); // still rings: a second left
    expect(soup.left(now), const Duration(seconds: 1));
    timers.set(soup, Duration.zero); // 0 removes
    expect(timers.timers, [dough]);
    timers.remove(dough);
    expect(timers.timers, isEmpty);
  });
}
