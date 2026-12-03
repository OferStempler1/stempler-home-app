import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/styles/themes.dart';
import 'package:kitchenowl/widgets/selectable_button_list_tile.dart';
import 'package:kitchenowl/widgets/shopping_list/quantity_stepper.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() async {
    final bytes = File('fonts/Assistant-wght.ttf').readAsBytesSync();
    await (FontLoader(AppThemes.fontFamily)
          ..addFont(Future.value(ByteData.view(bytes.buffer))))
        .load();
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('a long name wraps at 24pt without overflow (text x$scale)',
        (t) async {
      t.view.physicalSize = const Size(360 * 3, 800 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      const name = 'גבינה צהובה מגורדת עמק חצי שומן במיוחד לפיצה';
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
                SelectableButtonListTile(
                  title: name,
                  selected: true,
                  icon: Icons.shopping_basket,
                  description: 'מוצרי חלב · 2 חבילות',
                  extraOption: QuantityStepper(
                    description: '2',
                    defaultUnit: '',
                    onSave: (_) {},
                  ),
                ),
              ]),
            ),
          ),
        ),
      ));
      expect(t.takeException(), isNull);
      final title = t.widget<Text>(find.text(name));
      expect(title.style?.fontSize, 24);
      expect(title.maxLines, 2);
      expect(title.style?.fontFamily, AppThemes.fontFamily);
    });
  }
}
