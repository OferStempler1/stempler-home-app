import 'package:collection/collection.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kitchenowl/app.dart';
import 'package:kitchenowl/cubits/household_cubit.dart';
import 'package:kitchenowl/cubits/recipe_browse_cubit.dart';
import 'package:kitchenowl/cubits/recipe_list_cubit.dart';
import 'package:kitchenowl/helpers/recipe_favorites.dart';
import 'package:kitchenowl/helpers/recipe_share.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/member.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/models/recipe_filter.dart';
import 'package:kitchenowl/services/api/api_service.dart';
import 'package:kitchenowl/services/api/recipe_sites.dart';
import 'package:kitchenowl/services/transaction_handler.dart';
import 'package:kitchenowl/services/transactions/recipe.dart';
import 'package:kitchenowl/widgets/recipe_card.dart';
import 'package:material_ui/material_ui.dart';

/// The recipes tab: every recipe (the household's and the library's) in one
/// grid, with the search box on top and filter chips under it.
class RecipeListPage extends StatefulWidget {
  const RecipeListPage({super.key});

  @override
  _RecipeListPageState createState() => _RecipeListPageState();
}

class _RecipeListPageState extends State<RecipeListPage> {
  final TextEditingController searchController = TextEditingController();
  late final RecipeListCubit listCubit;
  late final RecipeBrowseCubit cubit;

  @override
  void initState() {
    super.initState();
    listCubit = BlocProvider.of<RecipeListCubit>(context);
    final household = listCubit.household;
    cubit = RecipeBrowseCubit(
      fetchPage: (filter, page, limit) => ApiService.getInstance()
          .browseRecipes(household, filter, page, limit),
      ownRecipes: () => TransactionHandler.getInstance()
          .runTransaction(TransactionRecipeGetRecipes(household: household)),
      isOffline: () => App.isOffline,
      // Opens on the family's favourites, newest first; the chips widen it.
      filter: const RecipeFilter(
          source: RecipeSource.mine, sort: RecipeSort.newest),
    );
    _loadTags();
    _loadSites();
  }

  /// Food types the server has (R20 facets); the fixed list until then.
  List<String> _tags = recipeTypes;

  Future<void> _loadTags() async {
    if (App.isOffline) return;
    try {
      final tags = await ApiService.getInstance()
          .getRecipeFacetTags(listCubit.household);
      if (mounted && tags != null && tags.isNotEmpty) {
        setState(() => _tags = tags);
      }
    } catch (_) {} // the fixed list stays
  }

  /// Websites the recipes come from (R20 facets); none offline or on an older server.
  List<String> _sites = const [];

  Future<void> _loadSites() async {
    if (App.isOffline) return;
    try {
      final sites = await ApiService.getInstance()
          .getRecipeFacetSites(listCubit.household);
      if (mounted && sites != null) setState(() => _sites = sites);
    } catch (_) {} // no site chip
  }

  @override
  void dispose() {
    searchController.dispose();
    cubit.close();
    super.dispose();
  }

  /// Library recipes saved here this visit, so their star turns to "שלי".
  final Set<int> _saved = {};

  Future<void> _save(Recipe recipe) async {
    final api = ApiService.getInstance();
    final (full, _) = await api.getRecipe(recipe);
    final saved = full == null
        ? null
        : await api.addRecipe(
            listCubit.household,
            full.copyWith(
              source: "kitchenowl:///recipe/${recipe.id}",
              visibility: RecipeVisibility.private,
            ),
          );
    if (!mounted) return;
    if (saved == null) {
      showSnackbar(
        context: context,
        content: Text(AppLocalizations.of(context)!.error),
      );
      return;
    }
    setState(() => _saved.add(recipe.id!));
    listCubit.refresh(); // its listener reloads this grid
  }

