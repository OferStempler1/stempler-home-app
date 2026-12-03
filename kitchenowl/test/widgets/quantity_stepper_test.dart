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
    expect(saved, ['3']);
  });

  testWidgets('targets are at least 48dp, "+" on the end side in RTL',
      (t) async {
    await t.pumpWidget(_host(QuantityStepper(
      description: '2',
      defaultUnit: '',
      onSave: (_) {},
    )));
    final plus = t.getRect(find.byTooltip('+1'));
    final minus = t.getRect(find.byTooltip('-1'));
    expect(plus.width, greaterThanOrEqualTo(48));
    expect(minus.height, greaterThanOrEqualTo(48));
    expect(plus.center.dx, lessThan(minus.center.dx)); // end = left in RTL
  });
}
