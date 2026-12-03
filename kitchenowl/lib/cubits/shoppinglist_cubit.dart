import 'dart:async';

import 'package:collection/collection.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kitchenowl/enums/shoppinglist_sorting.dart';
import 'package:kitchenowl/helpers/item_name.dart';
import 'package:kitchenowl/helpers/item_search.dart';
import 'package:kitchenowl/helpers/default_units.dart';
import 'package:kitchenowl/models/category.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/shoppinglist.dart';
import 'package:kitchenowl/services/api/api_service.dart';
import 'package:kitchenowl/services/location_service.dart';
import 'package:kitchenowl/services/storage/storage.dart';
import 'package:kitchenowl/services/storage/transaction_storage.dart';
import 'package:kitchenowl/services/transactions/category.dart';
import 'package:kitchenowl/services/transactions/shoppinglist.dart';
import 'package:kitchenowl/services/transaction_handler.dart';

class ShoppinglistCubit extends Cubit<ShoppinglistCubitState> {
  final Household household;
  Future<void>? _refreshThread;
  String? _refreshCurrentQuery;
  // Only the newest refresh may emit; an older one fetched stale lists.
  int _refreshGen = 0;

  /// Names of items that could not reach the server and wait in the queue.
  final _queued = StreamController<String>.broadcast();
  Stream<String> get queuedAdds => _queued.stream;
  Timer? _periodicRefreshTimer;
  Connection? _lastConnectionState;

  String get query => (state is SearchShoppinglistCubitState)
      ? (state as SearchShoppinglistCubitState).query
      : "";

