import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/helpers/quantity_description.dart';

/// Minus / amount / plus for an item description on the list. Rapid taps are
/// collected and saved once through [onSave].
class QuantityStepper extends StatefulWidget {
  final String description;
  final String defaultUnit;
  final void Function(String description) onSave;

  /// "−" at 1 takes the item off the list; without it "−" stops at 1.
  final VoidCallback? onRemove;

  const QuantityStepper({
    super.key,
    required this.description,
    required this.defaultUnit,
    required this.onSave,
    this.onRemove,
  });

  @override
  State<QuantityStepper> createState() => _QuantityStepperState();
}

class _QuantityStepperState extends State<QuantityStepper> {
  late String _description = widget.description;
  Timer? _pending;

  @override
  void didUpdateWidget(QuantityStepper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_pending == null) _description = widget.description;
  }

  @override
  void dispose() {
    if (_pending?.isActive ?? false) _save();
    _pending?.cancel();
    super.dispose();
  }

  void _step(int delta) {
    setState(() => _description =
        stepDescription(_description, delta, widget.defaultUnit));
    _pending?.cancel();
    _pending = Timer(const Duration(milliseconds: 700), _save);
  }

  void _save() {
    _pending = null;
    if (_description != widget.description) widget.onSave(_description);
  }

  @override
  Widget build(BuildContext context) {
    final shown =
        shownQuantity(parseFlags(_description).text, widget.defaultUnit);
    final atOne = (num.tryParse(shown.quantity.replaceAll(',', '.')) ?? 1) <= 1;
    final theme = Theme.of(context);
    // A small pill to see, a 48dp target to tap (padded tap target).
    final style = IconButton.styleFrom(
      fixedSize: const Size(44, 32),
      minimumSize: const Size(44, 32),
      padding: EdgeInsets.zero,
      tapTargetSize: MaterialTapTargetSize.padded,
    );

    // "+" over the amount over "−". Number and unit sit in fixed slots that
    // meet in the middle, so they line up from card to card.
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.filledTonal(
          style: style,
          tooltip: '+1',
          onPressed: () => _step(1),
          icon: const Icon(Icons.add_rounded, size: 20),
        ),
        SizedBox(
          width: 68,
          child: Row(
            children: [
              SizedBox(
                width: 31,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: Text(
                    shown.quantity,
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 31,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    shown.unit,
                    maxLines: 1,
                    style: theme.textTheme.labelMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
        IconButton.outlined(
          style: style,
          tooltip: '-1',
          onPressed: !atOne
              ? () => _step(-1)
              : widget.onRemove == null
                  ? null
                  : () {
                      _pending?.cancel();
                      _pending = null;
                      widget.onRemove!();
                    },
          icon: const Icon(Icons.remove_rounded, size: 20),
        ),
      ],
    );
  }
}
