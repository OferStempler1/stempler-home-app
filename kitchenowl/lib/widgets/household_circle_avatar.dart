import 'package:material_ui/material_ui.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:kitchenowl/widgets/symbol_picker.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/widgets/image_provider.dart';

class HouseholdCircleAvatar extends StatelessWidget {
  final Household household;
  final double? radius;
  final TextScaler? textScaler;

  const HouseholdCircleAvatar({
    super.key,
    required this.household,
    this.radius,
    this.textScaler,
  });

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      foregroundImage: household.image?.isNotEmpty ?? false
          ? getImageProvider(context, household.image!)
          : household.icon != null
              ? CachedNetworkImageProvider(symbolUrl(household.icon!))
              : null,
      child: household.name.isNotEmpty
          ? Text(
              household.name.substring(0, 1),
              textScaler: textScaler,
            )
          : null,
      radius: radius,
    );
  }
}
