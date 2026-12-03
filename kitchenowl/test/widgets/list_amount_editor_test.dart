import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/widgets/shopping_list/list_amount_editor.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('edits amount, closed unit and note; keeps flags and recipes',
      (t) async {
    final changes = <String>[];
    await t.pumpWidget(MaterialApp(
      localizationsDelegates: [
        ...AppLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('he'),
      home: Scaffold(
        body: ListAmountEditor(
          description: '2 עגבניות גדולות, 🍴שקשוקה: 2 #חשוב',
          defaultUnit: 'ק״ג',
          onChanged: changes.add,
        ),
      ),
    ));
    // The free text after the number is the note; no recipe line in it.
    expect(find.text('עגבניות גדולות'), findsOneWidget);
    expect(find.textContaining('🍴'), findsNothing);
    expect(find.byType(ChoiceChip), findsNWidgets(5));

    await t.tap(find.widgetWithText(ChoiceChip, 'גרם'));
    await t.tap(find.byTooltip('+1'));
    await t.enterText(find.widgetWithText(TextField, 'הערה'), 'שרי');
    expect(changes.last, '3 גרם, שרי, 🍴שקשוקה: 2 #חשוב');
  });
}