  ShoppinglistCubit(this.household)
      : super(const LoadingShoppinglistCubitState()) {
    PreferenceStorage.getInstance().readInt(key: 'itemSorting').then((i) {
      if (i != null && state.sorting.index != i) {
        setSorting(
          ShoppinglistSorting.values[i % ShoppinglistSorting.values.length],
          false,
        );
      }
    });
    _initialLoad();
    refresh();
    ApiService.getInstance().onShoppinglistAdd(onShoppinglistAdd);
    ApiService.getInstance().onShoppinglistUpdate(onShoppinglistUpdate);
    ApiService.getInstance().onShoppinglistDelete(onShoppinglistDelete);
    ApiService.getInstance().onShoppinglistItemAdd(onShoppinglistItemAdd);
    ApiService.getInstance().onShoppinglistItemRemove(onShoppinglistItemRemove);
    LocationService.requestedShoppingList
        .addListener(_handleRequestedShoppingList);

    // Refresh data when connection state transitions to authenticated
    _lastConnectionState = ApiService.getInstance().connectionStatus;
    ApiService.getInstance().addListener(_onConnectionChange);

    // Periodic refresh as fallback for missed WebSocket events
    _periodicRefreshTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) {
        if (ApiService.getInstance().isAuthenticated()) {
          refresh();
        }
      },
    );
  }

  void _onConnectionChange() {
    final current = ApiService.getInstance().connectionStatus;
    if (current == Connection.authenticated &&
        _lastConnectionState != Connection.authenticated) {
      refresh();
    }
    _lastConnectionState = current;
  }

  @override
  Future<void> close() async {
    _periodicRefreshTimer?.cancel();
    _queued.close();
    ApiService.getInstance().removeListener(_onConnectionChange);
    ApiService.getInstance().offShoppinglistAdd(onShoppinglistAdd);
    ApiService.getInstance().offShoppinglistUpdate(onShoppinglistUpdate);
    ApiService.getInstance().offShoppinglistDelete(onShoppinglistDelete);
    ApiService.getInstance().offShoppinglistItemAdd(onShoppinglistItemAdd);
    ApiService.getInstance()
        .offShoppinglistItemRemove(onShoppinglistItemRemove);
    LocationService.requestedShoppingList
        .removeListener(_handleRequestedShoppingList);
    super.close();
  }

  void _handleRequestedShoppingList() {
    final request = LocationService.requestedShoppingList.value;
    if (request == null || request.householdId != household.id) return;
    final shoppingList = state.shoppinglists[request.shoppingListId];
    // Not loaded yet, will be handled after the next load
    if (shoppingList == null) return;
    LocationService.requestedShoppingList.value = null;
    setShoppingList(shoppingList);
  }

  void onShoppinglistAdd(dynamic data) {
    refresh();
  }

  void onShoppinglistUpdate(dynamic data) {
    refresh();
  }

  void onShoppinglistDelete(dynamic data) {
    refresh();
  }

  void onShoppinglistItemAdd(dynamic data) {
    final item = ShoppinglistItem.fromJson(data["item"]);
    TransactionHandler.getInstance().runTransaction(
      TransactionShoppingListAddItem(
        household: household,
        shoppinglist: ShoppingList.fromJson(data["shoppinglist"]),
        item: item,
      ),
      forceOffline: true,
      saveTransaction: false,
    );
    addLocally(
      ShoppinglistItem.fromJson(data["item"]),
      data["shoppinglist"]["id"],
    );
  }

  void onShoppinglistItemRemove(dynamic data) {
    final item = ShoppinglistItem.fromJson(data["item"]);
    TransactionHandler.getInstance().runTransaction(
      TransactionShoppingListRemoveItem(
        household: household,
        shoppinglist: ShoppingList.fromJson(data["shoppinglist"]),
        item: item,
      ),
      forceOffline: true,
      saveTransaction: false,
    );
    removeLocally(item, shoppinglistId: data["shoppinglist"]["id"]);
  }

  /// The text last typed; a slower answer for older text is not shown.
  String? _typedQuery;

  /// Network search, debounced by the field. A search reuses the lists and
  /// categories already loaded instead of fetching them per keystroke.
  Future<void> search(String query) {
    _typedQuery = query;

    return refresh(query: query, refetch: query.isEmpty);
  }

  /// Items already in memory: on the lists, bought, and in the last result.
  Iterable<Item> _knownItems() {
    final state = this.state;

    return [
      ...state.shoppinglists.values
          .expand<Item>((l) => [...l.items, ...l.recentItems]),
      if (state is SearchShoppinglistCubitState) ...state.result,
    ];
  }

  /// Instant search on every keystroke, from what is already in memory.
  void searchLocally(String query) {
    _typedQuery = query;
    final state = this.state;
    final q = splitQuery(query, known: _knownItems());
    if (q.name.isEmpty) {
      if (state is SearchShoppinglistCubitState) {
        emit(state.toStateWithoutSearch());
      }
      return;
    }
    final key = normalizeItemName(q.name);
    final local = state.shoppinglists.values
        .expand<Item>((l) => [...l.items, ...l.recentItems])
        .where((e) => normalizeItemName(e.name).contains(key));
    emit(SearchShoppinglistCubitState(
      shoppinglists: state.shoppinglists,
      selectedShoppinglistId: state.selectedShoppinglistId,
      result: searchResult(
        q.name,
        q.description,
        previous:
            state is SearchShoppinglistCubitState ? state.result : const [],
        found: local,
        onList: state.selectedShoppinglist?.items ?? const [],
      ),
      query: query,
      categories: state.categories,
      sorting: state.sorting,
      selectedListItems: state.selectedListItems,
    ));
  }

  /// Adds [item]. With [stayInSearch] the search stays open and its row turns
  /// into the amount stepper; otherwise the search closes.
  Future<void> add(Item item, {bool stayInSearch = false}) async {
    final _state = state;
    // An item added bare gets the unit the family last used for it: once it
    // is on the list it leaves the history, so this is the only chance.
    if (item is! ItemWithDescription || item.description.isEmpty) {
      final unit = previousUnit(
        item,
        _state.shoppinglists.values.expand((l) => l.recentItems),
      );
      if (unit != null) {
        item = ItemWithDescription.fromItem(item: item, description: '1 $unit');
      }
    }
    addLocally(ShoppinglistItem.fromItem(item: item));
    // From the state after addLocally: the one read above lacks the item.
    final added = state;
    if (added is SearchShoppinglistCubitState && !stayInSearch) {
      emit(added.toStateWithoutSearch());
    }
    if (_state.selectedShoppinglist == null) return;
    await TransactionHandler.getInstance()
        .runTransaction(TransactionShoppingListAddItem(
      household: household,
      shoppinglist: _state.selectedShoppinglist!,
      item: item,
    ));
    final name = item.name;
    if ((await TransactionStorage.getInstance().readTransactions()).any(
        (t) => t is TransactionShoppingListAddItem && t.item.name == name)) {
      if (!_queued.isClosed) _queued.add(name);
    }
    // A refresh already running fetched the lists before this add. A search
    // still open reloads with its text, so the new row gets its server id.
    final now = state;
    await refresh(
      // The newest typed text, so a search typed meanwhile is not dropped.
      query:
          now is SearchShoppinglistCubitState ? (_typedQuery ?? now.query) : '',
      fresh: true,
    );
  }

  void addLocally(ShoppinglistItem item, [int? shoppinglistId]) {
    final _state = state;
    shoppinglistId ??= _state.selectedShoppinglist?.id;
    if (shoppinglistId == null) return;
    final shoppinglist = _state.shoppinglists[shoppinglistId];
    if (shoppinglist == null) return;

    final l = List.of(shoppinglist.items);
    // Items added a moment ago have no id: only a real id may match.
    l.removeWhere(
        (e) => (item.id != null && e.id == item.id) || e.name == item.name);
    l.add(item);
    ShoppinglistSorting.sortShoppinglistItems(l, state.sorting);
    final recent = List.of(shoppinglist.recentItems);
    recent.removeWhere((e) => e.name == item.name);
    if (_state is SearchShoppinglistCubitState) {
      final result = List.of(_state.result);
      // A new item has no id yet: its row is found by name.
      final index = result.indexWhere((e) => item.id != null
          ? e.id == item.id
          : normalizeItemName(e.name) == normalizeItemName(item.name));
      if (index >= 0) {
        result.removeAt(index);
        result.insert(
          index,
          item,
        );
      }
      emit(_state.copyWith(
        shoppinglists: _replaceAndUpdateShoppingLists(_state.shoppinglists,
            shoppinglist.copyWith(items: l, recentItems: recent)),
        result: result,
      ));
    } else {
      emit(state.copyWith(
        shoppinglists: _replaceAndUpdateShoppingLists(_state.shoppinglists,
            shoppinglist.copyWith(items: l, recentItems: recent)),
      ));
    }
  }

  Future<void> remove(ShoppinglistItem item) async {
    final _state = state;
    removeLocally(item);
    if (!await TransactionHandler.getInstance()
        .runTransaction(TransactionShoppingListRemoveItem(
      household: household,
      shoppinglist: _state.selectedShoppinglist!,
      item: item,
    ))) {
      await refresh();
    }
  }

  /// Takes [item] off the list without it showing as bought.
  Future<void> delete(ShoppinglistItem item) async {
    final list = state.selectedShoppinglist;
    if (list == null) return;
    removeLocally(item, deleted: true);
    if (!await TransactionHandler.getInstance()
        .runTransaction(TransactionShoppingListRemoveItem(
      household: household,
      shoppinglist: list,
      item: item,
      deleted: true,
    ))) {
      await refresh();
    }
  }

  void removeLocally(
    ShoppinglistItem item, {
    int? shoppinglistId,
    bool deleted = false,
  }) {
    final _state = state;
    shoppinglistId ??= _state.selectedShoppinglist?.id;
    if (shoppinglistId == null) return;
    final shoppinglist = _state.shoppinglists[shoppinglistId];
    if (shoppinglist == null) return;

    final l = List.of(shoppinglist.items);
    l.removeWhere((e) => e.name == item.name);
    final recent = List.of(shoppinglist.recentItems);
    if (!deleted) {
      recent.removeWhere((e) => e.name == item.name);
      recent.insert(0, ItemWithDescription.fromItem(item: item));
    }
    if (_state is SearchShoppinglistCubitState) {
      final result = List.of(_state.result);
      final index = result.indexOf(item);
      if (index >= 0) {
        result.removeAt(index);
        result.insert(
          index,
          ItemWithDescription.fromItem(
            item: item,
            description: item.description,
          ),
        );
      }
      emit(_state.copyWith(
          shoppinglists: _replaceAndUpdateShoppingLists(_state.shoppinglists,
              shoppinglist.copyWith(items: l, recentItems: recent)),
          result: result));
    } else {
      emit(state.copyWith(
        shoppinglists: _replaceAndUpdateShoppingLists(_state.shoppinglists,
            shoppinglist.copyWith(items: l, recentItems: recent)),
      ));
    }
  }

  void incrementSorting() {
    setSorting(ShoppinglistSorting
        .values[(state.sorting.index + 1) % ShoppinglistSorting.values.length]);
  }

  void setSorting(ShoppinglistSorting sorting, [bool savePreference = true]) {
    if (state is! SearchShoppinglistCubitState &&
        state.selectedShoppinglist != null &&
        state.selectedShoppinglist?.items != const []) {
      state.shoppinglists.forEach((_, l) =>
          ShoppinglistSorting.sortShoppinglistItems(l.items, sorting));
    }
    if (savePreference) {
      PreferenceStorage.getInstance()
          .writeInt(key: 'itemSorting', value: sorting.index);
    }
    emit(state.copyWith(sorting: sorting));
  }

  void setShoppingList(ShoppingList shoppingList) {
    if (shoppingList.id != null) {
      PreferenceStorage.getInstance().writeInt(
        key: 'selectedShoppinglist',
        value: shoppingList.id!,
      );
    }
    emit(state.copyWith(
      selectedListItems:
          shoppingList.id != state.selectedShoppinglistId ? [] : null,
      selectedShoppinglistId: shoppingList.id,
    ));
  }

  Future<void> refresh({
    String? query,
    bool refetch = true,
    bool fresh = false,
  }) {
    final state = this.state;
    // A search still in flight is newer than the query in the current state
    query ??= _refreshThread != null
        ? _refreshCurrentQuery
        : (state is SearchShoppinglistCubitState ? state.query : null);
    if (_refreshThread != null && (fresh || query != _refreshCurrentQuery)) {
      _refreshCurrentQuery = query;
      _refreshThread = _refresh(query, refetch);
    }
    if (_refreshThread == null) {
      _refreshCurrentQuery = query;
      _refreshThread = _refresh(query, refetch);
    }

    return _refreshThread!;
  }

  Future<Map<int, ShoppingList>> fetchShoppingLists(
      [bool forceOffline = false]) async {
    final shoppingLists = await TransactionHandler.getInstance()
        .runTransaction(
          TransactionShoppingListGet(household: household),
          forceOffline: forceOffline,
        )
        .then((lists) => Map.fromEntries(lists
            .map((e) => e.id != null ? MapEntry(e.id!, e) : null)
            .nonNulls));

    // Adds still waiting in the offline queue stay visible until sent.
    for (final t in await TransactionStorage.getInstance().readTransactions()) {
      if (t is! TransactionShoppingListAddItem ||
          t.household.id != household.id) {
        continue;
      }
      final items = shoppingLists[t.shoppinglist.id]?.items;
      if (items == null || items.any((e) => e.name == t.item.name)) continue;
      items.add(ShoppinglistItem.fromItem(item: t.item));
    }

    shoppingLists.forEach((_, l) =>
        ShoppinglistSorting.sortShoppinglistItems(l.items, state.sorting));
    if (!forceOffline && shoppingLists.isNotEmpty) {
      LocationService.syncGeofences(household, shoppingLists.values);
    }

    return shoppingLists;
  }

  Future<List<Category>> fetchCategories([bool forceOffline = false]) {
    return TransactionHandler.getInstance().runTransaction(
      TransactionCategoriesGet(household: household),
      forceOffline: forceOffline,
    );
  }

  Future<void> _initialLoad() async {
    final shoppingLists = await fetchShoppingLists(true);

    ShoppingList? shoppingList = state.selectedShoppinglist;
    if (await PreferenceStorage.getInstance()
            .readBool(key: "restoreLastShoppingList") ??
        true) {
      int? id = await PreferenceStorage.getInstance()
          .readInt(key: "selectedShoppinglist");
      if (id != null) {
        shoppingList ??=
            shoppingLists.values.firstWhereOrNull((s) => s.id == id);
      }
    }
    shoppingList ??= shoppingLists.values.firstOrNull;

    if (shoppingList == null) return;

    Future<List<Category>> categories = fetchCategories(true);

    final resState = LoadingShoppinglistCubitState(
      shoppinglists: shoppingLists,
      selectedShoppinglistId: shoppingList.id,
      categories: await categories,
      sorting: state.sorting,
      selectedListItems: state.selectedListItems
          .map((e) =>
              shoppingList!.items.firstWhereOrNull((item) => item.id == e.id))
          .nonNulls
          .toList(),
    );

    if (state is LoadingShoppinglistCubitState) {
      emit(resState);
      _handleRequestedShoppingList();
    }
  }

  Future<void> _refresh([String? query, bool refetch = true]) async {
    final gen = ++_refreshGen;
    // Get required information
    late ShoppinglistCubitState resState;
    if (state.selectedShoppinglistId == null ||
        (state.selectedShoppinglist?.items.isEmpty ?? true) &&
            (state.selectedShoppinglist?.recentItems.isEmpty ?? true) &&
            (query == null || query.isEmpty)) {
      emit(LoadingShoppinglistCubitState(
        selectedShoppinglistId: state.selectedShoppinglistId,
        shoppinglists: state.shoppinglists,
        sorting: state.sorting,
        categories: state.categories,
        selectedListItems: state.selectedListItems,
      ));
    }

    final reuse = !refetch && query != null && query.isNotEmpty;
    // Resend queued changes whenever the lists are fetched again.
    if (!reuse) await TransactionHandler.getInstance().runOpenTransactions();
    final shoppingLists =
        reuse ? state.shoppinglists : await fetchShoppingLists();

    int? selectedShoppinglistId = state.selectedShoppinglistId;
    if (selectedShoppinglistId != null &&
        !shoppingLists.containsKey(selectedShoppinglistId)) {
      selectedShoppinglistId = null;
    }
    selectedShoppinglistId ??= shoppingLists.values.firstOrNull?.id;

    if (selectedShoppinglistId == null) return;

    final shoppinglist = shoppingLists[selectedShoppinglistId];

    Future<List<Category>> categories =
        reuse ? Future.value(state.categories) : fetchCategories();

    if (query != null && query.isNotEmpty) {
      var q = splitQuery(query, known: _knownItems());
      final found = await TransactionHandler.getInstance().runTransaction(
        TransactionShoppingListSearchItem(household: household, query: q.name),
      );
      // The server may know an item named like the whole text ("... 1.5").
      q = splitQuery(query, known: [..._knownItems(), ...found]);
      final current = state;
      final loadedItems = searchResult(
        q.name,
        q.description,
        // Rows already shown for this text keep their place.
        previous:
            current is SearchShoppinglistCubitState && current.query == query
                ? current.result
                : const [],
        found: found,
        onList: shoppinglist?.items ?? const [],
      );
      resState = SearchShoppinglistCubitState(
        shoppinglists: shoppingLists,
        selectedShoppinglistId: selectedShoppinglistId,
        result: loadedItems,
        query: query,
        categories: await categories,
        sorting: state.sorting,
        selectedListItems: state.selectedListItems
            .map((e) =>
                shoppinglist?.items.firstWhereOrNull((item) => item.id == e.id))
            .nonNulls
            .toList(),
      );
    } else {
      resState = ShoppinglistCubitState(
        shoppinglists: shoppingLists,
        selectedShoppinglistId: selectedShoppinglistId,
        categories: await categories,
        sorting: state.sorting,
        selectedListItems: state.selectedListItems
            .map((e) =>
                shoppinglist?.items.firstWhereOrNull((item) => item.id == e.id))
            .nonNulls
            .toList(),
      );
    }
    if (gen == _refreshGen) {
      _refreshThread = null;
      // While a search is shown, only an answer for the text now in the
      // field may replace it (also keeps a plain refresh from ending it).
      final typed = _typedQuery;
      // An answer for text no longer in the field is dropped (an add may
      // have emptied it meanwhile).
      final stale = query != null && query.isNotEmpty && query != typed;
      final searching = state is SearchShoppinglistCubitState &&
          typed != null &&
          typed.isNotEmpty;
      if (!stale && (!searching || query == typed)) {
        emit(resState);
        _handleRequestedShoppingList();
      }
    }
  }

  Map<int, ShoppingList> _replaceAndUpdateShoppingLists(
      Map<int, ShoppingList> shoppinglists, ShoppingList shoppingList) {
    if (shoppingList.id == null) return shoppinglists;

    final res = Map.of(shoppinglists);
    res[shoppingList.id!] = shoppingList;
    return res;
  }
}

