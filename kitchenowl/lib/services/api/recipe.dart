import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:kitchenowl/models/recipe_photo.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/models/recipe_filter.dart';
import 'package:kitchenowl/models/recipe_scrape.dart';
import 'package:kitchenowl/models/recipe_suggestions.dart';
import 'package:kitchenowl/models/tag.dart';
import 'package:kitchenowl/services/api/api_service.dart';

extension RecipeApi on ApiService {
  static const baseRoute = '/recipe';

  // ignore: constant_identifier_names
  static const Duration _TIMEOUT_SCRAPE = Duration(minutes: 3);
  static const Duration _TIMEOUT_GET_RECIPES = Duration(seconds: 10);

  Future<List<Recipe>?> getRecipes(Household household) async {
    final res = await get(
      householdPath(household) + baseRoute,
      timeout: _TIMEOUT_GET_RECIPES,
    );
    if (res.statusCode != 200) return null;

    final body = List.from(jsonDecode(res.body));

    return body.map((e) => Recipe.fromJson(e)).toList();
  }

  /// One page of the household's recipes and the library, filtered and
  /// ordered by the server (track M). Null while the route isn't live;
  /// throws when the server fails.
  Future<List<Recipe>?> browseRecipes(
    Household household,
    RecipeFilter filter,
    int page,
    int limit,
  ) async {
    final res = await get(
      '${householdPath(household)}$baseRoute/browse',
      queryParameters: filter.toQuery(page, limit),
      timeout: _TIMEOUT_GET_RECIPES,
    );
    if (res.statusCode == 404) return null; // the route isn't live yet
    if (res.statusCode != 200) {
      throw Exception('browse failed: ${res.statusCode}');
    }

    final body = List.from(jsonDecode(res.body));

    return body.map((e) => Recipe.fromJson(e)).toList();
  }

  /// Tag names the browse filters can offer, most used first (R20).
  Future<List<String>?> getRecipeFacetTags(Household household) async {
    final res = await get('${householdPath(household)}$baseRoute/facets');
    if (res.statusCode != 200) return null;

    return [
      for (final t in jsonDecode(res.body)['tags'] as List) t['name'] as String,
    ];
  }

  /// Shares a household recipe with every user, or stops sharing it.
  Future<bool> setRecipePublic(Recipe recipe, bool shared) async {
    final path = '$baseRoute/${recipe.id}/public';
    final res = shared ? await put(path, '{}') : await delete(path);

    return res.statusCode == 200;
  }

  /// Likes or unlikes for [userId] (an admin may for others). The new
  /// `liked_by`, or null when refused.
  Future<List<int>?> setRecipeLike(
      Recipe recipe, int userId, bool liked) async {
    final path = '$baseRoute/${recipe.id}/like';
    final body = jsonEncode({'user_id': userId});
    final res = liked ? await put(path, body) : await delete(path, body: body);
    if (res.statusCode != 200) return null;

    return List<int>.from(jsonDecode(res.body)['liked_by'] ?? const []);
  }

  /// Logs a cook now, or takes the last one back. The new count and date.
  Future<(int, DateTime?)?> setRecipeCooked(Recipe recipe, bool cooked) async {
    final res = cooked
        ? await post('$baseRoute/${recipe.id}/cooked', '{}')
        : await delete('$baseRoute/${recipe.id}/cooked/last');
    if (res.statusCode != 200) return null;
    final body = jsonDecode(res.body);
    final last = body['last_cooked_at'];

    return (
      (body['cooked_count'] ?? 0) as int,
      last == null ? null : DateTime.fromMillisecondsSinceEpoch(last),
    );
  }

  /// R21: the household's own photos of a recipe, newest first.
  Future<List<RecipePhoto>?> getRecipePhotos(
    Recipe recipe,
    int? householdId,
  ) async {
    final res = await get(
      '$baseRoute/${recipe.id}/photos',
      queryParameters: {
        'page': '0',
        'limit': '50',
        if (householdId != null) 'household_id': '$householdId',
      },
    );
    if (res.statusCode != 200) return null;

    return List.from(jsonDecode(res.body))
        .map((e) => RecipePhoto.fromJson(e))
        .toList();
  }

