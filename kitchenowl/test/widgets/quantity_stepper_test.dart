import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/widgets/shopping_list/quantity_stepper.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child) => MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: Center(child: child)),
      ),
    );

void main() {
  testWidgets('"−" at 1 removes when allowed, and saves nothing', (t) async {
    var removed = 0;
    final saved = <String>[];
    await t.pumpWidget(_host(QuantityStepper(
      description: '1',
      defaultUnit: '',
      onSave: saved.add,
      onRemove: () => removed++,
    )));
    await t.tap(find.byTooltip('-1'));
    await t.pump(const Duration(seconds: 1));
    expect(removed, 1);
    expect(saved, isEmpty);
  });

  testWidgets('without onRemove "−" stops at 1', (t) async {
    await t.pumpWidget(_host(QuantityStepper(
      description: '1',
      defaultUnit: '',
      onSave: (_) {},
    )));
    final minus = t.widget<IconButton>(find
        .ancestor(of: find.byTooltip('-1'), matching: find.byType(IconButton))
        .first);
    expect(minus.onPressed, isNull);
  });

  testWidgets('repeated "+" taps count up and save once', (t) async {
    final saved = <String>[];
    await t.pumpWidget(_host(QuantityStepper(
      description: '1',
      defaultUnit: '',
      onSave: saved.add,
    )));
    await t.tap(find.byTooltip('+1'));
    await t.tap(find.byTooltip('+1'));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('3'), findsOneWidget);
    expect(saved, ['3 יח׳']); // an amount always has a list unit
  });

  testWidgets('targets are at least 48dp, "+" above "−"', (t) async {
    await t.pumpWidget(_host(QuantityStepper(
      description: '2',
      defaultUnit: '',
      onSave: (_) {},
    )));
    // The tappable area, not the drawn pill.
    Rect target(String tip) => t.getRect(find
        .ancestor(of: find.byTooltip(tip), matching: find.byType(IconButton))
        .first);
    final plus = target('+1');
    final minus = target('-1');
    expect(plus.width, greaterThanOrEqualTo(48));
    expect(minus.height, greaterThanOrEqualTo(48));
    expect(plus.height, greaterThanOrEqualTo(48));
    expect(plus.center.dy, lessThan(minus.center.dy));
    expect(plus.center.dx, minus.center.dx);
  });

  testWidgets('number and unit meet at the same point for any amount',
      (t) async {
    final points = <double>[];
    for (final d in ['1', '1.5 ק״ג', '250 מ״ל', '12']) {
      await t.pumpWidget(_host(QuantityStepper(
        key: ValueKey(d),
        description: d,
        defaultUnit: 'יח׳',
        onSave: (_) {},
      )));
      final number = find.text(d.split(' ').first);
      // The number slot's start edge (right in RTL) is where it meets the unit.
      points.add(t
          .getRect(
              find.ancestor(of: number, matching: find.byType(SizedBox)).first)
          .left);
      expect(t.takeException(), isNull);
    }
    expect(points.toSet(), hasLength(1));
  });
}