class ShoppinglistCubitState extends Equatable {
  final Map<int, ShoppingList> shoppinglists;
  final int? selectedShoppinglistId;
  final List<Category> categories;
  final ShoppinglistSorting sorting;
  final List<ShoppinglistItem> selectedListItems;
  final ShoppingList? _selectedShoppinglist;

  const ShoppinglistCubitState._({
    this.shoppinglists = const {},
    this.categories = const [],
    this.sorting = ShoppinglistSorting.alphabetical,
    this.selectedListItems = const [],
    this.selectedShoppinglistId = null,
  }) : this._selectedShoppinglist = null;

  ShoppinglistCubitState({
    this.shoppinglists = const {},
    required this.selectedShoppinglistId,
    this.categories = const [],
    this.sorting = ShoppinglistSorting.alphabetical,
    this.selectedListItems = const [],
  }) : _selectedShoppinglist = shoppinglists[selectedShoppinglistId];

  ShoppingList? get selectedShoppinglist => _selectedShoppinglist;

  ShoppinglistCubitState copyWith({
    Map<int, ShoppingList>? shoppinglists,
    int? selectedShoppinglistId,
    List<Category>? categories,
    ShoppinglistSorting? sorting,
    List<ShoppinglistItem>? selectedListItems,
  }) =>
      ShoppinglistCubitState(
        shoppinglists: shoppinglists ?? this.shoppinglists,
        selectedShoppinglistId:
            selectedShoppinglistId ?? this.selectedShoppinglistId,
        categories: categories ?? this.categories,
        sorting: sorting ?? this.sorting,
        selectedListItems: selectedListItems ?? this.selectedListItems,
      );

