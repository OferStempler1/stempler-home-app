import 'dart:async';

import 'package:animations/animations.dart';
import 'package:collection/collection.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:kitchenowl/helpers/category_color.dart';
import 'package:kitchenowl/helpers/list_color.dart';
import 'package:kitchenowl/item_icons.dart';
import 'package:kitchenowl/models/category.dart';
import 'package:kitchenowl/widgets/shopping_list/list_image.dart';
import 'package:kitchenowl/widgets/shopping_item.dart';
import 'package:kitchenowl/widgets/symbol_picker.dart';
import 'package:kitchenowl/app.dart';
import 'package:kitchenowl/cubits/household_add_update/household_update_cubit.dart';
import 'package:kitchenowl/cubits/settings_cubit.dart';
import 'package:kitchenowl/cubits/shoppinglist_cubit.dart';
import 'package:kitchenowl/enums/shoppinglist_sorting.dart';
import 'package:kitchenowl/helpers/share.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/shoppinglist.dart';
import 'package:kitchenowl/pages/settings_household/household_settings_shoppinglist_page.dart';
import 'package:kitchenowl/services/api/api_service.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/router.dart';
import 'package:kitchenowl/services/location_service.dart';
import 'package:kitchenowl/widgets/shopping_list/sliver_shopinglist_item_view.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

class ShoppinglistPage extends StatefulWidget {
  const ShoppinglistPage({super.key});

  @override
  _ShoppinglistPageState createState() => _ShoppinglistPageState();
}