  /// R22: adds an uploaded file; a re-send returns the same entry.
  Future<RecipePhoto?> addRecipePhoto(
    Recipe recipe,
    String photo,
    int? householdId,
  ) async {
    final res = await post(
      '$baseRoute/${recipe.id}/photos',
      jsonEncode({
        'photo': photo,
        if (householdId != null) 'household_id': householdId,
      }),
    );
    if (res.statusCode != 200) return null;

    return RecipePhoto.fromJson(jsonDecode(res.body));
  }

  /// R23: the uploader or an admin. True also when it was already gone (404).
  Future<bool> deleteRecipePhoto(Recipe recipe, RecipePhoto photo) async {
    final res = await delete('$baseRoute/${recipe.id}/photos/${photo.id}');

    return res.statusCode == 200 || res.statusCode == 404;
  }

  Future<List<Recipe>?> getRecipesFiltered(
    Household household,
    Set<Tag> filter,
  ) async {
    final res = await post(
      '${householdPath(household)}$baseRoute/filter',
      jsonEncode({"filter": filter.map((e) => e.toString()).toList()}),
    );
    if (res.statusCode != 200) return null;

    final body = List.from(jsonDecode(res.body));

    return body.map((e) => Recipe.fromJson(e)).toList();
  }

  Future<List<int>?> searchRecipeById(Household household, String query) async {
    final res = await get(
      '${householdPath(household)}$baseRoute/search',
      queryParameters: {
        'only_ids': true.toString(),
        'query': query,
      },
    );
    if (res.statusCode != 200) return null;

    return List.from(jsonDecode(res.body));
  }

  Future<List<Recipe>?> searchRecipe(Household household, String query) async {
    final res = await get(
      '${householdPath(household)}$baseRoute/search',
      queryParameters: {
        'query': query,
      },
    );
    if (res.statusCode != 200) return null;

    final body = List.from(jsonDecode(res.body));

    return body.map((e) => Recipe.fromJson(e)).toList();
  }

  Future<(Recipe?, int)> getRecipe(Recipe recipe) async {
    final res = await get('$baseRoute/${recipe.id}');
    if (res.statusCode != 200) return (null, res.statusCode);

    final body = jsonDecode(res.body);

    return (Recipe.fromJson(body), 0);
  }

  Future<Recipe?> addRecipe(Household household, Recipe recipe) async {
    final res = await post(
      householdPath(household) + baseRoute,
      jsonEncode(recipe.toJson()),
    );
    if (res.statusCode != 200) return null;

    return Recipe.fromJson(jsonDecode(res.body));
  }

  Future<bool> updateRecipe(Recipe recipe) async {
    final res =
        await post('$baseRoute/${recipe.id}', jsonEncode(recipe.toJson()));

    return res.statusCode == 200;
  }

  Future<bool> deleteRecipe(Recipe recipe) async {
    final res = await delete('$baseRoute/${recipe.id}');

    return res.statusCode == 200;
  }

  Future<(RecipeScrape?, int)> scrapeRecipe(
      Household household, String url) async {
    final res = await post(
      '${householdPath(household)}$baseRoute/scrape',
      jsonEncode({'url': url}),
      timeout: _TIMEOUT_SCRAPE,
    );
    if (res.statusCode != 200) return (null, res.statusCode);

    final body = jsonDecode(res.body);

    return (RecipeScrape.fromJson(body), 200);
  }

  Stream<RecipeScrapeEvent> scrapeRecipeStream(
    Household household,
    String url,
  ) async* {
    final res = await postStream(
      '${householdPath(household)}$baseRoute/scrape',
      jsonEncode({'url': url, 'stream': true}),
      extraHeaders: {'Accept': 'application/x-ndjson'},
      timeout: _TIMEOUT_SCRAPE,
    );
    if (res.statusCode != 200) {
      yield RecipeScrapeErrorEvent(res.statusCode);
      return;
    }

    try {
      final lines = res.stream
          .timeout(_TIMEOUT_SCRAPE)
          .transform(utf8.decoder)
          .transform(const LineSplitter());
      await for (var line in lines) {
        line = line.trim();
        if (line.isEmpty) continue;
        if (line.startsWith('data:')) {
          line = line.substring(5).trim();
          if (line.isEmpty) continue;
        }
        final body = jsonDecode(line) as Map<String, dynamic>;
        final statusStr = body['status'] as String?;
        if (statusStr == 'done') {
          final data = body['data'] as Map<String, dynamic>;
          yield RecipeScrapeDoneEvent(RecipeScrape.fromJson(data));
          return;
        } else if (statusStr == 'error') {
          final msg = body['msg'] as String?;
          yield RecipeScrapeErrorEvent(
            msg == 'Unsupported website' ? 400 : 500,
            msg,
          );
          return;
        } else if (statusStr != null) {
          final status = RecipeScrapeStatus.fromString(statusStr);
          if (status != null) {
            yield RecipeScrapeStatusEvent(status);
          }
        } else if (body.containsKey('recipe') && body.containsKey('items')) {
          yield RecipeScrapeDoneEvent(RecipeScrape.fromJson(body));
          return;
        }
      }
      yield const RecipeScrapeErrorEvent(500);
    } catch (e) {
      debugPrint(e.toString());
      yield const RecipeScrapeErrorEvent(500);
    }
  }

