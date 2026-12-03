import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kitchenowl/cubits/auth_cubit.dart';
import 'package:kitchenowl/cubits/recipe_cubit.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:material_ui/material_ui.dart';

/// "היום", "אתמול", "לפני 3 ימים", else the date.
String cookedWhen(AppLocalizations loc, DateTime when, DateTime now) {
  // UTC dates: local midnights are 23h apart when the clocks change.
  final days = DateTime.utc(now.year, now.month, now.day)
      .difference(DateTime.utc(when.year, when.month, when.day))
      .inDays;
  if (days <= 0) return loc.today;
  if (days == 1) return loc.yesterday;
  if (days < 30) return loc.daysAgo(days);

  return '${when.day}/${when.month}/${when.year}';
}

/// The family's side of a recipe: when it was last cooked (and "I cooked it
/// today"), and who likes it. You tap yourself; an admin taps anyone.
class RecipeFamily extends StatelessWidget {
  const RecipeFamily({super.key});

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final cubit = context.read<RecipeCubit>();
    final state = context.watch<RecipeCubit>().state;
    final recipe = state.recipe;
    final me = context.read<AuthCubit>().getUser();
    final admin = me != null && (state.household?.hasAdminRights(me) ?? false);
    final members = state.household?.member ?? const [];
    final last = recipe.lastCookedAt;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.history_rounded, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                last == null
                    ? loc.recipeNeverCooked
                    : '${loc.recipeLastCooked(cookedWhen(loc, last, DateTime.now()))}'
                        ' · ${loc.recipeCookedTimes(recipe.cookedCount)}',
              ),
            ),
            TextButton.icon(
              icon: const Icon(Icons.check_rounded),
              label: Text(loc.recipeCookedToday),
              onPressed: () async {
                if (!await cubit.setCooked(true) || !context.mounted) return;
                showSnackbar(
                  context: context,
                  width: null,
                  duration: const Duration(seconds: 6),
                  content: Text(loc.recipeCookedLogged),
                  action: SnackBarAction(
                    label: loc.undo,
                    onPressed: () => cubit.setCooked(false),
                  ),
                );
              },
            ),
          ],
        ),
        if (members.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(loc.recipeLikedBy,
              style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final m in members)
                FilterChip(
                  avatar: UserCircleAvatar(user: m, radius: 12),
                  label: Text(m.name.isNotEmpty ? m.name : m.username),
                  selected: recipe.likedBy.contains(m.id),
                  selectedColor: Theme.of(context).colorScheme.primaryContainer,
                  showCheckmark: false,
                  onSelected: admin || m.id == me?.id
                      ? (_) => cubit.toggleLike(m.id)
                      : null,
                ),
            ],
          ),
        ],
        const SizedBox(height: 16),
      ],
    );
  }
}