  @override
  List<Object?> get props => [
        shoppinglists,
        selectedShoppinglistId,
        categories,
        sorting,
        selectedListItems,
      ];
}

class LoadingShoppinglistCubitState extends ShoppinglistCubitState {
  const LoadingShoppinglistCubitState({
    super.sorting,
    super.selectedShoppinglistId,
    super.shoppinglists,
    super.categories,
    super.selectedListItems,
  }) : super._();

  @override
  ShoppinglistCubitState copyWith({
    Map<int, ShoppingList>? shoppinglists,
    int? selectedShoppinglistId,
    List<ShoppinglistItem>? listItems,
    List<ItemWithDescription>? recentItems,
    List<Category>? categories,
    ShoppinglistSorting? sorting,
    List<ShoppinglistItem>? selectedListItems,
  }) =>
      LoadingShoppinglistCubitState(
        sorting: sorting ?? this.sorting,
        shoppinglists: shoppinglists ?? this.shoppinglists,
        selectedShoppinglistId:
            selectedShoppinglistId ?? this.selectedShoppinglistId,
        categories: categories ?? this.categories,
        selectedListItems: selectedListItems ?? this.selectedListItems,
      );
}

class SearchShoppinglistCubitState extends ShoppinglistCubitState {
  final String query;
  final List<Item> result;

