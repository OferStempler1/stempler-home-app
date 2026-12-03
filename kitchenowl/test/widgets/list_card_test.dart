import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/styles/themes.dart';
import 'package:kitchenowl/widgets/shopping_item.dart';
import 'package:kitchenowl/widgets/shopping_list/quantity_stepper.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() async {
    final bytes = File('fonts/Assistant-wght.ttf').readAsBytesSync();
    await (FontLoader(AppThemes.fontFamily)
          ..addFont(Future.value(ByteData.view(bytes.buffer))))
        .load();
  });

  const long = 'גבינה צהובה מגוררת מוצרלה מופחתת שומן 9% במארז חסכוני';
  const items = [
    ShoppinglistItem(name: 'בצל', description: '2'),
    ShoppinglistItem(name: 'עגבניות', description: '5 עגבניות גדולות'),
    ShoppinglistItem(name: long, description: '200 גרם'),
    ShoppinglistItem(
      name: 'שמן זית',
      description: '1 יח׳, טרי, 🍴עוף בתנור בתיבול מזרחי: 3 כפות, '
          '🍴פסטה ברוטב עגבניות וחצילים: 4 כפות',
    ),
  ];

  Future<void> pump(WidgetTester t, double scale) async {
    t.view.physicalSize = const Size(360 * 3, 800 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: AppThemes.light(),
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(360, 800),
          textScaler: TextScaler.linear(scale),
        ),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: ListView(children: [
              for (final i in items)
                ShoppingItemWidget<ShoppinglistItem>(
                  item: i,
                  gridStyle: false,
                  onPressed: (_) {},
                  extraOption: QuantityStepper(
                    description: i.description,
                    defaultUnit: 'יח׳',
                    onSave: (_) {},
                  ),
                ),
            ]),
          ),
        ),
      ),
    ));
  }

  for (final scale in [1.0, 1.3]) {
    testWidgets('every card the same height, nothing overflows (x$scale)',
        (t) async {
      await pump(t, scale);
      expect(t.takeException(), isNull);
      final sizes = [
        for (final e in find.byType(Card).evaluate())
          (e.renderObject as RenderBox).size.height,
      ];
      expect(sizes.toSet(), hasLength(1));
    });
  }

  testWidgets('a cut name hovers in full; the amount is in the stepper only',
      (t) async {
    await pump(t, 1.0);
    expect(find.byTooltip(long), findsOneWidget);
    expect(find.byTooltip('בצל'), findsNothing);
    // Kind line has no "2 יח׳"; the stepper shows 2 and יח׳.
    expect(find.text('2'), findsOneWidget);
    expect(find.textContaining('2 יח׳'), findsNothing);
    // Recipe lines: own note apart, recipes on their line; hover names them.
    expect(find.text('טרי'), findsOneWidget);
    expect(find.text('עגבניות גדולות'), findsOneWidget); // not lost
    expect(find.byTooltip('עוף בתנור בתיבול מזרחי\nפסטה ברוטב עגבניות וחצילים'),
        findsOneWidget);
  });

  testWidgets('a bought row shows its own note without recipe lines',
      (t) async {
    await t.pumpWidget(MaterialApp(
      theme: AppThemes.light(),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: ShoppingItemWidget<ItemWithDescription>(
            item: const ItemWithDescription(
                name: 'שמן זית', description: '1 יח׳, טרי, 🍴שקשוקה: 2 כפות'),
            gridStyle: false,
            onPressed: (_) {},
          ),
        ),
      ),
    ));
    expect(find.textContaining('🍴'), findsNothing);
    expect(find.textContaining('טרי'), findsOneWidget);
  });
}
