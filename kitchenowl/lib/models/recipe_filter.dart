import 'package:equatable/equatable.dart';
import 'package:kitchenowl/models/recipe.dart';

enum RecipeTime { upTo30, upTo60, over60 }

enum RecipeKosher { dairy, meat, parve }

/// Where recipes come from: ours, the server library, other families' shared.
enum RecipeSource { all, mine, library, community }

enum RecipeSort { newest, fastest, loved }

/// Food types offered until the server's facets arrive; they are tag names.
const recipeTypes = ['מנה עיקרית', 'מרק', 'קינוח', 'סלט', 'ארוחת בוקר', 'מאפה'];

/// Kosher kinds are tag names too.
const kosherTags = {
  RecipeKosher.dairy: 'חלבי',
  RecipeKosher.meat: 'בשרי',
  RecipeKosher.parve: 'פרווה',
};

/// Minutes to make: the total time, else preparation plus cooking; 0 = unknown.
int recipeMinutes(Recipe r) => r.time > 0 ? r.time : r.prepTime + r.cookTime;

/// What the recipes tab shows: the search text, the filters and the order.
class RecipeFilter extends Equatable {
  final String query;
  final RecipeSource source;
  final Set<int> likedBy;
  final RecipeTime? time;
  final Set<String> types;
  final RecipeKosher? kosher;
  final RecipeSort sort;

  const RecipeFilter({
    this.query = '',
    this.source = RecipeSource.all,
    this.likedBy = const {},
    this.time,
    this.types = const {},
    this.kosher,
    this.sort = RecipeSort.newest,
  });

  /// True when no filter narrows the list (the search text and order aside).
  bool get isEmpty =>
      source == RecipeSource.all &&
      likedBy.isEmpty &&
      time == null &&
      types.isEmpty &&
      kosher == null;

  RecipeFilter copyWith({
    String? query,
    RecipeSource? source,
    Set<int>? likedBy,
    RecipeTime? Function()? time,
    Set<String>? types,
    RecipeKosher? Function()? kosher,
    RecipeSort? sort,
  }) =>
      RecipeFilter(
        query: query ?? this.query,
        source: source ?? this.source,
        likedBy: likedBy ?? this.likedBy,
        time: time != null ? time() : this.time,
        types: types ?? this.types,
        kosher: kosher != null ? kosher() : this.kosher,
        sort: sort ?? this.sort,
      );

  /// Filters cleared, search text and order kept.
  RecipeFilter cleared() => RecipeFilter(query: query, sort: sort);

  // shortcut: parameter names guessed before track M's browse contract; rename when it lands.
  Map<String, String> toQuery(int page) => {
        'page': '$page',
        if (query.trim().isNotEmpty) 'query': query.trim(),
        if (source != RecipeSource.all) 'source': source.name,
        if (likedBy.isNotEmpty) 'liked_by': likedBy.join(','),
        if (time != null) 'time': time!.name,
        if (types.isNotEmpty) 'tags': types.join(','),
        if (kosher != null) 'kosher': kosher!.name,
        'sort': sort.name,
      };

  bool matches(Recipe r) {
    final q = query.trim().toLowerCase();
    if (q.isNotEmpty && !r.name.toLowerCase().contains(q)) return false;
    if (likedBy.isNotEmpty && !r.likedBy.any(likedBy.contains)) return false;
    final minutes = recipeMinutes(r);
    switch (time) {
      case RecipeTime.upTo30:
        if (minutes == 0 || minutes > 30) return false;
      case RecipeTime.upTo60:
        if (minutes == 0 || minutes > 60) return false;
      case RecipeTime.over60:
        if (minutes <= 60) return false;
      case null:
    }
    final tags = r.tags.map((t) => t.name).toSet();
    if (types.isNotEmpty && !types.any(tags.contains)) return false;
    if (kosher != null && !tags.contains(kosherTags[kosher])) return false;
    return true;
  }

  /// Filters and orders recipes on the phone (offline, "שלי", or before the
  /// server can browse). The input is the household's own recipes, so a
  /// library or community source finds none of them.
  List<Recipe> apply(Iterable<Recipe> recipes) {
    if (source == RecipeSource.library || source == RecipeSource.community) {
      return [];
    }
    final list = recipes.where(matches).toList();
    switch (sort) {
      case RecipeSort.newest:
        list.sort((a, b) => (b.id ?? 0).compareTo(a.id ?? 0));
      case RecipeSort.fastest:
        // Unknown times (0) go last.
        int key(Recipe r) => recipeMinutes(r) == 0 ? 1 << 30 : recipeMinutes(r);
        list.sort((a, b) => key(a).compareTo(key(b)));
      case RecipeSort.loved:
        list.sort((a, b) => b.likedBy.length.compareTo(a.likedBy.length));
    }
    return list;
  }

  @override
  List<Object?> get props =>
      [query, source, likedBy, time, types, kosher, sort];
}
