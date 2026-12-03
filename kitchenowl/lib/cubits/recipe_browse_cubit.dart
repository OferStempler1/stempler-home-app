import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/models/recipe_filter.dart';

typedef BrowsePage = Future<List<Recipe>?> Function(
    RecipeFilter filter, int page);

/// The recipes tab: the household's recipes and the library in one paged
/// list. "שלי", offline, or a server that can't browse yet (page 0 answers
/// null) fall back to the household's own recipes, filtered on the phone.
/// [fetchPage] throws when the server fails; the tab then offers a retry.
class RecipeBrowseCubit extends Cubit<RecipeBrowseState> {
  final BrowsePage fetchPage;
  final Future<List<Recipe>> Function() ownRecipes;
  final bool Function() isOffline;
  int _generation = 0;
  bool _loading = false;
  bool _ownAfterFailure = false; // page 0 failed: our recipes shown instead

  RecipeBrowseCubit({
    required this.fetchPage,
    required this.ownRecipes,
    required this.isOffline,
    RecipeFilter filter = const RecipeFilter(),
  }) : super(RecipeBrowseState(filter: filter)) {
    _load();
  }

  void setFilter(RecipeFilter filter) {
    if (filter == state.filter) return;
    _restart(filter);
  }

  /// Reloads from page 0, keeping the cards on screen until the answer.
  Future<void> refresh() => _restart(state.filter, keep: true);

  /// Next page, when the last card shows. After a failed page only [retry] loads.
  Future<void> loadMore() async {
    if (_loading || state.allLoaded || state.failed) return;
    await _load();
  }

  Future<void> retry() {
    if (isClosed) return Future.value();
    if (_ownAfterFailure) return _restart(state.filter, keep: true);
    emit(state.copyWith(failed: false));
    return _load();
  }

  Future<void> _restart(RecipeFilter filter, {bool keep = false}) {
    if (isClosed) return Future.value();
    _generation++;
    _loading = false;
    _ownAfterFailure = false;
    emit(RecipeBrowseState(
      filter: filter,
      recipes: keep ? state.recipes : const [],
    ));
    return _load();
  }

  Future<void> _load() async {
    final generation = _generation;
    final filter = state.filter;
    final page = state.loadedPages;
    _loading = true;
    bool stale() => isClosed || generation != _generation;

    List<Recipe>? found;
    try {
      if (filter.source != RecipeSource.mine && !isOffline()) {
        found = await fetchPage(filter, page);
      }
      if (found == null && page == 0) {
        // The server can't browse (offline, "שלי", or the route isn't live).
        found = filter.apply(await ownRecipes());
        if (stale()) return;
        _loading = false;
        emit(state.copyWith(recipes: found, loadedPages: 1, allLoaded: true));
        return;
      }
    } catch (_) {
      if (stale()) return;
      var own = const <Recipe>[];
      if (page == 0) {
        // Show what we have, with the retry button under it.
        own = filter.apply(await ownRecipes());
        if (stale()) return;
        _ownAfterFailure = true;
      }
      _loading = false;
      emit(page == 0
          ? state.copyWith(recipes: own, loadedPages: 1, failed: true)
          : state.copyWith(failed: true));
      return;
    }
    if (stale()) return;
    _loading = false;
    found ??= const [];
    emit(state.copyWith(
      recipes: [if (page > 0) ...state.recipes, ...found],
      loadedPages: page + 1,
      allLoaded: found.isEmpty, // the contract ends a list with an empty page
    ));
  }
}

class RecipeBrowseState extends Equatable {
  final RecipeFilter filter;
  final List<Recipe> recipes;
  final int loadedPages;
  final bool allLoaded;
  final bool failed;

  const RecipeBrowseState({
    required this.filter,
    this.recipes = const [],
    this.loadedPages = 0,
    this.allLoaded = false,
    this.failed = false,
  });

  bool get loading => loadedPages == 0 && recipes.isEmpty && !failed;

  RecipeBrowseState copyWith({
    List<Recipe>? recipes,
    int? loadedPages,
    bool? allLoaded,
    bool? failed,
  }) =>
      RecipeBrowseState(
        filter: filter,
        recipes: recipes ?? this.recipes,
        loadedPages: loadedPages ?? this.loadedPages,
        allLoaded: allLoaded ?? this.allLoaded,
        failed: failed ?? this.failed,
      );

  @override
  List<Object?> get props => [filter, recipes, loadedPages, allLoaded, failed];
}
