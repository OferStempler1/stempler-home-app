import 'package:device_info_plus/device_info_plus.dart';
import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kitchenowl/config.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/services/location_service.dart';
import 'package:kitchenowl/services/storage/storage.dart';
import 'package:package_info_plus/package_info_plus.dart';

class SettingsCubit extends Cubit<SettingsState> {
  SettingsCubit() : super(const SettingsState()) {
    load();
  }

  Future<void> load() async {
    final themeModeIndex =
        PreferenceStorage.getInstance().readInt(key: 'themeMode');
    final dynamicAccentColor =
        PreferenceStorage.getInstance().readBool(key: 'dynamicAccentColor');
    final gridSize = PreferenceStorage.getInstance().readInt(key: 'gridSize');
    final listStyle = PreferenceStorage.getInstance().readInt(key: 'listStyle');
    final addItemStyle =
        PreferenceStorage.getInstance().readInt(key: 'addItemStyle');
    final suggestionCategoryStyle =
        PreferenceStorage.getInstance().readInt(key: 'suggestionCategoryStyle');
    final recentItemsCount =
        PreferenceStorage.getInstance().readInt(key: 'recentItemsCount');
    final accentColor =
        PreferenceStorage.getInstance().readInt(key: 'accentColor');
    final recentItemsCategorize =
        PreferenceStorage.getInstance().readBool(key: 'recentItemsCategorize');
    final restoreLastShoppingList = PreferenceStorage.getInstance()
        .readBool(key: 'restoreLastShoppingList');
    final shoppingListKeepAwake =
        PreferenceStorage.getInstance().readBool(key: 'shoppingListKeepAwake');
    final advancedRecipesControl =
        PreferenceStorage.getInstance().readBool(key: 'advancedRecipesControl');

    final locationSettings = LocationService.readSettings();

    Config.deviceInfo = DeviceInfoPlugin().deviceInfo;
    Config.packageInfo = PackageInfo.fromPlatform();

    ThemeMode themeMode = ThemeMode.system;
    if (await themeModeIndex != null) {
      themeMode = ThemeMode.values[(await themeModeIndex)!];
    }

    emit(SettingsState(
      themeMode: themeMode,
      dynamicAccentColor: await dynamicAccentColor ?? false,
      gridSize: (await gridSize) != null
          ? GridSize.values[(await gridSize)!]
          : GridSize.normal,
      listStyle: (await listStyle) != null
          ? ListStyle.values[(await listStyle)!]
          : ListStyle.cards,
      addItemStyle:
          AddItemStyle.values.elementAtOrNull(await addItemStyle ?? 0) ??
              AddItemStyle.chips,
      suggestionCategoryStyle: SuggestionCategoryStyle.values
              .elementAtOrNull(await suggestionCategoryStyle ?? 1) ??
          SuggestionCategoryStyle.color,
      recentItemsCount: await recentItemsCount ?? 9,
      accentColor:
          (await accentColor) != null ? Color((await accentColor)!) : null,
      recentItemsCategorize: await recentItemsCategorize ?? false,
      restoreLastShoppingList: await restoreLastShoppingList ?? true,
      shoppingListKeepAwake: await shoppingListKeepAwake ?? false,
      advancedRecipesControl: await advancedRecipesControl ?? false,
      location: await locationSettings,
    ));
  }

  void setTheme(ThemeMode themeMode) {
    PreferenceStorage.getInstance()
        .writeInt(key: 'themeMode', value: themeMode.index);
    emit(state.copyWith(themeMode: themeMode));
  }

  void setUseDynamicAccentColor(bool dynamicAccentColor) {
    PreferenceStorage.getInstance()
        .writeBool(key: 'dynamicAccentColor', value: dynamicAccentColor);
    emit(state.copyWith(dynamicAccentColor: dynamicAccentColor));
  }

  void setGridSize(GridSize gridSize) {
    PreferenceStorage.getInstance()
        .writeInt(key: 'gridSize', value: gridSize.index);
    emit(state.copyWith(gridSize: gridSize));
  }

  void setListStyle(ListStyle listStyle) {
    PreferenceStorage.getInstance()
        .writeInt(key: 'listStyle', value: listStyle.index);
    emit(state.copyWith(listStyle: listStyle));
  }

