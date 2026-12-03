import 'package:collection/collection.dart';
import 'package:kitchenowl/helpers/quantity_description.dart';
import 'package:kitchenowl/models/item.dart';

const unitKg = 'ק״ג', unitGram = 'גרם', unitPiece = 'יח׳';

// Built-in item default keys (backend templates/attributes.json) sold by
// weight. To extend, add the item's defaultKey to the right set.
const _byKg = {
  // fruit and vegetables (fresh herbs are bunches, so they stay יח׳)
  'apple', 'apricots', 'arugula', 'asparagus', 'avocado', 'baby_potatoes',
  'baby_spinach', 'bananas', 'beetroot', 'broccoli', 'brussels_sprouts',
  'butternut_squash', 'carrots', 'cauliflower', 'celeriac', 'celery',
  'cherries', 'cherry_tomatoes', 'chicory', 'chili_pepper', 'clementine',
  'cocktail_tomatoes', 'corn', 'cucumber', 'currant', 'dates', 'eggplant',
  'enoki_mushrooms', 'fennel', 'fresh_chili_pepper', 'garlic', 'ginger',
  'grapefruit', 'grapes', 'green_asparagus', 'green_chili', 'head_of_lettuce',
  'honeydew_melon', 'iceberg_lettuce', 'kale', 'kiwi', 'kohlrabi',
  'leaf_spinach', 'leek', 'lemon', 'lettuce', 'lime', 'mango', 'melon',
  'mixed_vegetables', 'mushrooms', 'nectarines', 'olives', 'onion', 'oranges',
  'organic_lemon', 'pak_choi', 'papaya', 'paprika', 'peach', 'pears',
  'pepper', 'peppers', 'pineapple', 'plum', 'pointed_peppers',
  'porcini_mushrooms', 'potatoes', 'pumpkin', 'radicchio', 'radish',
  'raspberries', 'red_cabbage', 'red_chili', 'red_onions', 'rhubarb',
  'rocket', 'salad', 'salad_mix', 'savoy_cabbage', 'scallion', 'shallot',
  'shiitake_mushroom', 'snap_peas', 'soup_vegetables', 'spinach',
  'spring_onions', 'sprouts', 'squash', 'strawberries', 'sweet_potato',
  'sweet_potatoes', 'tangerines', 'tomatoes', 'turnips', 'vegetable_onion',
  'vegetables', 'watermelon', 'wild_berries', 'zucchini',
  // fresh meat, poultry and fish
  'beef', 'chicken', 'chicken_breast', 'chicken_thighs', 'chicken_wings',
  'escalope', 'lobster', 'mackerel', 'mussels', 'prawns', 'salmon', 'shrimp',
  'steak', 'turkey', 'veal',
};
const _byGram = {
  // deli-counter cheese and cold cuts
  'emmental_cheese', 'feta', 'goat_cheese', 'gorgonzola', 'gouda',
  'grana_padano', 'hard_cheese', 'mountain_cheese', 'parmesan',
  'sheep_cheese', 'sliced_cheese', 'ham', 'pancetta', 'pastrami', 'salami',
  'vegetarian_cold_cuts',
  // nuts, seeds and dried fruit
  'cashews', 'chia_seeds', 'cranberries', 'hazelnuts', 'peanuts', 'pecans',
  'pine_nuts', 'prune', 'pumpkin_seeds', 'raisins', 'sesame',
  'sunflower_seeds', 'walnuts',
};

/// The unit last used for [item] in [history], if any.
String? previousUnit(Item item, Iterable<ItemWithDescription> history) =>
    history
        .where((e) => e.name == item.name && !isDeleted(e.description))
        .map((e) => parseQuantity(parseFlags(e.description).text).unit)
        .where((u) => u.isNotEmpty)
        .firstOrNull;

/// The unit an amount of [item] defaults to: the unit last used for it in
/// [history], else a guess from its built-in key or category, else יח׳.
String guessUnit(Item item,
    [Iterable<ItemWithDescription> history = const []]) {
  final previous = previousUnit(item, history);
  if (previous != null) return previous;
  if (_byKg.contains(item.defaultKey)) return unitKg;
  if (_byGram.contains(item.defaultKey)) return unitGram;
  // Items typed in by the family have no key; their category name is the hint.
  final category = item.category?.name.toLowerCase() ?? '';
  if (RegExp('ירק|פירות|fruit|vegetable').hasMatch(category)) return unitKg;

  return unitPiece;
}