class _ShoppinglistPageState extends State<ShoppinglistPage>
    with WidgetsBindingObserver {
  final TextEditingController searchController = TextEditingController();
  // "Add mode" is simply the search field having focus.
  final FocusNode _searchFocus = FocusNode();
  // What was just added, shown briefly in a card.
  String? _added;
  // Rows added in the last seconds are marked on the list.
  final _justAdded = <String, Timer>{};
  String? _scrollTo;
  Timer? _addedTimer;
  bool _checkingLocation = false;
  // The shopping list whose location the user is currently at and that was
  // already offered/switched to. Reset once the user leaves the location.
  int? _handledLocationShoppingListId;
  // The tab opens on the overview of all lists, unless the user asked to
  // come back to the last list.
  late bool _showOverview;
  late final StreamSubscription<String> _queuedAdds;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _searchFocus.addListener(() => setState(() {}));
    final cubit = BlocProvider.of<ShoppinglistCubit>(context);
    searchController.text = cubit.query;
    _queuedAdds = cubit.queuedAdds.listen((name) {
      if (!mounted) return;
      showSnackbar(
        context: context,
        width: null,
        duration: const Duration(seconds: 4),
        content: Text(AppLocalizations.of(context)!.itemQueued(name)),
      );
    });
    _showOverview =
        !BlocProvider.of<SettingsCubit>(context).state.restoreLastShoppingList;
    // "Open list" after adding a recipe's ingredients (?list=<id>).
    final listId = int.tryParse(router.state.uri.queryParameters['list'] ?? '');
    if (listId != null) {
      _showOverview = false;
      final known = cubit.state.shoppinglists[listId];
      if (known != null) {
        cubit.setShoppingList(known);
        cubit.refresh();
      } else {
        // A list made in the sheet: known once the lists are fetched again.
        cubit.refresh().then((_) {
          final list = cubit.state.shoppinglists[listId];
          if (list != null) cubit.setShoppingList(list);
        });
      }
    }
    if (BlocProvider.of<SettingsCubit>(context).state.shoppingListKeepAwake) {
      WakelockPlus.enable();
    }
    if (cubit.state.shoppinglists.isNotEmpty) {
      _checkLocation();
    } else {
      cubit.stream
          .firstWhere((state) => state.shoppinglists.isNotEmpty)
          .then((_) => _checkLocation())
          .catchError((_) {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    WakelockPlus.disable();
    searchController.dispose();
    _searchFocus.dispose();
    _addedTimer?.cancel();
    for (final t in _justAdded.values) {
      t.cancel();
    }
    _queuedAdds.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkLocation();
  }

  /// Switches to the shopping list assigned to the current location
  Future<void> _checkLocation() async {
    if (_checkingLocation || !mounted) return;
    final settings = BlocProvider.of<SettingsCubit>(context).state.location;
    if (!settings.enabled || !settings.autoSwitch) return;
    final cubit = BlocProvider.of<ShoppinglistCubit>(context);
    if (!cubit.state.shoppinglists.values
        .any((list) => list.locations.isNotEmpty)) {
      return;
    }

    _checkingLocation = true;
    try {
      final position = await LocationService.getCurrentPosition();
      if (position == null || !mounted) return;
      final match = LocationService.findShoppingListAt(
        cubit.state.shoppinglists.values,
        position.latitude,
        position.longitude,
      );
      if (match == null) {
        _handledLocationShoppingListId = null;
        return;
      }
      final (shoppingList, location) = match;
      if (shoppingList.id == _handledLocationShoppingListId) return;
      _handledLocationShoppingListId = shoppingList.id;
      if (shoppingList.id == cubit.state.selectedShoppinglistId) {
        _openList();
        return;
      }

      if (settings.confirmSwitch) {
        final confirmed = await askForConfirmation(
          context: context,
          title: Text(AppLocalizations.of(context)!.locationSwitchConfirmTitle),
          content: Text(
            AppLocalizations.of(context)!.locationSwitchConfirmContent(
              (location.name?.isNotEmpty ?? false)
                  ? location.name!
                  : shoppingList.name,
              shoppingList.name,
            ),
          ),
          confirmText: AppLocalizations.of(context)!.yes,
          confirmBackgroundColor: null,
          confirmForegroundColor: null,
        );
        if (!confirmed || !mounted) return;
        cubit.setShoppingList(shoppingList);
      } else {
        cubit.setShoppingList(shoppingList);
        showSnackbar(
          context: context,
          width: null,
          content: Text(
            AppLocalizations.of(context)!.locationSwitched(shoppingList.name),
          ),
        );
      }
    } finally {
      _checkingLocation = false;
    }
  }

  Future<void> _addShoppingList(ShoppinglistCubit cubit) async {
    final name = (await showDialog<String>(
      context: context,
      builder: (context) => TextDialog(
        title: AppLocalizations.of(context)!.shoppingListNew,
        doneText: AppLocalizations.of(context)!.add,
        hintText: AppLocalizations.of(context)!.shoppingListName,
        isInputValid: (s) => s.trim().isNotEmpty,
      ),
    ))
        ?.trim();
    if (name == null || !mounted) return;
    final icon = await showSymbolPicker(context);
    if (!await ApiService.getInstance().addShoppingList(
        cubit.household, ShoppingList(name: name, icon: icon))) {
      return;
    }
    await cubit.refresh();
    final created = cubit.state.shoppinglists.values
        .where((l) => l.name == name)
        .sortedBy<num>((l) => l.id ?? 0)
        .lastOrNull;
    if (created != null) {
      cubit.setShoppingList(created);
      _openList();
    }
  }

  void _openList() {
    if (mounted) setState(() => _showOverview = false);
  }

  Future<void> _editShoppingList(
    ShoppinglistCubit cubit,
    ShoppingList list,
  ) async {
    // Not closed: its own refreshes may still emit after the sheet is done.
    final householdCubit = HouseholdUpdateCubit(cubit.household);
    await HouseholdSettingsShoppinglistPage.showActions(
      context,
      householdCubit,
      list,
      isDefault: list.id == cubit.household.defaultShoppingList?.id,
    );
    await cubit.refresh();
  }

  void _share(ShoppingList list) => Share.shareText(
        context,
        [
          list.name,
          ...list.items.map((e) =>
              e.description.isEmpty ? e.name : "${e.name} (${e.description})"),
        ].join("\n"),
      );

  @override
  Widget build(BuildContext context) {
    final cubit = BlocProvider.of<ShoppinglistCubit>(context);

    return PopScope(
      canPop: _showOverview &&
          !_searchFocus.hasFocus &&
          searchController.text.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        // Back first leaves add mode / the search, then the list.
        if (_searchFocus.hasFocus || searchController.text.isNotEmpty) {
          _searchFocus.unfocus();
          searchController.clear();
          BlocProvider.of<ShoppinglistCubit>(context).search('');
        } else {
          setState(() => _showOverview = true);
        }
      },
      child: BlocListener<ShoppinglistCubit, ShoppinglistCubitState>(
        bloc: cubit,
        // A switch by location or by notification opens the list it picked;
        // the first load and deleting the selected list do not.
        listenWhen: (previous, current) =>
            previous.selectedShoppinglistId != null &&
            previous.selectedShoppinglistId != current.selectedShoppinglistId &&
            current.shoppinglists.containsKey(previous.selectedShoppinglistId),
        listener: (context, state) => _openList(),
        child: _showOverview ? _buildOverview(cubit) : _buildList(cubit),
      ),
    );
  }

  Widget _buildOverview(ShoppinglistCubit cubit) {
    final loc = AppLocalizations.of(context)!;
    final members = cubit.household.member ?? const [];
    final dateFormat =
        DateFormat.MMMd(Localizations.localeOf(context).toString()).add_Hm();

    return SafeArea(
      bottom: false,
      child: BlocBuilder<ShoppinglistCubit, ShoppinglistCubitState>(
        bloc: cubit,
        builder: (context, state) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: cubit.refresh,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      loc.lists,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    for (final list in state.shoppinglists.values)
                      Builder(builder: (context) {
                        final last = list.lastChange;
                        final author = last?.byName ??
                            members
                                .firstWhereOrNull((m) => m.id == last?.byId)
                                ?.name;

                        return Card(
                          color: listTint(context, list),
                          child: ListTile(
                            title: Text(
                              list.name,
                              style: TextStyle(
                                color: listAccent(context, list),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text([
                              "${list.items.length} ${loc.items}",
                              if (last != null)
                                [
                                  if (author != null)
                                    last.byName != null
                                        ? loc.changedBy(author)
                                        : loc.addedBy(author),
                                  dateFormat.format(last.at.toLocal()),
                                ].join(" · "),
                            ].join("\n")),
                            // Picture on the end side, so names line up.
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (ListImage.has(list)) ListImage(list),
                                IconButton(
                                  icon: const Icon(Icons.more_vert),
                                  onPressed: () =>
                                      _editShoppingList(cubit, list),
                                ),
                              ],
                            ),
                            onTap: () {
                              cubit.setShoppingList(list);
                              _openList();
                            },
                            onLongPress: () => _editShoppingList(cubit, list),
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: FilledButton.icon(
                onPressed: () => _addShoppingList(cubit),
                icon: const Icon(Icons.add),
                label: Text(loc.shoppingListNew),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// "+" keeps the search open so the row becomes a stepper; Enter closes it
  /// for the next item.
  /// Adds [item], empties the field for the next one and keeps typing open;
  /// the list stays in view with the new row marked.
  void _add(ShoppinglistCubit cubit, Item item) {
    final loc = AppLocalizations.of(context)!;
    final onList = item is ShoppinglistItem;
    if (!onList) cubit.add(item);
    cubit.searchLocally(''); // also drops a slower answer for the old text
    searchController.clear();
    final name = item.name;
    _justAdded[name]?.cancel();
    _justAdded[name] = Timer(const Duration(seconds: 12), () {
      if (mounted) setState(() => _justAdded.remove(name));
    });
    setState(() {
      _added = onList ? loc.itemOnList(name) : loc.itemAdded(name);
      _scrollTo = name;
    });
    // Long enough for a young reader; a new add restarts it.
    _addedTimer?.cancel();
    _addedTimer = Timer(const Duration(milliseconds: 1600), () {
      // A row too far down to be built is not scrolled to later either.
      if (mounted) {
        setState(() {
          _added = null;
          _scrollTo = null;
        });
      }
    });
  }

  /// What to offer: matches for the text, else (chips) the bought items.
  List<Item> _suggestions(ShoppinglistCubitState state, bool chips) =>
      state is SearchShoppinglistCubitState
          ? state.result
          : chips
              ? state.selectedShoppinglist?.recentItems ?? const []
              : const [];

  /// Option A: one fixed band of chips between the list and the field. It
  /// never grows; only the chips that fit in its two rows show.
  Widget _chipZone(ShoppinglistCubit cubit, ShoppinglistCubitState state) {
    final items = _suggestions(state, true);
    final scheme = Theme.of(context).colorScheme;
    const chip = 44.0, gap = 8.0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: SizedBox(
        height: chip * 2 + gap,
        child: items.isEmpty
            ? Center(
                child: Text(
                  AppLocalizations.of(context)!.addItemHint,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              )
            : Wrap(
                spacing: gap,
                runSpacing: gap,
                clipBehavior: Clip.hardEdge,
                children: [
                  for (final item in items)
                    _suggestion(cubit, item,
                        height: chip, chip: true, categories: state.categories),
                ],
              ),
      ),
    );
  }

  /// Option B: a fixed panel over the list while typing. Its height does not
  /// follow the number of matches; as many rows as fit show.
  Widget _panel(ShoppinglistCubit cubit, ShoppinglistCubitState state) {
    final items = _suggestions(state, false);
    if (!_searchFocus.hasFocus || items.isEmpty) return const SizedBox.shrink();
    const row = 56.0;

    return LayoutBuilder(builder: (context, constraints) {
      final rows = (constraints.maxHeight * 0.6 / row).floor().clamp(0, 6);
      if (rows == 0) return const SizedBox.shrink();

      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
        child: Material(
          elevation: 8,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            height: rows * row,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final item in items.take(rows))
                  _suggestion(cubit, item,
                      height: row, chip: false, categories: state.categories),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _suggestion(
    ShoppinglistCubit cubit,
    Item item, {
    required double height,
    required bool chip,
    required List<Category> categories,
  }) {
    final loc = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final style = context.read<SettingsCubit>().state.suggestionCategoryStyle;
    final onList = item is ShoppinglistItem;
    final isNew = item.id == null;
    final category = item.category;
    // Colour and label by the category; new and unknown items are marked
    // whatever the setting: new in the "new item" yellow.
    Color? background, accent;
    String tag = '';
    if (isNew) {
      final c = newItemColors(context);
      if (style != SuggestionCategoryStyle.none) {
        background = c.background;
        accent = c.accent;
      }
      tag = style == SuggestionCategoryStyle.colorAndName
          ? '${loc.itemNewShort} · ${loc.itemNoCategory}'
          : loc.itemNewShort;
    } else if (category == null) {
      if (style == SuggestionCategoryStyle.colorAndName) {
        tag = loc.itemNoCategory;
      }
    } else if (style != SuggestionCategoryStyle.none) {
      background = categoryTint(context, category, categories);
      accent = categoryColor(context, category, categories);
      if (style == SuggestionCategoryStyle.colorAndName) tag = category.name;
    }
    final description =
        item is ItemWithDescription && !onList ? item.description : '';
    final name = Text.rich(
      TextSpan(children: [
        TextSpan(text: item.name),
        if (description.isNotEmpty)
          TextSpan(
            text: ' · $description',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        // A chip has no second line: its tag follows the name.
        if (chip && tag.isNotEmpty)
          TextSpan(
            text: '  $tag',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: accent ?? scheme.onSurfaceVariant,
            ),
          ),
      ]),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: chip ? 18 : 19, fontWeight: FontWeight.w600),
    );
    final label = chip || tag.isEmpty && !onList
        ? name
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              name,
              Text(
                [tag, if (onList) loc.itemOnListShort]
                    .where((s) => s.isNotEmpty)
                    .join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  color: accent ?? scheme.onSurfaceVariant,
                ),
              ),
            ],
          );
    final icon = ItemIcons.get(item);
    final mark = onList
        ? Icon(Icons.check_rounded, size: 20, color: scheme.primary)
        : isNew
            ? Icon(Icons.add_rounded, size: 20, color: accent ?? scheme.primary)
            : null;

    return Semantics(
      button: true,
      child: Material(
        color:
            background ?? (chip ? scheme.surfaceContainerHigh : scheme.surface),
        shape: chip
            ? StadiumBorder(
                side: onList
                    ? BorderSide(color: scheme.primary, width: 2)
                    : BorderSide.none,
              )
            : null,
        child: InkWell(
          customBorder: chip ? const StadiumBorder() : null,
          onTap: () => _add(cubit, item),
          child: Container(
            height: height,
            padding: EdgeInsets.symmetric(horizontal: chip ? 14 : 16),
            decoration: chip
                ? null
                : BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: scheme.outlineVariant),
                    ),
                  ),
            child: Row(
              mainAxisSize: chip ? MainAxisSize.min : MainAxisSize.max,
              children: [
                if (mark != null) ...[mark, const SizedBox(width: 6)],
                if (icon != null) ...[
                  Icon(icon,
                      size: chip ? 20 : 24,
                      color: accent ?? scheme.onSurfaceVariant),
                  SizedBox(width: chip ? 6 : 12),
                ],
                chip ? Flexible(child: label) : Expanded(child: label),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _finishAdding(ShoppinglistCubit cubit) {
    _searchFocus.unfocus();
    searchController.clear();
    cubit.search('');
  }

  Widget _buildList(ShoppinglistCubit cubit) {
    final loc = AppLocalizations.of(context)!;
    final addStyle = context.watch<SettingsCubit>().state.addItemStyle;

    return SafeArea(
      // Keeps the bottom field clear of a floating (iOS) navigation bar.
      child: Column(
        children: [
          Expanded(
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                BlocBuilder<ShoppinglistCubit, ShoppinglistCubitState>(
                  bloc: cubit,
                  builder: (context, state) {
                    final headerRow = LeftRightWrap(
                      left: Padding(
                        padding: const EdgeInsetsDirectional.only(start: 8),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            BackButton(
                              onPressed: () =>
                                  setState(() => _showOverview = true),
                            ),
                            Flexible(
                              child: Text(
                                state.selectedShoppinglist?.name ?? "",
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge!
                                    .copyWith(
                                      color: state.selectedShoppinglist == null
                                          ? null
                                          : listAccent(context,
                                              state.selectedShoppinglist!),
                                      fontWeight: FontWeight.w600,
                                    ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (state.selectedShoppinglist != null &&
                                ListImage.has(state.selectedShoppinglist!)) ...[
                              const SizedBox(width: 8),
                              ListImage(state.selectedShoppinglist!, size: 32),
                            ],
                          ],
                        ),
                      ),
                      right: Padding(
                        padding: const EdgeInsetsDirectional.only(
                            end: 16, bottom: 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.share_rounded),
                              tooltip: AppLocalizations.of(context)!
                                  .shoppingListShare,
                              onPressed: state.selectedShoppinglist == null
                                  ? null
                                  : () => _share(state.selectedShoppinglist!),
                            ),
                            TrailingIconTextButton(
                              onPressed: cubit.incrementSorting,
                              text: state.sorting ==
                                      ShoppinglistSorting.alphabetical
                                  ? AppLocalizations.of(context)!
                                      .sortingAlphabetical
                                  : state.sorting ==
                                          ShoppinglistSorting.algorithmic
                                      ? AppLocalizations.of(context)!
                                          .sortingAlgorithmic
                                      : AppLocalizations.of(context)!.category,
                              icon: const Icon(Icons.sort),
                            ),
                          ],
                        ),
                      ),
                    );

                    // The list's colour as a band behind its name.
                    final header = state.selectedShoppinglist == null
                        ? headerRow
                        : Container(
                            margin: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                            padding: const EdgeInsets.only(top: 6),
                            decoration: BoxDecoration(
                              color: listTint(
                                  context, state.selectedShoppinglist!),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: headerRow,
                          );

                    if (state is! SearchShoppinglistCubitState &&
                        state is! LoadingShoppinglistCubitState &&
                        (state.selectedShoppinglist?.items.isEmpty ?? true) &&
                        ((state.selectedShoppinglist?.recentItems.isEmpty ??
                                true) ||
                            (App.settings.recentItemsCount == 0))) {
                      return Column(
                        children: [
                          header,
                          const Spacer(),
                          const Icon(Icons.remove_shopping_cart_rounded),
                          const SizedBox(height: 16),
                          Text(
                            AppLocalizations.of(context)!.shoppingListEmpty,
                            textAlign: TextAlign.center,
                          ),
                          const Spacer(),
                        ],
                      );
                    }
                    return BlocBuilder<SettingsCubit, SettingsState>(
                      buildWhen: (previous, current) =>
                          previous.listStyle != current.listStyle ||
                          previous.gridSize != current.gridSize,
                      builder: (context, settingsState) =>
                          PageTransitionSwitcher(
                        transitionBuilder: (
                          Widget child,
                          Animation<double> animation,
                          Animation<double> secondaryAnimation,
                        ) {
                          return SharedAxisTransition(
                            animation: animation,
                            secondaryAnimation: secondaryAnimation,
                            transitionType: SharedAxisTransitionType.vertical,
                            fillColor: Colors.transparent,
                            child: child,
                          );
                        },
                        // Adding keeps the whole list in view.
                        child: JustAdded(
                          names: _justAdded.keys.toSet(),
                          scrollTo: _scrollTo,
                          onScrolled: () => _scrollTo = null,
                          child: NestedScrollView(
                            headerSliverBuilder:
                                (context, innerBoxIsScrolled) => [
                              SliverToBoxAdapter(child: header),
                            ],
                            body: RefreshIndicator(
                              onRefresh: cubit.refresh,
                              displacement: 0,
                              child: PageTransitionSwitcher(
                                transitionBuilder: (
                                  Widget child,
                                  Animation<double> animation,
                                  Animation<double> secondaryAnimation,
                                ) {
                                  return SharedAxisTransition(
                                    animation: animation,
                                    secondaryAnimation: secondaryAnimation,
                                    transitionType:
                                        SharedAxisTransitionType.vertical,
                                    fillColor: Colors.transparent,
                                    child: child,
                                  );
                                },
                                child: CustomScrollView(
                                  key: PageStorageKey<int?>(
                                      state.selectedShoppinglistId),
                                  slivers: [
                                    SliverShopinglistItemView(
                                      shoppingListStyle: ShoppingListStyle(
                                        listStyle: settingsState.listStyle,
                                        isList: true,
                                        gridSize: settingsState.gridSize,
                                      ),
                                      categories: state.categories,
                                      isLoading: state
                                          is LoadingShoppinglistCubitState,
                                      sorting: state.sorting,
                                      shoppingList: state.selectedShoppinglist,
                                      onRecentPressed: Nullable(cubit.add),
                                      onRefresh: cubit.refresh,
                                    ),
                                    const SliverSafeArea(
                                      top: false,
                                      sliver: SliverToBoxAdapter(
                                        child: SizedBox.shrink(),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                if (addStyle == AddItemStyle.panel)
                  BlocBuilder<ShoppinglistCubit, ShoppinglistCubitState>(
                    bloc: cubit,
                    // Part of the field: a mouse press must not unfocus it first.
                    builder: (context, state) =>
                        TextFieldTapRegion(child: _panel(cubit, state)),
                  ),
                // Only a cue: taps go through to the row underneath.
                IgnorePointer(
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: _added == null
                          ? const SizedBox.shrink()
                          : _AddedCard(
                              key: ValueKey(_added),
                              text: _added!,
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Not when the keyboard leaves too little room (landscape).
          if (addStyle == AddItemStyle.chips &&
              _searchFocus.hasFocus &&
              MediaQuery.sizeOf(context).height -
                      MediaQuery.viewInsetsOf(context).bottom >
                  320)
            BlocBuilder<ShoppinglistCubit, ShoppinglistCubitState>(
              bloc: cubit,
              builder: (context, state) =>
                  TextFieldTapRegion(child: _chipZone(cubit, state)),
            ),
          // The field opens adding; while adding, סיום beside it leaves.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Row(
              children: [
                Expanded(
                  child:
                      BlocListener<ShoppinglistCubit, ShoppinglistCubitState>(
                    bloc: cubit,
                    // Only when leaving a search: a refresh that ends while the
                    // user is typing a new search must not wipe the text.
                    listenWhen: (previous, current) =>
                        previous is SearchShoppinglistCubitState &&
                        current is! SearchShoppinglistCubitState,
                    listener: (context, state) => searchController.clear(),
                    child: SearchTextField(
                      controller: searchController,
                      focusNode: _searchFocus,
                      labelText: Nullable(loc.itemAddToList),
                      large: true,
                      onChanged: cubit.searchLocally,
                      // A search typed before an add must not come back.
                      onSearch: (s) => s == searchController.text
                          ? cubit.search(s)
                          : Future.value(),
                      onSubmitted: () {
                        final state = cubit.state;
                        if (state is SearchShoppinglistCubitState &&
                            state.result.isNotEmpty) {
                          // Enter adds the best saved match as before; the new
                          // item row (no id, now first) only when nothing matched.
                          _add(
                            cubit,
                            state.result.firstWhere(
                              (e) => e.id != null,
                              orElse: () => state.result.first,
                            ),
                          );
                        } else {
                          cubit.search(searchController.text);
                        }
                      },
                    ),
                  ),
                ),
                if (_searchFocus.hasFocus) ...[
                  const SizedBox(width: 8),
                  // Part of the field's tap region: a mouse press must not
                  // unfocus (and remove) the button before it is clicked.
                  TextFieldTapRegion(
                    child: FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(56, 56),
                      ),
                      onPressed: () => _finishAdding(cubit),
                      icon: const Icon(Icons.check_rounded),
                      label: Text(loc.done),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "<item> added" card floating above the add field.
class _AddedCard extends StatelessWidget {
  final String text;

  const _AddedCard({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Material(
      color: scheme.inverseSurface,
      elevation: 4,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle_rounded, color: scheme.inversePrimary),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                text,
                style: Theme.of(context).textTheme.titleMedium!.copyWith(
                      color: scheme.onInverseSurface,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
