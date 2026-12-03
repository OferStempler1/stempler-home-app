import 'package:equatable/equatable.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/widgets/recipe_source_chip.dart' show siteName;

enum RecipeTime { upTo30, upTo60, over60 }

enum RecipeKosher { dairy, meat, parve }

/// Where recipes come from: ours, the server library, other families' shared.
enum RecipeSource { all, mine, library, public }

/// Names match the server's `sort` values (recipe-browse R19).
enum RecipeSort { newest, quickest, liked }

/// Food types offered when the server's facets can't be read; tag names.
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

  /// Websites the recipe came from ("10dakot.co.il"), as R20's `sites`.
  final Set<String> sites;

  /// Null: the server's order (relevance for a search, else by name); on
  /// the phone, newest first.
  final RecipeSort? sort;

  const RecipeFilter({
    this.query = '',
    this.source = RecipeSource.all,
    this.likedBy = const {},
    this.time,
    this.types = const {},
    this.kosher,
    this.sites = const {},
    this.sort,
  });

  /// True when no filter narrows the list (the search text and order aside).
  bool get isEmpty =>
      source == RecipeSource.all &&
      likedBy.isEmpty &&
      time == null &&
      types.isEmpty &&
      kosher == null &&
      sites.isEmpty;

  RecipeFilter copyWith({
    String? query,
    RecipeSource? source,
    Set<int>? likedBy,
    RecipeTime? Function()? time,
    Set<String>? types,
    RecipeKosher? Function()? kosher,
    Set<String>? sites,
    RecipeSort? sort,
  }) =>
      RecipeFilter(
        query: query ?? this.query,
        source: source ?? this.source,
        likedBy: likedBy ?? this.likedBy,
        time: time != null ? time() : this.time,
        types: types ?? this.types,
        kosher: kosher != null ? kosher() : this.kosher,
        sites: sites ?? this.sites,
        sort: sort ?? this.sort,
      );

  /// Filters cleared, search text and order kept.
  RecipeFilter cleared() => RecipeFilter(query: query, sort: sort);

  /// The browse route's parameters (recipe-browse R19). Kosher has no server
  /// filter: [matchesKosher] narrows each page on the phone.
  Map<String, String> toQuery(int page, int limit) => {
        'page': '$page',
        'limit': '$limit',
        if (query.trim().isNotEmpty) 'query': query.trim(),
        if (source != RecipeSource.all) 'source': source.name,
        if (likedBy.isNotEmpty) 'liked_by': likedBy.join(','),
        if (time == RecipeTime.upTo30) 'max_time': '30',
        if (time == RecipeTime.upTo60) 'max_time': '60',
        if (time == RecipeTime.over60) 'min_time': '61',
        if (types.isNotEmpty) 'tags': types.join(','),
        if (sites.isNotEmpty) 'site': sites.join(','),
        if (sort != null) 'sort': sort!.name,
      };

  bool matchesKosher(Recipe r) =>
      kosher == null || r.tags.any((t) => t.name == kosherTags[kosher]);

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
    // shortcut: offline, a saved copy (kitchenowl:///recipe/N) does not know its
    // original's site, so it never matches; the server resolves copies.
    if (sites.isNotEmpty && !sites.contains(siteName(r.source))) return false;
    return matchesKosher(r);
  }

  /// Filters and orders recipes on the phone (offline, or a server that can't
  /// browse). The input is the household's own recipes, so a library or
  /// public source finds none of them.
  List<Recipe> apply(Iterable<Recipe> recipes) {
    if (source == RecipeSource.library || source == RecipeSource.public) {
      return [];
    }
    final list = recipes.where(matches).toList();
    switch (sort) {
      case RecipeSort.newest || null:
        list.sort((a, b) => (b.id ?? 0).compareTo(a.id ?? 0));
      case RecipeSort.quickest:
        // Unknown times (0) go last.
        int key(Recipe r) => recipeMinutes(r) == 0 ? 1 << 30 : recipeMinutes(r);
        list.sort((a, b) => key(a).compareTo(key(b)));
      case RecipeSort.liked:
        list.sort((a, b) => b.likedBy.length.compareTo(a.likedBy.length));
    }
    return list;
  }

  @override
  List<Object?> get props =>
      [query, source, likedBy, time, types, kosher, sites, sort];
}
