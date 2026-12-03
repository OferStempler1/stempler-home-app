import 'dart:async';

import 'package:flutter/foundation.dart';

/// A kitchen timer started from a recipe step.
class CookingTimer {
  final int id;
  final String label;

  /// Where to go back to: the recipe page's route.
  final String route;
  DateTime? _endsAt; // running
  Duration _left; // paused, or what was left when it ended
  bool done = false;

  CookingTimer._(this.id, this.label, this.route, Duration length, DateTime now)
      : _left = length,
        _endsAt = now.add(length);

  bool get running => _endsAt != null;

  Duration left(DateTime now) {
    final end = _endsAt;
    if (end == null) return _left;
    final d = end.difference(now);

    return d.isNegative ? Duration.zero : d;
  }
}

/// All running timers, app-wide, so they keep going while you leave the
/// recipe. Time is kept as an end time, so a paused app catches up on resume.
/// shortcut: alarms ring only while the app runs; a scheduled system alarm
/// would need exact-alarm permission, add it if timers must ring when closed.
class CookingTimers extends ChangeNotifier {
  static final instance = CookingTimers();

  final DateTime Function() _now;

  /// Called once when a timer reaches zero.
  void Function(CookingTimer timer)? onDone;

  final List<CookingTimer> timers = [];
  Timer? _tick;
  int _nextId = 0;

  CookingTimers({DateTime Function()? now}) : _now = now ?? DateTime.now;

  DateTime get now => _now();

  CookingTimer start(String label, Duration length, String route) {
    final t = CookingTimer._(_nextId++, label, route, length, _now());
    timers.add(t);
    _changed();

    return t;
  }

  void pause(CookingTimer t) {
    if (!t.running) return;
    t._left = t.left(_now());
    t._endsAt = null;
    _changed();
  }

  void resume(CookingTimer t) {
    if (t.running || t.done) return;
    t._endsAt = _now().add(t._left);
    _changed();
  }

  /// Adds (or with a negative [delta] takes off) time, never below a
  /// second, so it still rings; a finished timer starts again with [delta].
  void add(CookingTimer t, Duration delta) {
    final left = (t.done ? Duration.zero : t.left(_now())) + delta;
    set(t,
        left < const Duration(seconds: 1) ? const Duration(seconds: 1) : left);
  }

  /// A new length, typed by hand. Keeps a paused timer paused.
  void set(CookingTimer t, Duration left) {
    if (left <= Duration.zero) return remove(t);
    t.done = false;
    if (t.running || t._left == Duration.zero) {
      t._endsAt = _now().add(left);
    } else {
      t._left = left;
    }
    _changed();
  }

  void remove(CookingTimer t) {
    timers.remove(t);
    _changed();
  }

  /// Checks for timers that ran out; the ticker calls it every second.
  @visibleForTesting
  void check() {
    final now = _now();
    for (final t in timers.where((t) => t.running && !t.done).toList()) {
      if (t.left(now) == Duration.zero) {
        t.done = true;
        t._endsAt = null;
        t._left = Duration.zero;
        onDone?.call(t);
      }
    }
    _changed(); // stops the ticker once nothing runs
  }

  void _changed() {
    final ticking = timers.any((t) => t.running);
    if (ticking && _tick == null) {
      _tick = Timer.periodic(const Duration(seconds: 1), (_) => check());
    } else if (!ticking) {
      _tick?.cancel();
      _tick = null;
    }
    notifyListeners();
  }
}
