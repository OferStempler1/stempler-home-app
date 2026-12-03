import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/helpers/quantity_description.dart';

/// Minus / amount / plus for an item description on the list. Rapid taps are
/// collected and saved once through [onSave].
class QuantityStepper extends StatefulWidget {
  final String description;
  final String defaultUnit;
  final void Function(String description) onSave;

  const QuantityStepper({
    super.key,
    required this.description,
    required this.defaultUnit,
    required this.onSave,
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
    final quantity =
        shownQuantity(parseFlags(_description).text, widget.defaultUnit)
            .quantity;
    final atOne = (num.tryParse(quantity.replaceAll(',', '.')) ?? 1) <= 1;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: '-1',
          onPressed: atOne ? null : () => _step(-1),
          icon: const Icon(Icons.remove_rounded),
        ),
        SizedBox(
          width: 28,
          child: Text(
            quantity,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: '+1',
          onPressed: () => _step(1),
          icon: const Icon(Icons.add_rounded),
        ),
      ],
    );
  }
}
