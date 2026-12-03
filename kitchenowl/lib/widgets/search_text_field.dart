import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/helpers/debouncer.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/helpers/responsive.dart';
import 'package:kitchenowl/helpers/text_direction.dart';

class SearchTextField extends StatefulWidget {
  final TextEditingController controller;
  final Future<void> Function(String) onSearch;

  /// Called on every keystroke, before the debounced [onSearch].
  final void Function(String)? onChanged;
  final void Function()? onSubmitted;
  final TextInputAction? textInputAction;
  final bool autofocus;
  final bool clearOnSubmit;
  final bool alwaysExpanded;
  final Nullable<String>? labelText;
  final String? hintText;
  final Widget? suffix;

  /// Taller field with bigger text, for thumbs and small hands.
  final bool large;

  /// Search dealy in milliseconds.
  /// Set it to 0 to remove the debouncer
  final int searchDelay;
  final FocusNode? focusNode;

  const SearchTextField({
    super.key,
    required this.controller,
    required this.onSearch,
    this.onChanged,
    this.focusNode,
    this.onSubmitted,
    this.textInputAction,
    this.autofocus = false,
    this.clearOnSubmit = true,
    this.searchDelay = 200,
    this.alwaysExpanded = false,
    this.labelText,
    this.hintText,
    this.suffix,
    this.large = false,
  });

  @override
  State<SearchTextField> createState() => _SearchTextFieldState();
}

class _SearchTextFieldState extends State<SearchTextField> {
  Debouncer? _debouncer;
  late bool showSuffix;
  late bool expanded;
  late FocusNode focusNode;

  @override
  void initState() {
    super.initState();
    showSuffix = widget.controller.text.isNotEmpty;
    widget.controller.addListener(_onControllerChanged);
    _debouncer =
        Debouncer(duration: Duration(milliseconds: widget.searchDelay));
    focusNode = widget.focusNode ?? FocusNode();
    expanded = widget.alwaysExpanded;
    if (!widget.alwaysExpanded) focusNode.addListener(_onFocusChanged);
  }

  void _onFocusChanged() => setState(() {
        expanded = focusNode.hasFocus || widget.controller.text.isNotEmpty;
      });

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    focusNode.removeListener(_onFocusChanged);
    if (widget.focusNode == null) focusNode.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    setState(() {
      showSuffix = widget.controller.text.isNotEmpty;
      expanded = widget.alwaysExpanded ||
          focusNode.hasFocus ||
          widget.controller.text.isNotEmpty;
    });
  }

  void _onChanged(String s) {
    widget.onChanged?.call(s);
    if (_debouncer != null) {
      _debouncer?.run(() => widget.onSearch(s));
    } else {
      widget.onSearch(s);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        width: expanded
            ? MediaQuery.sizeOf(context).width
            : getValueForScreenType(
                context: context,
                mobile: MediaQuery.sizeOf(context).width,
                tablet: 450,
                desktop: 550,
              ),
        child: TextField(
          controller: widget.controller,
          focusNode: focusNode,
          onChanged: _onChanged,
          textDirection: textDirectionOf(widget.controller.text),
          textInputAction: widget.textInputAction ?? TextInputAction.done,
          textCapitalization: TextCapitalization.sentences,
          onEditingComplete: widget.clearOnSubmit
              ? () {
                  _debouncer?.cancel();
                  widget.onSearch('');
                }
              : null,
          onSubmitted: widget.onSubmitted != null
              ? (_) {
                  _debouncer?.cancel();
                  widget.onSubmitted!();
                }
              : null,
          autofocus: widget.autofocus,
          scrollPadding: EdgeInsets.zero,
          maxLines: 1,
          style: widget.large ? const TextStyle(fontSize: 20) : null,
          textAlignVertical: TextAlignVertical.center,
          decoration: InputDecoration(
            isDense: !widget.large,
            fillColor: Theme.of(context).colorScheme.surface,
            border: const OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(14)),
            ),
            prefixIcon: const Icon(Icons.search),
            suffixIcon: showSuffix
                ? IconButton(
                    onPressed: () {
                      _debouncer?.cancel();
                      // First tap empties the field and keeps typing open;
                      // a tap on an empty field closes it.
                      if (widget.controller.text.isNotEmpty) {
                        widget.controller.clear();
                        widget.onChanged?.call('');
                        widget.onSearch('');
                      } else {
                        FocusScope.of(context).unfocus();
                      }
                    },
                    icon: const Icon(
                      Icons.close,
                      color: Colors.grey,
                    ),
                  )
                : widget.suffix,
            labelText: (widget.labelText ??
                    Nullable(AppLocalizations.of(context)!.searchHint))
                .value,
            hintText: widget.hintText,
          ),
        ),
      ),
    );
  }
}