  SearchShoppinglistCubitState({
    super.shoppinglists = const {},
    required super.selectedShoppinglistId,
    super.categories = const [],
    super.sorting = ShoppinglistSorting.alphabetical,
    this.query = "",
    this.result = const [],
    super.selectedListItems,
  });

  @override
  ShoppinglistCubitState copyWith({
    Map<int, ShoppingList>? shoppinglists,
    int? selectedShoppinglistId,
    List<Category>? categories,
    ShoppinglistSorting? sorting,
    List<Item>? result,
    List<ShoppinglistItem>? selectedListItems,
  }) =>
      SearchShoppinglistCubitState(
        shoppinglists: shoppinglists ?? this.shoppinglists,
        selectedShoppinglistId:
            selectedShoppinglistId ?? this.selectedShoppinglistId,
        sorting: sorting ?? this.sorting,
        categories: categories ?? this.categories,
        query: query,
        result: result ?? this.result,
        selectedListItems: selectedListItems ?? this.selectedListItems,
      );

  ShoppinglistCubitState toStateWithoutSearch() => ShoppinglistCubitState(
        shoppinglists: shoppinglists,
        selectedShoppinglistId:
            selectedShoppinglistId ?? this.selectedShoppinglistId,
        sorting: sorting,
        categories: categories,
        selectedListItems: selectedListItems,
      );

  @override
  List<Object?> get props => super.props + [result, query];
}
