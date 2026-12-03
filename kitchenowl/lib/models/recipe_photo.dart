/// A family member's own photo of a recipe (R21).
class RecipePhoto {
  final int id;
  final String photo; // an upload name: GET /api/upload/{photo}
  final int? userId;
  final DateTime createdAt;

  const RecipePhoto({
    required this.id,
    required this.photo,
    this.userId,
    required this.createdAt,
  });

  factory RecipePhoto.fromJson(Map<String, dynamic> map) => RecipePhoto(
        id: map['id'],
        photo: map['photo'],
        userId: map['user_id'],
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] ?? 0),
      );
}
