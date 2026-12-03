import 'dart:async';

import 'package:animations/animations.dart';
import 'package:collection/collection.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:kitchenowl/helpers/list_color.dart';
import 'package:kitchenowl/widgets/shopping_list/list_image.dart';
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
  // Name of the item added last, shown briefly above the field.
  String? _added;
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
  void _add(ShoppinglistCubit cubit, Item item, {bool stayInSearch = true}) {
    cubit.add(item, stayInSearch: stayInSearch);
    setState(() => _added = item.name);
    // Long enough for a young reader; a new add restarts it.
    _addedTimer?.cancel();
    _addedTimer = Timer(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => _added = null);
    });
  }

  void _finishAdding(ShoppinglistCubit cubit) {
    _searchFocus.unfocus();
    searchController.clear();
    cubit.search('');
  }

  Widget _buildList(ShoppinglistCubit cubit) {
    final loc = AppLocalizations.of(context)!;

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
                        child: (state is SearchShoppinglistCubitState ||
                                _searchFocus.hasFocus)
                            // Results grow up from the field, best match
                            // nearest the thumb.
                            ? CustomScrollView(
                                primary: true,
                                reverse: true,
                                slivers: [
                                  SliverItemGridList<Item>(
                                    isSearch: true,
                                    shoppingListStyle: ShoppingListStyle(
                                      listStyle: settingsState.listStyle,
                                      isList: true,
                                      gridSize: settingsState.gridSize,
                                    ),
                                    // Before anything is typed, add mode offers
                                    // the list's bought items.
                                    items: state is SearchShoppinglistCubitState
                                        ? state.result
                                        : state.selectedShoppinglist
                                                ?.recentItems ??
                                            const [],
                                    categories: state.categories,
                                    shoppingList: state.selectedShoppinglist,
                                    onRefresh: () => cubit.refresh(),
                                    selected: (item) =>
                                        item is ShoppinglistItem,
                                    isLoading:
                                        state is LoadingShoppinglistCubitState,
                                    // Rows already on the list handle their own taps.
                                    onPressed:
                                        Nullable((item) => _add(cubit, item)),
                                  ),
                                ],
                              )
                            : NestedScrollView(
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
                                          shoppingList:
                                              state.selectedShoppinglist,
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
                    );
                  },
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
                              text: loc.itemAdded(_added!),
                            ),
                    ),
                  ),
                ),
              ],
            ),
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
                      onSearch: (s) => cubit.search(s),
                      onSubmitted: () {
                        final state = cubit.state;
                        if (state is SearchShoppinglistCubitState) {
                          // Enter adds the best saved match as before; the new
                          // item row (no id, now first) only when nothing matched.
                          final first = state.result.firstWhere(
                            (e) => e.id != null,
                            orElse: () => state.result.first,
                          );
                          if (first is! ShoppinglistItem) {
                            _add(cubit, first, stayInSearch: false);
                          }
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