  void setAddItemStyle(AddItemStyle addItemStyle) {
    PreferenceStorage.getInstance()
        .writeInt(key: 'addItemStyle', value: addItemStyle.index);
    emit(state.copyWith(addItemStyle: addItemStyle));
  }

  void setSuggestionCategoryStyle(SuggestionCategoryStyle style) {
    PreferenceStorage.getInstance()
        .writeInt(key: 'suggestionCategoryStyle', value: style.index);
    emit(state.copyWith(suggestionCategoryStyle: style));
  }

  void setRecentItemsCount(int recentItemsCount) {
    if (recentItemsCount >= 0) {
      PreferenceStorage.getInstance()
          .writeInt(key: 'recentItemsCount', value: recentItemsCount);
      emit(state.copyWith(recentItemsCount: recentItemsCount));
    }
  }

  void setAccentColor(Color? accentColor) {
    accentColor = accentColor?.withAlpha(255);
    if (accentColor != null) {
      PreferenceStorage.getInstance()
          .writeInt(key: 'accentColor', value: accentColor.value);
    } else {
      PreferenceStorage.getInstance().delete(key: 'accentColor');
    }
    emit(state.copyWith(accentColor: Nullable(accentColor)));
  }

  void setRecentItemsCategorize(bool recentItemsCategorize) {
    PreferenceStorage.getInstance().writeBool(
      key: 'recentItemsCategorize',
      value: recentItemsCategorize,
    );
    emit(state.copyWith(recentItemsCategorize: recentItemsCategorize));
  }

  void setRestoreLastShoppinglist(bool restoreLastShoppingList) {
    PreferenceStorage.getInstance().writeBool(
      key: 'restoreLastShoppingList',
      value: restoreLastShoppingList,
    );
    emit(state.copyWith(restoreLastShoppingList: restoreLastShoppingList));
  }

  void setShoppingListKeepAwake(bool shoppingListKeepAwake) {
    PreferenceStorage.getInstance().writeBool(
      key: 'shoppingListKeepAwake',
      value: shoppingListKeepAwake,
    );
    emit(state.copyWith(shoppingListKeepAwake: shoppingListKeepAwake));
  }

  /// Enables location based shopping lists. Returns false if the location
  /// permission was not granted.
  Future<bool> setLocationEnabled(bool enabled) async {
    if (enabled) {
      final granted = await LocationService.requestPermission(
        background:
            LocationService.isGeofencingSupported && state.location.notify,
      );
      if (!granted) return false;
      if (state.location.notify) {
        await LocationService.requestNotificationPermission();
      }
    }
    await PreferenceStorage.getInstance()
        .writeBool(key: LocationService.prefEnabled, value: enabled);
    emit(state.copyWith(location: state.location.copyWith(enabled: enabled)));
    await LocationService.syncGeofencesFromCache();

    return true;
  }

  Future<void> setLocationNotify(bool notify) async {
    if (notify) {
      await LocationService.requestPermission(background: true);
      await LocationService.requestNotificationPermission();
    }
    await PreferenceStorage.getInstance()
        .writeBool(key: LocationService.prefNotify, value: notify);
    emit(state.copyWith(location: state.location.copyWith(notify: notify)));
    await LocationService.syncGeofencesFromCache();
  }

  void setLocationNotifyOncePerVisit(bool value) {
    PreferenceStorage.getInstance()
        .writeBool(key: LocationService.prefNotifyOncePerVisit, value: value);
    emit(state.copyWith(
      location: state.location.copyWith(notifyOncePerVisit: value),
    ));
  }

  void setLocationIgnoreEmptyLists(bool value) {
    PreferenceStorage.getInstance()
        .writeBool(key: LocationService.prefIgnoreEmptyLists, value: value);
    emit(state.copyWith(
      location: state.location.copyWith(ignoreEmptyLists: value),
    ));
  }

  void setLocationAutoSwitch(bool value) {
    PreferenceStorage.getInstance()
        .writeBool(key: LocationService.prefAutoSwitch, value: value);
    emit(state.copyWith(location: state.location.copyWith(autoSwitch: value)));
  }

