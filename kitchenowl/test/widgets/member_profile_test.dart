import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/member.dart';
import 'package:kitchenowl/widgets/settings_household/update_member_bottom_sheet.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a family member without an account: remove only', (t) async {
    final member = Member.fromJson(
      {
        'id': 9,
        'username': 'profile-ab12',
        'name': 'נועה',
        'admin': false,
        'profile': true
      },
    );
    expect(member.profile, isTrue);
    Member? removed;
    await t.pumpWidget(MaterialApp(
      localizationsDelegates: [
        ...AppLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('he'),
      home: Scaffold(
        body: UpdateMemberBottomSheet(
          member: member,
          putMember: (_) {},
          removeMember: (m) => removed = m,
        ),
      ),
    ));
    expect(find.text('בלי חשבון'), findsOneWidget);
    expect(find.textContaining('profile-'), findsNothing);
    expect(find.byType(KitchenOwlSwitch), findsNothing);
    await t.tap(find.byType(ElevatedButton));
    expect(removed, member);
  });
}