  /// The filled star on a card: our copy leaves the favourites.
  Future<void> _remove(Recipe copy) async {
    if (!await removeFromFavorites(context, listCubit.household, copy) ||
        !mounted) {
      return;
    }
    setState(_saved.clear);
    listCubit.refresh(); // its listener reloads this grid
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final members = context.select<HouseholdCubit, List<Member>>(
        (c) => c.state.household.member ?? const []);

    return BlocListener<RecipeListCubit, RecipeListState>(
      bloc: listCubit,
      // The household's recipes changed (created, scraped, saved): reload.
      listenWhen: (previous, current) =>
          current is ListRecipeListState &&
          (previous is! ListRecipeListState ||
              previous.recipes != current.recipes),
      listener: (context, state) => cubit.refresh(),
      child: BlocBuilder<RecipeBrowseCubit, RecipeBrowseState>(
        bloc: cubit,
        builder: (context, state) {
          final filter = state.filter;
          return SafeArea(
            bottom: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
                  child: SearchTextField(
                    controller: searchController,
                    labelText: Nullable(loc.searchHintRecipe),
                    clearOnSubmit: false,
                    large: true,
                    textInputAction: TextInputAction.search,
                    onSearch: (s) async => cubit.setFilter(
                      cubit.state.filter.copyWith(query: s),
                    ),
                  ),
                ),
                _FilterChips(
                  filter: filter,
                  members: members,
                  tags: _tags,
                  sites: _sites,
                  onChanged: cubit.setFilter,
                ),
                if (!filter.isEmpty)
                  _ActiveFilters(
                    filter: filter,
                    members: members,
                    onChanged: cubit.setFilter,
                  ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: cubit.refresh,
                    child: _grid(context, state, members),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _grid(
    BuildContext context,
    RecipeBrowseState state,
    List<Member> members,
  ) {
    final loc = AppLocalizations.of(context)!;
    final household = listCubit.household;
    // Library recipes this household already copied (the copy's source names them).
    final copied = {
      ..._saved,
      for (final r in [...listCubit.recipeList, ...state.recipes])
        if (r.householdId == household.id &&
            r.source.startsWith('kitchenowl:///recipe/'))
          int.tryParse(r.source.substring('kitchenowl:///recipe/'.length)),
    };

    if (state.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.recipes.isEmpty && state.allLoaded) {
      return ListView(children: [
        const SizedBox(height: 64),
        const Icon(Icons.no_food_rounded, size: 48),
        const SizedBox(height: 16),
        Text(
          // "No recipes yet" also on the default favourites view.
          state.filter.query.isEmpty &&
                  state.filter.copyWith(source: RecipeSource.all).isEmpty &&
                  (state.filter.source == RecipeSource.all ||
                      state.filter.source == RecipeSource.mine)
              ? loc.recipeEmpty
              : loc.recipeEmptySearch,
          textAlign: TextAlign.center,
        ),
        if (!state.filter.isEmpty)
          Center(
            child: TextButton(
              onPressed: () => cubit.setFilter(state.filter.cleared()),
              child: Text(loc.recipeClearAll),
            ),
          ),
      ]);
    }

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          sliver: SliverGrid.builder(
            itemCount: state.recipes.length,
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 340,
              childAspectRatio: 0.62,
            ),
            itemBuilder: (context, i) {
              if (i == state.recipes.length - 1 && !state.allLoaded) {
                WidgetsBinding.instance
                    .addPostFrameCallback((_) => cubit.loadMore());
              }
              final recipe = state.recipes[i];
              final ours = recipe.householdId == household.id;
              final mine = ours || copied.contains(recipe.id);
              // What the filled star removes: the recipe when it is our copy,
              // else our copy of this library recipe; none for our own.
              final copy = ours
                  ? (isFavoriteCopy(recipe) ? recipe : null)
                  : listCubit.recipeList.firstWhereOrNull((r) =>
                      r.source.trim() == 'kitchenowl:///recipe/${recipe.id}');
              return RecipeCard(
                key: ValueKey(recipe.id),
                recipe: recipe,
                imageFlex: 4,
                showHousehold: !ours,
                onUpdated: () {
                  setState(_saved.clear); // a copy may have been removed
                  listCubit.refresh();
                },
                footer: _CardFooter(
                  recipe: recipe,
                  mine: mine,
                  members: members,
                  onSave: () => _save(recipe),
                  onRemove: copy == null ? null : () => _remove(copy),
                ),
              );
            },
          ),
        ),
        SliverSafeArea(
          top: false,
          sliver: SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: state.failed
                    ? FilledButton.tonal(
                        onPressed: cubit.retry,
                        child: Text(loc.recipeRetry),
                      )
                    : !state.allLoaded
                        ? const CircularProgressIndicator()
                        : const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Who in the family likes it, and "שלי" or a star that saves a library
/// recipe to the household.
class _CardFooter extends StatelessWidget {
  final Recipe recipe;
  final bool mine;
  final List<Member> members;
  final Future<void> Function() onSave;

  /// Takes our copy out of the favourites; null for a recipe we wrote.
  final Future<void> Function()? onRemove;

  const _CardFooter({
    required this.recipe,
    required this.mine,
    required this.members,
    required this.onSave,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final likers =
        members.where((m) => recipe.likedBy.contains(m.id)).take(4).toList();

    return Row(children: [
      for (final m in likers)
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 2),
          child: UserCircleAvatar(user: m, radius: 13),
        ),
      const Spacer(),
      if (mine && isShared(recipe))
        Tooltip(
          message: loc.recipeShared,
          child: const Icon(Icons.public_rounded, size: 20),
        ),
      if (mine && onRemove != null)
        LoadingIconButton(
          tooltip: loc.recipeRemoveFromMineAction,
          icon: const Icon(Icons.star_rounded, size: 28),
          onPressed: onRemove,
        )
      else if (mine)
        Chip(
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          label: Text(loc.recipeMine),
        )
      else
        LoadingIconButton(
          tooltip: loc.recipeSaveToMine,
          icon: const Icon(Icons.star_border_rounded, size: 28),
          onPressed: onSave,
        ),
    ]);
  }
}

/// The filter row: one chip per filter, each opening a sheet of big choices.
class _FilterChips extends StatelessWidget {
  final RecipeFilter filter;
  final List<Member> members;

  /// Tag names offered under "סוג"; kosher ones get their own chip.
  final List<String> tags;

  /// Websites offered under "אתר".
  final List<String> sites;
  final void Function(RecipeFilter) onChanged;

  const _FilterChips({
    required this.filter,
    required this.members,
    required this.tags,
    required this.sites,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final chips = <Widget>[
      _chip(
        context,
        label: filter.source == RecipeSource.all
            ? loc.recipeSource
            : sourceLabel(loc, filter.source),
        selected: filter.source != RecipeSource.all,
        onTap: () async {
          final picked = await _pickOne<RecipeSource>(
            context,
            title: loc.recipeSource,
            options: {
              for (final s in RecipeSource.values) s: sourceLabel(loc, s),
            },
            selected: filter.source,
            allowNone: false,
          );
          if (picked?.value != null) {
            onChanged(filter.copyWith(source: picked!.value));
          }
        },
      ),
      if (members.isNotEmpty)
        _chip(
          context,
          label: loc.recipeLikedBy,
          selected: filter.likedBy.isNotEmpty,
          onTap: () async {
            final picked = await _pickMany<int>(
              context,
              title: loc.recipeLikedBy,
              options: {for (final m in members) m.id: m.name},
              leading: {
                for (final m in members)
                  m.id: UserCircleAvatar(user: m, radius: 18),
              },
              selected: filter.likedBy,
            );
            if (picked != null) onChanged(filter.copyWith(likedBy: picked));
          },
        ),
      _chip(
        context,
        label:
            filter.time != null ? timeLabel(loc, filter.time!) : loc.recipeTime,
        selected: filter.time != null,
        onTap: () async {
          final picked = await _pickOne<RecipeTime>(
            context,
            title: loc.recipeTime,
            options: {for (final t in RecipeTime.values) t: timeLabel(loc, t)},
            selected: filter.time,
          );
          if (picked != null) {
            onChanged(filter.copyWith(time: () => picked.value));
          }
        },
      ),
      _chip(
        context,
        label: loc.recipeType,
        selected: filter.types.isNotEmpty,
        onTap: () async {
          final picked = await _pickMany<String>(
            context,
            title: loc.recipeType,
            options: {
              for (final t in tags)
                if (!kosherTags.containsValue(t)) t: t,
            },
            selected: filter.types,
          );
          if (picked != null) onChanged(filter.copyWith(types: picked));
        },
      ),
      if (sites.isNotEmpty || filter.sites.isNotEmpty)
        _chip(
          context,
          label: loc.recipeSite,
          selected: filter.sites.isNotEmpty,
          onTap: () async {
            final picked = await _pickMany<String>(
              context,
              title: loc.recipeSite,
              options: {
                for (final s in {...sites, ...filter.sites}) s: s
              },
              selected: filter.sites,
            );
            if (picked != null) onChanged(filter.copyWith(sites: picked));
          },
        ),
      // Only when some recipe carries a kosher tag: it filters on tags.
      if (filter.kosher != null || kosherTags.values.any(tags.contains))
        _chip(
          context,
          label: filter.kosher != null
              ? kosherTags[filter.kosher]!
              : loc.recipeKosher,
          selected: filter.kosher != null,
          onTap: () async {
            final picked = await _pickOne<RecipeKosher>(
              context,
              title: loc.recipeKosher,
              options: Map.of(kosherTags),
              selected: filter.kosher,
            );
            if (picked != null) {
              onChanged(filter.copyWith(kosher: () => picked.value));
            }
          },
        ),
      _chip(
        context,
        label:
            filter.sort == null ? loc.recipeSort : sortLabel(loc, filter.sort!),
        icon: Icons.swap_vert_rounded,
        selected: false,
        onTap: () async {
          final picked = await _pickOne<RecipeSort>(
            context,
            title: loc.recipeSort,
            options: {for (final s in RecipeSort.values) s: sortLabel(loc, s)},
            selected: filter.sort,
            allowNone: false,
          );
          if (picked?.value != null) {
            onChanged(filter.copyWith(sort: picked!.value));
          }
        },
      ),
    ];

    return _row(chips);
  }

  Widget _chip(
    BuildContext context, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
    IconData icon = Icons.expand_more_rounded,
  }) =>
      FilterChip(
        label: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(label),
          const SizedBox(width: 4),
          Icon(icon, size: 20),
        ]),
        labelStyle: const TextStyle(fontSize: 16),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        showCheckmark: false,
        selected: selected,
        onSelected: (_) => onTap(),
      );
}

/// The chosen filters as chips with an ✕, and "נקה הכל".
class _ActiveFilters extends StatelessWidget {
  final RecipeFilter filter;
  final List<Member> members;
  final void Function(RecipeFilter) onChanged;

  const _ActiveFilters({
    required this.filter,
    required this.members,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    Widget chip(String label, RecipeFilter without) => InputChip(
          label: Text(label),
          onDeleted: () => onChanged(without),
        );

    return _row([
      if (filter.source != RecipeSource.all)
        chip(sourceLabel(loc, filter.source),
            filter.copyWith(source: RecipeSource.all)),
      for (final m in members.where((m) => filter.likedBy.contains(m.id)))
        chip(
          '${loc.recipeLikedBy} ${m.name}',
          filter.copyWith(likedBy: {...filter.likedBy}..remove(m.id)),
        ),
      if (filter.time != null)
        chip(timeLabel(loc, filter.time!), filter.copyWith(time: () => null)),
      for (final t in filter.types)
        chip(t, filter.copyWith(types: {...filter.types}..remove(t))),
      if (filter.kosher != null)
        chip(kosherTags[filter.kosher]!, filter.copyWith(kosher: () => null)),
      for (final s in filter.sites)
        chip(s, filter.copyWith(sites: {...filter.sites}..remove(s))),
      TextButton(
        onPressed: () => onChanged(filter.cleared()),
        child: Text(loc.recipeClearAll),
      ),
    ]);
  }
}

/// A row that scrolls sideways and grows with the text size.
Widget _row(List<Widget> children) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(children: [
        for (final c in children)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: c,
          ),
      ]),
    );

String timeLabel(AppLocalizations loc, RecipeTime t) => switch (t) {
      RecipeTime.upTo30 => loc.recipeTimeUpTo30,
      RecipeTime.upTo60 => loc.recipeTimeUpTo60,
      RecipeTime.over60 => loc.recipeTimeOver60,
    };

String sourceLabel(AppLocalizations loc, RecipeSource s) => switch (s) {
      RecipeSource.all => loc.recipeSourceAll,
      RecipeSource.mine => loc.recipeMine,
      RecipeSource.library => loc.recipeSourceLibrary,
      RecipeSource.public => loc.recipeSourceCommunity,
    };

String sortLabel(AppLocalizations loc, RecipeSort s) => switch (s) {
      RecipeSort.newest => loc.recipeSortNewest,
      RecipeSort.quickest => loc.recipeSortFastest,
      RecipeSort.liked => loc.recipeSortLoved,
    };

/// A single choice. Returns null when dismissed, a box holding null for "none".
Future<({T? value})?> _pickOne<T>(
  BuildContext context, {
  required String title,
  required Map<T, String> options,
  required T? selected,
  bool allowNone = true,
}) =>
    showModalBottomSheet<({T? value})>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          _sheetTitle(context, title),
          for (final e in options.entries)
            _sheetTile(
              context,
              label: e.value,
              selected: e.key == selected,
              onTap: () => Navigator.pop(context, (value: e.key)),
            ),
          if (allowNone && selected != null)
            _sheetTile(
              context,
              label: AppLocalizations.of(context)!.recipeFilterNone,
              selected: false,
              onTap: () => Navigator.pop(context, (value: null)),
            ),
        ]),
      ),
    );

