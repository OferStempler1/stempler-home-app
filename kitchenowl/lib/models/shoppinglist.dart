import 'dart:math';

import 'package:kitchenowl/models/item.dart';
import 'package:collection/collection.dart';
import 'package:kitchenowl/models/model.dart';
import 'package:kitchenowl/models/user.dart';

class ShoppingList extends Model {
  final int? id;
  final String name;
  final String? icon;

  /// Palette key or "#rrggbb"; null shows a colour picked from the id.
  final String? color;

  /// Uploaded picture; shown before [icon]. "" clears it.
  final String? photo;
  final List<ShoppinglistItem> items;
  final List<ItemWithDescription> recentItems;
  final List<ShoppingListLocation> locations;
  final DateTime? updatedAt;
  final User? updatedBy;

  const ShoppingList({
    this.id,
    required this.name,
    this.icon,
    this.color,
    this.photo,
    this.items = const [],
    this.recentItems = const [],
    this.locations = const [],
    this.updatedAt,
    this.updatedBy,
  });

  factory ShoppingList.fromJson(Map<String, dynamic> map) {
    List<ShoppinglistItem> items = const [];
    if (map.containsKey('items')) {
      items = List.from(map['items'].map((e) => ShoppinglistItem.fromJson(e)));
    }
    List<ItemWithDescription> recentItems = const [];
    if (map.containsKey('recentItems')) {
      recentItems = List.from(
          map['recentItems'].map((e) => ItemWithDescription.fromJson(e)));
    }
    List<ShoppingListLocation> locations = const [];
    if (map['locations'] != null) {
      locations = List.from(
          map['locations'].map((e) => ShoppingListLocation.fromJson(e)));
    }

    return ShoppingList(
      id: map['id'],
      name: map['name'],
      icon: map['icon'],
      color: map['color'],
      photo: map['photo'],
      items: items,
      recentItems: recentItems,
      locations: locations,
      updatedAt: map['updated_at'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['updated_at'], isUtc: true)
          : null,
      // Older servers send a bare user id here; only a user object counts.
      updatedBy: map['updated_by'] is Map<String, dynamic>
          ? User.fromJson(map['updated_by'])
          : null,
    );
  }

  ShoppingList copyWith({
    String? name,
    String? icon,
    String? color,
    String? photo,
    List<ShoppinglistItem>? items,
    List<ItemWithDescription>? recentItems,
    List<ShoppingListLocation>? locations,
  }) =>
      ShoppingList(
        id: id,
        name: name ?? this.name,
        icon: icon ?? this.icon,
        color: color ?? this.color,
        photo: photo ?? this.photo,
        items: items ?? this.items,
        recentItems: recentItems ?? this.recentItems,
        locations: locations ?? this.locations,
        updatedAt: updatedAt,
        updatedBy: updatedBy,
      );

  @override
  List<Object?> get props => [
        id,
        name,
        icon,
        color,
        photo,
        items,
        recentItems,
        locations,
        updatedAt,
        updatedBy,
      ];

  @override
  // Sent only when set: servers without symbols reject the field.
  Map<String, dynamic> toJson() => {
        "name": name,
        if (icon != null) "icon": icon,
        if (color != null) "color": color,
        if (photo != null) "photo": photo,
      };

  Map<String, dynamic> toJsonWithLocations() => toJson()
    ..addAll({
      "locations": locations.map((e) => e.toJson()).toList(),
    });

  @override
  Map<String, dynamic> toJsonWithId() => toJsonWithLocations()
    ..addAll({
      "id": id,
      "items": items.map((e) => e.toJsonWithId()).toList(),
      "recentItems": recentItems.map((e) => e.toJsonWithId()).toList(),
      if (updatedAt != null) "updated_at": updatedAt!.millisecondsSinceEpoch,
      if (updatedBy != null)
        "updated_by": {
          "id": updatedBy!.id,
          "name": updatedBy!.name,
          "username": updatedBy!.username,
          "photo": updatedBy!.image,
        },
    });

  /// The list card's "last change": the later of the server's list change
  /// and the newest item's addition (older servers only bump it on rename;
  /// unsynced adds have no server time yet). [byName] or [byId] say who.
  ({DateTime at, String? byName, int? byId})? get lastChange {
    final last = items
        .where((i) => i.createdAt != null)
        .sortedBy<DateTime>((i) => i.createdAt!)
        .lastOrNull;
    if (updatedAt != null &&
        (last == null || !last.createdAt!.isAfter(updatedAt!))) {
      return (at: updatedAt!, byName: updatedBy?.name, byId: null);
    }

    return last == null
        ? null
        : (at: last.createdAt!, byName: null, byId: last.createdById);
  }
}

/// A store location (geofence) assigned to a shopping list.
class ShoppingListLocation extends Model {
  static const int defaultRadius = 150;
  static const int minRadius = 50;
  static const int maxRadius = 2000;

  final String? name;
  final double latitude;
  final double longitude;

  /// Radius in meters
  final int radius;

  const ShoppingListLocation({
    this.name,
    required this.latitude,
    required this.longitude,
    this.radius = defaultRadius,
  });

  factory ShoppingListLocation.fromJson(Map<String, dynamic> map) =>
      ShoppingListLocation(
        name: map['name'],
        latitude: (map['latitude'] as num).toDouble(),
        longitude: (map['longitude'] as num).toDouble(),
        radius: map['radius'] ?? defaultRadius,
      );

  /// Distance in meters between this location and the given coordinates
  double distanceTo(double latitude, double longitude) {
    const earthRadius = 6371000.0;
    double rad(double deg) => deg * pi / 180;
    final dLat = rad(latitude - this.latitude);
    final dLon = rad(longitude - this.longitude);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(rad(this.latitude)) *
            cos(rad(latitude)) *
            sin(dLon / 2) *
            sin(dLon / 2);

    return earthRadius * 2 * atan2(sqrt(a), sqrt(1 - a));
  }

  bool contains(double latitude, double longitude) =>
      distanceTo(latitude, longitude) <= radius;

  @override
  List<Object?> get props => [name, latitude, longitude, radius];

  @override
  Map<String, dynamic> toJson() => {
        "name": name,
        "latitude": latitude,
        "longitude": longitude,
        "radius": radius,
      };
}