  void setLocationConfirmSwitch(bool value) {
    PreferenceStorage.getInstance()
        .writeBool(key: LocationService.prefConfirmSwitch, value: value);
    emit(state.copyWith(
      location: state.location.copyWith(confirmSwitch: value),
    ));
  }

  Future<void> setShoppingListLocationMuted(
    int shoppingListId,
    bool muted,
  ) async {
    await LocationService.setShoppingListMuted(shoppingListId, muted);
    final ids = Set.of(state.location.mutedShoppingLists);
    muted ? ids.add(shoppingListId) : ids.remove(shoppingListId);
    emit(state.copyWith(
      location: state.location.copyWith(mutedShoppingLists: ids),
    ));
    await LocationService.syncGeofencesFromCache();
  }

  void setAdvancedRecipesControl(bool advancedRecipesControl) {
    PreferenceStorage.getInstance().writeBool(
      key: 'advancedRecipesControl',
      value: advancedRecipesControl,
    );
    emit(state.copyWith(advancedRecipesControl: advancedRecipesControl));
  }
}

class SettingsState extends Equatable {
  final ThemeMode themeMode;
  final bool dynamicAccentColor;
  final int recentItemsCount;
  final GridSize gridSize;
  final ListStyle listStyle;
  final AddItemStyle addItemStyle;
  final SuggestionCategoryStyle suggestionCategoryStyle;
  final Color? accentColor;
  final bool recentItemsCategorize;
  final bool restoreLastShoppingList;
  final bool shoppingListKeepAwake;
  final bool advancedRecipesControl;
  final ShoppingListLocationSettings location;

  const SettingsState({
    this.themeMode = ThemeMode.system,
    this.dynamicAccentColor = false,
    this.gridSize = GridSize.normal,
    this.listStyle = ListStyle.cards,
    this.addItemStyle = AddItemStyle.chips,
    this.suggestionCategoryStyle = SuggestionCategoryStyle.color,
    this.recentItemsCount = 9,
    this.accentColor,
    this.recentItemsCategorize = false,
    this.restoreLastShoppingList = true,
    this.shoppingListKeepAwake = false,
    this.advancedRecipesControl = false,
    this.location = const ShoppingListLocationSettings(),
  });

  SettingsState copyWith({
    ThemeMode? themeMode,
    bool? dynamicAccentColor,
    GridSize? gridSize,
    ListStyle? listStyle,
    AddItemStyle? addItemStyle,
    SuggestionCategoryStyle? suggestionCategoryStyle,
    int? recentItemsCount,
    Nullable<Color>? accentColor,
    bool? recentItemsCategorize,
    bool? restoreLastShoppingList,
    bool? shoppingListKeepAwake,
    bool? advancedRecipesControl,
    ShoppingListLocationSettings? location,
  }) =>
      SettingsState(
        themeMode: themeMode ?? this.themeMode,
        dynamicAccentColor: dynamicAccentColor ?? this.dynamicAccentColor,
        gridSize: gridSize ?? this.gridSize,
        listStyle: listStyle ?? this.listStyle,
        addItemStyle: addItemStyle ?? this.addItemStyle,
        suggestionCategoryStyle:
            suggestionCategoryStyle ?? this.suggestionCategoryStyle,
        recentItemsCount: recentItemsCount ?? this.recentItemsCount,
        accentColor: (accentColor ?? Nullable(this.accentColor)).value,
        recentItemsCategorize:
            recentItemsCategorize ?? this.recentItemsCategorize,
        restoreLastShoppingList:
            restoreLastShoppingList ?? this.restoreLastShoppingList,
        shoppingListKeepAwake:
            shoppingListKeepAwake ?? this.shoppingListKeepAwake,
        advancedRecipesControl:
            advancedRecipesControl ?? this.advancedRecipesControl,
        location: location ?? this.location,
      );

  @override
  List<Object?> get props => [
        themeMode,
        dynamicAccentColor,
        gridSize,
        listStyle,
        addItemStyle,
        suggestionCategoryStyle,
        recentItemsCount,
        accentColor,
        recentItemsCategorize,
        restoreLastShoppingList,
        shoppingListKeepAwake,
        advancedRecipesControl,
        location,
      ];
}