/// Several choices, confirmed with "סיום". Returns null when dismissed.
Future<Set<T>?> _pickMany<T>(
  BuildContext context, {
  required String title,
  required Map<T, String> options,
  required Set<T> selected,
  Map<T, Widget> leading = const {},
}) {
  final chosen = {...selected};
  return showModalBottomSheet<Set<T>>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          _sheetTitle(context, title),
          for (final e in options.entries)
            _sheetTile(
              context,
              label: e.value,
              leading: leading[e.key],
              selected: chosen.contains(e.key),
              onTap: () => setState(() => chosen.contains(e.key)
                  ? chosen.remove(e.key)
                  : chosen.add(e.key)),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: () => Navigator.pop(context, chosen),
              child: Text(AppLocalizations.of(context)!.done),
            ),
          ),
        ]),
      ),
    ),
  );
}

Widget _sheetTitle(BuildContext context, String title) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Text(title, style: Theme.of(context).textTheme.titleLarge),
    );

Widget _sheetTile(
  BuildContext context, {
  required String label,
  required bool selected,
  required VoidCallback onTap,
  Widget? leading,
}) =>
    ListTile(
      minTileHeight: 60,
      leading: leading,
      title: Text(label, style: const TextStyle(fontSize: 18)),
      trailing: selected
          ? Icon(Icons.check_rounded,
              color: Theme.of(context).colorScheme.primary)
          : null,
      onTap: onTap,
    );
