import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kitchenowl/cubits/recipe_cubit.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/member.dart';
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

/// A cook less than 8 hours ago is this meal: "cooked today" then undoes it
/// instead of counting another one.
bool cookedRecently(DateTime? last, DateTime now) =>
    last != null && now.difference(last) < const Duration(hours: 8);

/// The family's side of a recipe: when it was last cooked (and "I cooked it
/// today"), and who likes it. Anyone in the household marks anyone.
class RecipeFamily extends StatelessWidget {
  const RecipeFamily({super.key});

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final cubit = context.read<RecipeCubit>();
    final state = context.watch<RecipeCubit>().state;
    final recipe = state.recipe;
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
            // On / off: a second tap takes the cook back.
            FilterChip(
              avatar: const Icon(Icons.restaurant_rounded),
              label: Text(loc.recipeCookedToday),
              selected: cookedRecently(last, DateTime.now()),
              onSelected: (on) => cubit.setCooked(on),
            ),
          ],
        ),
        if (members.isNotEmpty) ...[
          const SizedBox(height: 4),
          // Shown, not tapped: changes go through the pencil, so a stray tap
          // on the page doesn't add or drop anyone.
          Row(
            children: [
              Text(loc.recipeLikedBy,
                  style: Theme.of(context).textTheme.labelLarge),
              IconButton(
                tooltip: loc.edit,
                icon: const Icon(Icons.edit_rounded, size: 20),
                onPressed: () =>
                    _editLikes(context, cubit, members, recipe.likedBy.toSet()),
              ),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final m
                  in members.where((m) => recipe.likedBy.contains(m.id)))
                Chip(
                  avatar: UserCircleAvatar(user: m, radius: 12),
                  label: Text(m.name.isNotEmpty ? m.name : m.username),
                  backgroundColor:
                      Theme.of(context).colorScheme.primaryContainer,
                ),
              if (!members.any((m) => recipe.likedBy.contains(m.id)))
                Text(loc.recipeLikedByNone),
            ],
          ),
        ],
        const SizedBox(height: 16),
      ],
    );
  }
}

/// Ticks for who likes the recipe; saved only on "שמירה", one call per change.
Future<void> _editLikes(BuildContext context, RecipeCubit cubit,
    List<Member> members, Set<int> liked) async {
  final loc = AppLocalizations.of(context)!;
  final picked = await showDialog<Set<int>>(
    context: context,
    builder: (context) {
      final ticks = {...liked};
      return StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(loc.recipeLikedByTitle),
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final m in members)
                  CheckboxListTile(
                    value: ticks.contains(m.id),
                    secondary: UserCircleAvatar(user: m, radius: 14),
                    title: Text(m.name.isNotEmpty ? m.name : m.username),
                    onChanged: (on) => setState(
                        () => on! ? ticks.add(m.id) : ticks.remove(m.id)),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(loc.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(ticks),
              child: Text(loc.save),
            ),
          ],
        ),
      );
    },
  );
  if (picked == null) return;
  for (final id in {...picked.difference(liked), ...liked.difference(picked)}) {
    if (!await cubit.toggleLike(id) && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(loc.error)));
      return;
    }
  }
}
