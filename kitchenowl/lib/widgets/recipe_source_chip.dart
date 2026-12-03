import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/helpers/url_launcher.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/services/api/api_service.dart';

/// The id of the recipe that [source] marks this one as a copy of
/// ("kitchenowl:///recipe/12"), else null.
int? copiedFromId(String source) {
  final m =
      RegExp(r'^kitchenowl:///recipe/(\d{1,9})$').firstMatch(source.trim());

  return m == null ? null : int.parse(m[1]!);
}

/// "https://www.10dakot.co.il/..." -> "10dakot.co.il".
String siteName(String url) =>
    (Uri.tryParse(url)?.host ?? '').replaceFirst(RegExp(r'^www\.'), '');

class RecipeSourceChip extends StatefulWidget {
  final String source;

  const RecipeSourceChip({super.key, required this.source});

  @override
  State<RecipeSourceChip> createState() => _RecipeSourceChipState();
}

class _RecipeSourceChipState extends State<RecipeSourceChip> {
  /// For a copy: the original's website, so the chip names the site and
  /// opens it, instead of opening the original recipe first.
  String? _web;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(RecipeSourceChip old) {
    super.didUpdateWidget(old);
    if (old.source != widget.source) {
      _web = null;
      _resolve();
    }
  }

  Future<void> _resolve() async {
    final id = copiedFromId(widget.source);
    if (id == null) return;
    final source = widget.source;
    final (original, _) = await ApiService.getInstance()
        .getRecipe(Recipe(id: id))
        .catchError((_) => (null, 0));
    final web = original?.source.trim() ?? '';
    if (!mounted || source != widget.source) return;
    if (siteName(web).isNotEmpty && copiedFromId(web) == null) {
      setState(() => _web = web);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final source = _web ?? widget.source;
    final link = isValidUrl(source);
    final host = link ? siteName(source) : '';
    // A long source (a book's name) wraps onto more lines, never cut.
    final label = Text(
      !link
          ? source
          : host.isEmpty
              ? AppLocalizations.of(context)!.recipeSource
              : host,
      style: TextStyle(color: scheme.onPrimary),
    );
    final avatar = Icon(
      link ? Icons.link : Icons.book_rounded,
      color: scheme.onPrimary,
    );

    return link
        ? ActionChip(
            avatar: avatar,
            label: label,
            backgroundColor: scheme.primary,
            elevation: 3,
            onPressed: () => openUrl(context, source),
          )
        : Chip(
            avatar: avatar,
            label: label,
            backgroundColor: scheme.primary,
            elevation: 3,
          );
  }
}