  /// Returns the generated recipe with its prompt and completion token usage
  Future<(Recipe, int, int)?> generateRecipe(
    Household household,
    List<Map<String, String>> messages,
  ) async {
    final res = await post(
      '${householdPath(household)}$baseRoute/generate',
      jsonEncode({'messages': messages}),
      timeout: _TIMEOUT_SCRAPE,
    );
    if (res.statusCode != 200) return null;

    final body = jsonDecode(res.body);

    return (
      Recipe.fromJson(body['recipe']),
      body['usage']['prompt_tokens'] as int,
      body['usage']['completion_tokens'] as int,
    );
  }

  Future<List<Recipe>?> searchAllRecipes(String query,
      [int page = 0, String? language]) async {
    final res = await get(
      '$baseRoute/search',
      queryParameters: {
        'page': page.toString(),
        'query': query,
        if (language != null) 'language': language,
      },
    );
    if (res.statusCode != 200) return null;

    final body = List.from(jsonDecode(res.body));

    return body.map((e) => Recipe.fromJson(e)).toList();
  }

  Future<List<Recipe>?> searchAllRecipesByTag(String tag,
      [int page = 0, String? language]) async {
    final res = await get(
      '$baseRoute/search-tag',
      queryParameters: {
        'page': page.toString(),
        'tag': tag,
        if (language != null) 'language': language,
      },
    );
    if (res.statusCode != 200) return null;

    final body = List.from(jsonDecode(res.body));

    return body.map((e) => Recipe.fromJson(e)).toList();
  }

  Future<List<Recipe>?> getNewestRecipesOfHousehold(
      Household household, int page) async {
    final res = await get("${householdPath(household)}$baseRoute/newest/$page");
    if (res.statusCode != 200) return null;

    final body = jsonDecode(res.body);
    return (body as List<dynamic>).map((e) => Recipe.fromJson(e)).toList();
  }

  Future<RecipeDiscover?> discoverRecipes(String? language) async {
    final res = await get(
      "$baseRoute/discover",
      queryParameters: {
        if (language != null) 'language': language,
      },
    );
    if (res.statusCode != 200) return null;

    final body = jsonDecode(res.body);
    return RecipeDiscover.fromJson(body);
  }

  Future<List<Recipe>?> discoverRecipesCurated(
      String? language, int page) async {
    final res = await get(
      "$baseRoute/discover/curated/$page",
      queryParameters: {
        if (language != null) 'language': language,
      },
    );
    if (res.statusCode != 200) return null;

    final body = jsonDecode(res.body);
    return (body as List<dynamic>).map((e) => Recipe.fromJson(e)).toList();
  }

  Future<List<Recipe>?> discoverRecipesPopular(
      String? language, int page) async {
    final res = await get(
      "$baseRoute/discover/popular/$page",
      queryParameters: {
        if (language != null) 'language': language,
      },
    );
    if (res.statusCode != 200) return null;

    final body = jsonDecode(res.body);
    return (body as List<dynamic>).map((e) => Recipe.fromJson(e)).toList();
  }

  Future<List<Recipe>?> discoverRecipesNewest(
      String? language, int page) async {
    final res = await get(
      "$baseRoute/discover/newest/$page",
      queryParameters: {
        if (language != null) 'language': language,
      },
    );
    if (res.statusCode != 200) return null;

    final body = jsonDecode(res.body);
    return (body as List<dynamic>).map((e) => Recipe.fromJson(e)).toList();
  }
}
