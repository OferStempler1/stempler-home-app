import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/models/user.dart';
import 'package:kitchenowl/widgets/image_provider.dart';

/// First letters of the first two words: "עפר סטמפלר" → "עס".
String userInitials(String name) => name
    .trim()
    .split(RegExp(r'\s+'))
    .where((w) => w.isNotEmpty)
    .take(2)
    .map((w) => w.characters.first)
    .join();

class UserCircleAvatar extends StatelessWidget {
  final User user;
  final double? radius;
  final TextScaler? textScaler;

  const UserCircleAvatar({
    super.key,
    required this.user,
    this.radius,
    this.textScaler,
  });

  @override
  Widget build(BuildContext context) {
    final initials =
        userInitials(user.name.trim().isNotEmpty ? user.name : user.username);

    return CircleAvatar(
      foregroundImage: user.image?.isEmpty ?? true
          ? null
          : getImageProvider(
              context,
              user.image!,
            ),
      // Stable per user so family members are told apart at a glance.
      backgroundColor:
          HSLColor.fromAHSL(1, (user.id * 67) % 360.0, 0.45, 0.4).toColor(),
      foregroundColor: Colors.white,
      child: initials.isNotEmpty
          ? FittedBox(
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Text(initials, textScaler: textScaler),
              ),
            )
          : null,
      radius: radius,
    );
  }
}
