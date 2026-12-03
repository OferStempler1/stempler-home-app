import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/helpers/recipe_to_list.dart';
import 'package:kitchenowl/models/item.dart';

void main() {
  String? match(String name, List<String> known) =>
      matchItem<String>(name, known, (k) => k);
  const known = [
    'עגבניות',
    'עגבניות שרי',
    'תפוחי אדמה',
    'ביצים',
    'חצילים',
    'לימונים',
    'שום',
    'בצל',
    'שמנת',
    'שמן זית',
  ];

  test('singular meets plural, nothing else', () {
    expect(match('עגבניה', known), 'עגבניות');
    expect(match('תפוח אדמה', known), 'תפוחי אדמה');
    expect(match('ביצה', known), 'ביצים');
    expect(match('חציל', known), 'חצילים');
    expect(match('לימון', known), 'לימונים');
    expect(match('שום', known), 'שום');
    expect(match('רסק עגבניות', known), isNull);
    expect(match('שמן', known), isNull);
    expect(match('פפריקה', known), isNull);
    // Two singulars stay apart.
    expect(match('לבנה', ['לבן']), isNull);
    expect(match('חלבה', ['חלב']), isNull);
  });

  test('two different items with one stem: no guess', () {
    expect(match('גזר', ['גזרים', 'גזרות']), isNull);
  });

  test('cooking measures: one piece, nothing more when on the list', () {
    expect(toListDescription('שקשוקה', '2 כפות', onList: false),
        '1 יח׳, 🍴שקשוקה: 2 כפות');
    expect(toListDescription('שקשוקה', '2 כפות', onList: true),
        '🍴שקשוקה: 2 כפות');
    expect(toListDescription('שקשוקה', '6 שיני שום', onList: false),
        '1 יח׳, 🍴שקשוקה: 6 שיני שום');
    expect(toListDescription('שקשוקה', 'לפי הטעם', onList: true),
        '🍴שקשוקה: לפי הטעם');
  });

  test('counts are pieces, packs are one, kilos stay', () {
    expect(toListDescription('עוף בתנור', '2', onList: true),
        '2 יח׳, 🍴עוף בתנור: 2');
    expect(toListDescription('עוף בתנור', '0.5', onList: false),
        '1 יח׳, 🍴עוף בתנור: 0.5');
    expect(toListDescription('פסטה', '500 גרם', onList: true),
        '1 יח׳, 🍴פסטה: 500 גרם');
    expect(toListDescription('מרק', '1.5 ק״ג', onList: false),
        '1.5 ק״ג, 🍴מרק: 1.5 ק״ג');
    expect(toListDescription('עוף', '1 יח גדולה, מגורדת', onList: false),
        '1 יח׳, 🍴עוף: 1 יח גדולה · מגורדת');
  });

  test('grams however written are one pack; decimal comma kept', () {
    for (final g in ["100 גר'", '200 גר׳', "50 ג'", '30 g', '250 ml']) {
      expect(toListDescription('עוגה', g, onList: false), startsWith('1 יח׳, '),
          reason: g);
    }
    expect(toListDescription('עוגה', '1,5 כוסות', onList: false),
        '1 יח׳, 🍴עוגה: 1,5 כוסות');
  });

  test('an item on the list without an amount gets the note only', () {
    expect(toListDescription('פסטה', '4', onList: true, listHasAmount: false),
        '🍴פסטה: 4');
  });

  test('a list note splits into own text and recipe lines', () {
    final s = splitRecipeNote('טרי, 🍴שקשוקה: 2 כפות, 🍴פסטה: 4');
    expect(s.note, 'טרי');
    expect(s.recipes, ['שקשוקה: 2 כפות', 'פסטה: 4']);
    expect(recipeTitle(s.recipes.first), 'שקשוקה');
    expect(splitRecipeNote('').recipes, isEmpty);
    expect(recipeTitles('2 יח׳, 🍴שקשוקה: 2, 🍴פסטה: 4, 🍴שקשוקה: 1 #חשוב'),
        ['שקשוקה', 'פסטה']);
    expect(splitRecipeNote('1 יח׳, 🍴עוגה: 1,5 כוסות').recipes,
        ['עוגה: 1,5 כוסות']);
  });

  test('ingredients go on under the household name, measures only noted', () {
    final out = toListItems(
      'שקשוקה',
      const [
        RecipeItem(id: 90, name: 'עגבניה', description: '1 יח גדולה'),
        RecipeItem(id: 91, name: 'שמן זית', description: '2 כפות'),
        RecipeItem(id: 92, name: 'פפריקה', description: '1 כפית'),
      ],
      known: const [
        ShoppinglistItem(id: 5, name: 'עגבניות'),
        ShoppinglistItem(id: 6, name: 'שמן זית'),
      ],
      onList: const [ShoppinglistItem(id: 6, name: 'שמן זית')],
    );
    expect(out.map((i) => (i.id, i.name, i.description)), [
      (5, 'עגבניות', '1 יח׳, 🍴שקשוקה: 1 יח גדולה'),
      (6, 'שמן זית', '🍴שקשוקה: 2 כפות'),
      (92, 'פפריקה', '1 יח׳, 🍴שקשוקה: 1 כפית'),
    ]);
  });
}
