import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/widgets/recipe_source_chip.dart';

void main() {
  test('copiedFromId reads only the copy link', () {
    expect(copiedFromId('kitchenowl:///recipe/12'), 12);
    expect(copiedFromId(' kitchenowl:///recipe/7 '), 7);
    expect(copiedFromId('kitchenowl:///recipe/12/x'), null);
    expect(copiedFromId('https://foody.co.il/x'), null);
    expect(copiedFromId(''), null);
  });

  test('siteName drops www and the path', () {
    expect(siteName('https://www.10dakot.co.il/recipe/abc/'), '10dakot.co.il');
    expect(siteName('https://foody.co.il/foody_recipe/x'), 'foody.co.il');
    expect(siteName('kitchenowl:///recipe/12'), '');
    expect(siteName('ספר של סבתא'), '');
  });

  testWidgets('a very long source wraps instead of overflowing',
      (tester) async {
    final long = 'הספר הגדול של המטבח הביתי של סבתא רחל ' * 4;
    await tester.pumpWidget(MaterialApp(
      builder: (_, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: Scaffold(
        body: SizedBox(
          width: 320,
          child: Wrap(children: [RecipeSourceChip(source: long)]),
        ),
      ),
    ));
    expect(tester.takeException(), isNull);
    expect(find.text(long), findsOneWidget);
  });
}
