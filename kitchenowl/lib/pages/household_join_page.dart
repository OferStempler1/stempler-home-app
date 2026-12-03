import 'package:go_router/go_router.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/services/api/api_service.dart';
import 'package:material_ui/material_ui.dart';

/// Opened from an invite link ("…/join/<token>"): says which household and
/// who invited, and joins it on a tap. Signing in comes first (the router
/// keeps the link and returns here).
// Icons already in the release's icon font: a Shorebird patch cannot add
// new ones (it refused link_off / group_add).
class HouseholdJoinPage extends StatefulWidget {
  final String token;

  const HouseholdJoinPage({super.key, required this.token});

  @override
  State<HouseholdJoinPage> createState() => _HouseholdJoinPageState();
}

class _HouseholdJoinPageState extends State<HouseholdJoinPage> {
  late final _invite = ApiService.getInstance().getInvite(widget.token);

  Future<void> _join() async {
    final household = await ApiService.getInstance().acceptInvite(widget.token);
    if (!mounted) return;
    if (household == null) {
      showSnackbar(
        context: context,
        content: Text(AppLocalizations.of(context)!.error),
      );

      return;
    }
    context.go('/household/${household.id}');
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(title: Text(loc.householdJoinTitle)),
      body: FutureBuilder(
        future: _invite,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final invite = snap.data;

          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    invite == null
                        ? Icons.info_outline_rounded
                        : Icons.group_rounded,
                    size: 64,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    invite == null
                        ? loc.householdInviteExpired
                        : loc.householdJoinBody(
                            invite.invitedBy, invite.household),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 24),
                  if (invite != null)
                    LoadingFilledButton(
                      onPressed: _join,
                      child: Text(loc.householdJoin),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
