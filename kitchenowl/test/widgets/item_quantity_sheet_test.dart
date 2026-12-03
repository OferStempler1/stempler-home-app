import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/widgets/shopping_list/item_quantity_sheet.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<Object?> edit(WidgetTester t, String description,
      [String? pick, bool clear = false]) async {
    Object? result;
    await t.pumpWidget(MaterialApp(
      localizationsDelegates: [
        ...AppLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('he'),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => result = await showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              builder: (_) => ItemQuantitySheet(
                item: ShoppinglistItem(name: 'קמח', description: description),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    // Units are a closed set: no field to type one in.
    expect(find.widgetWithText(TextField, 'יחידה'), findsNothing);
    for (final u in ItemQuantitySheet.units) {
      expect(find.widgetWithText(ChoiceChip, u), findsOneWidget);
    }
    if (clear) await t.enterText(find.byType(TextField).first, '');
    if (pick != null) await t.tap(find.widgetWithText(ChoiceChip, pick));
    await t.pump();
    await t.tap(find.text('שמירה'));
    await t.pumpAndSettle();

    return (result as ({String description, Object? category})?)?.description;
  }

  testWidgets('a unit outside the set shows as יח׳; picking one saves it',
      (t) async {
    expect(await edit(t, '2 חבילה', 'ק״ג'), '2 ק״ג');
    expect(await edit(t, '2 חבילה'), '2 חבילה'); // untouched: no change
    expect(await edit(t, '3 כפות', 'מ״ל'), '3 מ״ל');
    expect(await edit(t, '2 ק״ג', 'גרם', true), '1 גרם');
  });
}
