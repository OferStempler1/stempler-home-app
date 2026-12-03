import 'dart:convert';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/member.dart';
import 'package:kitchenowl/models/user.dart';
import 'package:kitchenowl/services/api/api_service.dart';

extension HouseholdApi on ApiService {
  static const baseRoute = '/household';

  Future<List<Household>?> getAllHouseholds() async {
    final res = await get(baseRoute);
    if (res.statusCode != 200) return null;

    final body = List.from(jsonDecode(res.body));

    return body.map((e) => Household.fromJson(e)).toList();
  }

  Future<({Household? household, int statusCode})> getHousehold(
      Household household) async {
    final res = await get("$baseRoute/${household.id}");
    if (res.statusCode != 200)
      return (household: null, statusCode: res.statusCode);

    return (
      household: Household.fromJson(jsonDecode(res.body)),
      statusCode: 200,
    );
  }

  Future<bool> updateHousehold(Household household) async {
    final res = await post(
      '$baseRoute/${household.id}',
      jsonEncode(household.toJson()),
    );

    return res.statusCode == 200;
  }

  Future<Household?> addHousehold(Household household) async {
    final res = await post(
      baseRoute,
      jsonEncode(household.toJson()
        ..addAll({
          if (household.member != null)
            "member": household.member!.map((e) => e.id).toList(),
        })),
    );

    if (res.statusCode != 200) return null;

    return Household.fromJson(jsonDecode(res.body));
  }

  Future<bool> deleteHousehold(Household household) async {
    final res = await delete('$baseRoute/${household.id}');

    return res.statusCode == 200;
  }

  Future<bool> removeHouseholdMember(
    Household household,
    User user,
  ) async {
    final res = await delete('$baseRoute/${household.id}/member/${user.id}');

    return res.statusCode == 200;
  }

  Future<bool> putHouseholdMember(
    Household household,
    Member member,
  ) async {
    final res = await put(
      '$baseRoute/${household.id}/member/${member.id}',
      jsonEncode(member.toJson()),
    );

    return res.statusCode == 200;
  }

  /// Adds a name-only family member with no account; false on failure.
  Future<bool> addHouseholdProfile(Household household, String name) async {
    final res = await post(
      '$baseRoute/${household.id}/member',
      jsonEncode({'name': name}),
    );

    return res.statusCode == 200;
  }

  /// A link that lets whoever opens it join [household]; null on failure.
  Future<String?> createInvite(Household household) async {
    final res = await post('$baseRoute/${household.id}/invite', '{}');
    if (res.statusCode != 200) return null;

    return jsonDecode(res.body)['url'] as String?;
  }

  /// Which household an invite [token] is for and who sent it; null when the
  /// link expired or does not exist.
  Future<({String household, String invitedBy})?> getInvite(
      String token) async {
    final res = await get('/invite/${Uri.encodeComponent(token)}');
    if (res.statusCode != 200) return null;
    final body = jsonDecode(res.body);

    return (
      household: body['household']['name'] as String,
      invitedBy: (body['invited_by'] as String?) ?? '',
    );
  }

  /// Joins the household of an invite [token]; null on failure.
  Future<Household?> acceptInvite(String token) async {
    final res =
        await post('/invite/${Uri.encodeComponent(token)}/accept', '{}');
    if (res.statusCode != 200) return null;

    return Household.fromJson(jsonDecode(res.body));
  }
}
