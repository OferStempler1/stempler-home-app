import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/styles/dynamic.dart';

class SelectableButtonListTile extends StatefulWidget {
  final String title;
  // Row colours; when [accent] is set the icon and subtitle take it and the
  // title the normal text colour.
  final Color? background, accent;
  final BorderSide? border;
  final TextDecoration? titleDecoration;
  final IconData? icon;
  final String? description;
  final bool selected;
  final bool raised;
  final void Function()? onPressed;
  final void Function()? onLongPressed;
  final Widget? extraOption;
  final ListStyle listStyle;

  const SelectableButtonListTile({
    super.key,
    required this.title,
    this.background,
    this.accent,
    this.border,
    this.titleDecoration,
    this.icon,
    this.description,
    required this.selected,
    this.onPressed,
    this.onLongPressed,
    this.raised = true,
    this.extraOption,
    this.listStyle = ListStyle.cards,
  });

  @override
  State<SelectableButtonListTile> createState() =>
      _SelectableButtonListTileState();
}

class _SelectableButtonListTileState extends State<SelectableButtonListTile> {
  bool mouseHover = false;

  @override
  Widget build(BuildContext context) {
    final Widget listItem = MouseRegion(
      onEnter: (event) {
        setState(() {
          mouseHover = true;
        });
      },
      onExit: (event) {
        setState(() {
          mouseHover = false;
        });
      },
      child: ListTile(
        leading: widget.selected
            ? const Icon(Icons.check_rounded)
            : widget.icon != null
                ? Icon(widget.icon,
                    color: widget.accent != null
                        ? widget.accent
                        : !widget.raised
                            ? Theme.of(context).iconTheme.color!.withAlpha(85)
                            : Theme.of(context).iconTheme.color!.withAlpha(170))
                : null,
        // Big for young readers; a long name wraps to a second line.
        title: Text(
          widget.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(
              fontSize: 24,
              fontWeight: FontWeight.w600,
              height: 1.15,
              decoration: widget.titleDecoration,
              color: widget.accent != null
                  ? Theme.of(context).colorScheme.onSurface
                  : !widget.raised
                      ? Theme.of(context)
                          .textTheme
                          .bodyMedium!
                          .color!
                          .withAlpha(85)
                      : Theme.of(context)
                          .textTheme
                          .bodyMedium!
                          .color!
                          .withAlpha(170)),
        ),
        selected: widget.selected,
        subtitle: (widget.description?.isNotEmpty ?? false)
            ? Text(
                widget.description!,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall!.copyWith(
                    fontSize: 17,
                    color: widget.accent != null
                        ? widget.accent
                        : !widget.raised
                            ? Theme.of(context)
                                .textTheme
                                .bodySmall!
                                .color!
                                .withAlpha(85)
                            : Theme.of(context)
                                .textTheme
                                .bodySmall!
                                .color!
                                .withAlpha(170)),
              )
            : null,
        onTap: widget.onPressed,
        onLongPress: widget.onLongPressed,
        contentPadding: const EdgeInsetsDirectional.only(start: 16, end: 8),
        trailing: widget.extraOption != null
            ? widget.extraOption
            : (widget.onLongPressed != null && mouseHover)
                ? IconButton(
                    onPressed: widget.onLongPressed,
                    color: widget.selected
                        ? Theme.of(context).colorScheme.onPrimary
                        : null,
                    icon: const Icon(Icons.more_horiz_rounded),
                  )
                : null,
      ),
    );

    return (widget.listStyle == ListStyle.cards)
        ? Card(
            margin: const EdgeInsets.symmetric(vertical: 4),
            elevation: !widget.raised || widget.background != null ? 0 : null,
            shape: widget.border == null
                ? null
                : RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: widget.border!,
                  ),
            color: widget.background != null
                ? widget.background
                : !widget.raised
                    ? ElevationOverlay.applySurfaceTint(
                        Theme.of(context).colorScheme.surface,
                        Theme.of(context).colorScheme.surfaceTint,
                        1.5,
                      )
                    : null,
            child: listItem,
          )
        : listItem;
  }
}
