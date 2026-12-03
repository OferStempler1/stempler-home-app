import 'package:kitchenowl/helpers/recipe_yields.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:material_ui/material_ui.dart';

/// "מתכון ל- [− 2 +] ליטר": half steps up to 2, whole above; tapping the
/// number types any amount (½, 1.5). A recipe that makes no stated amount
/// scales "פי".
class YieldsStepper extends StatelessWidget {
  final double value;

  /// What the recipe makes as written (0: unknown) and in what ("ליטר").
  final double made;
  final String? unit;
  final ValueChanged<double> onChanged;

  const YieldsStepper({
    super.key,
    required this.value,
    required this.made,
    this.unit,
    required this.onChanged,
  });

  Future<void> _type(BuildContext context) async {
    final loc = AppLocalizations.of(context)!;
    final text = await showDialog<String>(
      context: context,
      builder: (context) => TextDialog(
        title: loc.recipeYieldsFor,
        doneText: loc.done,
        hintText: friendlyNumber(value),
        initialText: friendlyNumber(value),
        textInputType: const TextInputType.numberWithOptions(decimal: true),
        isInputValid: (s) => parseYields(s) != null,
      ),
    );
    final typed = text == null ? null : parseYields(text);
    if (typed != null) onChanged(typed);
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final style = Theme.of(context).textTheme.titleLarge;

    return Row(
      children: [
        Text(made > 0 ? loc.recipeYieldsFor : loc.recipeYieldsTimes,
            style: style),
        const SizedBox(width: 8),
        IconButton.outlined(
          tooltip: loc.remove,
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: value > .5 ? () => onChanged(stepYields(value, -1)) : null,
          icon: const Icon(Icons.remove_rounded),
        ),
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _type(context),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 56, minHeight: 48),
            child: Center(
              child: Text(
                friendlyNumber(value),
                style: style?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
        IconButton.filledTonal(
          tooltip: loc.add,
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: () => onChanged(stepYields(value, 1)),
          icon: const Icon(Icons.add_rounded),
        ),
        if (made > 0) ...[
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              (unit ?? '').isNotEmpty ? unit! : loc.yields,
              style: style,
            ),
          ),
        ],
      ],
    );
  }
}
