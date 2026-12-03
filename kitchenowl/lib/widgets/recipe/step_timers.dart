import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:kitchenowl/helpers/step_durations.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/router.dart';
import 'package:kitchenowl/services/cooking_timers.dart';
import 'package:kitchenowl/services/location_service.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';

/// Marks times in a step ("20 דקות") so they show as a timer button.
class StepTimerSyntax extends md.InlineSyntax {
  StepTimerSyntax() : super(stepDurationPattern, caseSensitive: false);

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(md.Element.text('stepTimer', match[0]!));
    return true;
  }
}

/// The time in the step, as a button that starts a timer for it.
class StepTimerBuilder extends MarkdownElementBuilder {
  final String recipeName;
  final String route;
  final CookingTimers timers;

  StepTimerBuilder({
    required this.recipeName,
    required this.route,
    CookingTimers? timers,
  }) : timers = timers ?? CookingTimers.instance;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final text = element.textContent;
    final length = durationOf(text);
    if (length == null) return Text(text, style: parentStyle);
    final scheme = Theme.of(context).colorScheme;

    return Text.rich(WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: Semantics(
        button: true,
        label: AppLocalizations.of(context)!.timerStart(text),
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            timers.start('$recipeName · $text', length, route);
            unawaited(LocationService.requestNotificationPermission()
                .catchError((_) => false));
          },
          // 48dp to tap, the chip itself a little smaller.
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Container(
              constraints: const BoxConstraints(minHeight: 40),
              padding: const EdgeInsetsDirectional.fromSTEB(8, 4, 12, 4),
              decoration: BoxDecoration(
                color: scheme.tertiaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.timer_outlined,
                      size: 20, color: scheme.onTertiaryContainer),
                  const SizedBox(width: 4),
                  Text(
                    text,
                    style: parentStyle?.copyWith(
                      color: scheme.onTertiaryContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ));
  }
}

/// Running timers float over every page: the nearest one, tap to see all,
/// change them, or go back to their recipe. Rings when one ends.
class CookingTimersPill extends StatefulWidget {
  final CookingTimers? timers;

  const CookingTimersPill({super.key, this.timers});

  @override
  State<CookingTimersPill> createState() => _CookingTimersPillState();
}

class _CookingTimersPillState extends State<CookingTimersPill> {
  CookingTimers get timers => widget.timers ?? CookingTimers.instance;
  bool _open = false;
  Timer? _buzz;

  @override
  void initState() {
    super.initState();
    timers.addListener(_changed);
    timers.onDone = _ring;
  }

  @override
  void dispose() {
    timers.removeListener(_changed);
    if (timers.onDone == _ring) timers.onDone = null;
    _buzz?.cancel();
    super.dispose();
  }

  void _changed() {
    if (!timers.timers.any((t) => t.done)) _stopBuzz();
    if (mounted) setState(() {});
  }

  void _ring(CookingTimer t) {
    if (!mounted) return;
    final loc = AppLocalizations.of(context)!;
    LocationService.alert(
      id: 900000 + t.id,
      channel: loc.timers,
      title: loc.timerDone,
      body: t.label,
    );
    setState(() => _open = true);
    _buzz ??= Timer.periodic(const Duration(seconds: 2), (b) {
      HapticFeedback.vibrate();
      if (b.tick >= 30) _stopBuzz(); // a minute is enough
    });
    HapticFeedback.vibrate();
  }

  void _stopBuzz() {
    _buzz?.cancel();
    _buzz = null;
  }

  Future<void> _edit(CookingTimer t) async {
    final context = router.routerDelegate.navigatorKey.currentContext;
    if (context == null) return;
    setState(() => _open = false); // the panel would cover the dialog
    final loc = AppLocalizations.of(context)!;
    final text = await showDialog<String>(
      context: context,
      builder: (context) => TextDialog(
        title: loc.timerMinutes,
        doneText: loc.done,
        hintText: '10',
        initialText: (t.left(timers.now).inSeconds / 60).ceil().toString(),
        textInputType: const TextInputType.numberWithOptions(decimal: true),
        isInputValid: (s) => (num.tryParse(s.replaceAll(',', '.')) ?? 0) > 0,
      ),
    );
    final minutes = num.tryParse(text?.replaceAll(',', '.') ?? '');
    if (minutes != null && timers.timers.contains(t)) {
      timers.set(t, Duration(seconds: (minutes * 60).round()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = timers.timers;
    if (list.isEmpty) return const SizedBox.shrink();
    final loc = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final now = timers.now;
    final next = list.firstWhere((t) => t.done, orElse: () {
      final running = list.where((t) => t.running).toList()
        ..sort((a, b) => a.left(now).compareTo(b.left(now)));
      return running.isNotEmpty ? running.first : list.first;
    });
    final alarm = list.any((t) => t.done);

    return Align(
      alignment: AlignmentDirectional.topCenter,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            12, MediaQuery.paddingOf(context).top + 60, 12, 0),
        child: Material(
          elevation: 6,
          color: alarm ? scheme.errorContainer : scheme.tertiaryContainer,
          borderRadius: BorderRadius.circular(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: () => setState(() => _open = !_open),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(alarm ? Icons.alarm_on_rounded : Icons.timer),
                        const SizedBox(width: 8),
                        Text(
                          next.done
                              ? loc.timerDone
                              : formatTimer(next.left(now)),
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        // Isolated as LTR, or RTL shows "1+".
                        if (list.length > 1)
                          Text('  \u2066+${list.length - 1}\u2069'),
                        Icon(_open
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded),
                      ],
                    ),
                  ),
                ),
                if (_open)
                  for (final t in list) _row(context, t, now),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, CookingTimer t, DateTime now) {
    final loc = AppLocalizations.of(context)!;

    // The whole label on its own line, the controls under it.
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 4, 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Divider(height: 1),
          InkWell(
            onTap: () {
              setState(() => _open = false);
              router.push(t.route);
            },
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(0, 10, 8, 0),
              child: Text(
                t.label,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton(
                onPressed: () => _edit(t),
                child: Text(
                  t.done ? loc.timerDone : formatTimer(t.left(now)),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: loc.timerLess,
                onPressed: t.done
                    ? null
                    : () => timers.add(t, const Duration(minutes: -1)),
                icon: const Icon(Icons.remove_rounded),
              ),
              IconButton(
                tooltip: loc.timerMore,
                onPressed: () => timers.add(t, const Duration(minutes: 1)),
                icon: const Icon(Icons.add_rounded),
              ),
              if (!t.done)
                IconButton(
                  tooltip: t.running ? loc.timerPause : loc.timerResume,
                  onPressed: () =>
                      t.running ? timers.pause(t) : timers.resume(t),
                  icon: Icon(
                    t.running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  ),
                ),
              IconButton(
                tooltip: loc.timerStop,
                onPressed: () => timers.remove(t),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
