import 'dart:convert';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/services/api/api_service.dart';

extension RecipeSitesApi on ApiService {
  /// Websites the browse filter can offer ("10dakot.co.il"), most recipes
  /// first (R20 `sites`); null when the server can't say.
  Future<List<String>?> getRecipeFacetSites(Household household) async {
    final res = await get('${householdPath(household)}/recipe/facets');
    if (res.statusCode != 200) return null;
    final sites = jsonDecode(res.body)['sites'];
    if (sites is! List) return null;

    return [for (final s in sites) s['name'] as String];
  }
}
