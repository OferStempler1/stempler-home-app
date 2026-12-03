import 'package:collection/collection.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/models/recipe_photo.dart';
import 'package:kitchenowl/models/user.dart';
import 'package:kitchenowl/pages/photo_view_page.dart';
import 'package:kitchenowl/services/api/api_service.dart';
import 'package:material_ui/material_ui.dart';

/// The family's own photos of a recipe, next to the dish photo: add from
/// the camera or gallery, tap to look, long-press to delete (your own, or
/// any as an admin). Each household sees only its members' photos.
class RecipePhotos extends StatefulWidget {
  final Recipe recipe;
  final Household household;
  final User? me;

  const RecipePhotos({
    super.key,
    required this.recipe,
    required this.household,
    this.me,
  });

  @override
  State<RecipePhotos> createState() => _RecipePhotosState();
}

class _RecipePhotosState extends State<RecipePhotos> {
  List<RecipePhoto> _photos = const [];
  bool _adding = false;

  ApiService get _api => ApiService.getInstance();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(RecipePhotos old) {
    super.didUpdateWidget(old);
    // The page refreshed (pull to refresh, back from editing): others may
    // have added photos meanwhile.
    if (widget.recipe != old.recipe) _load();
  }

  void _load() {
    _api.getRecipePhotos(widget.recipe, widget.household.id).then((p) {
      if (p != null && mounted) setState(() => _photos = p);
    }).catchError((_) {});
  }

  static const _limit = 50; // per recipe per household (server)

  Future<void> _add() async {
    final loc = AppLocalizations.of(context)!;
    if (_photos.length >= _limit) {
      showSnackbar(
        context: context,
        width: null,
        content: Text(loc.recipePhotoLimit(_limit)),
      );
      return;
    }
    final file = await selectFile(context: context, title: loc.recipePhotoAdd);
    if (file == null || file.isEmpty || !mounted) return;
    setState(() => _adding = true);
    RecipePhoto? added;
    try {
      final name = await _api.uploadBytes(file);
      if (name != null) {
        added = await _api.addRecipePhoto(
          widget.recipe,
          name,
          widget.household.id,
        );
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _adding = false;
      if (added != null && !_photos.any((p) => p.id == added!.id)) {
        _photos = [added, ..._photos];
      }
    });
    if (added == null) {
      showSnackbar(context: context, content: Text(loc.error));
    }
  }

  bool _mayDelete(RecipePhoto p) {
    final me = widget.me;
    return me != null &&
        (p.userId == me.id ||
            // Admins only for this household's photos.
            ((p.householdId ?? widget.household.id) == widget.household.id &&
                widget.household.hasAdminRights(me)));
  }

  Future<void> _delete(RecipePhoto p) async {
    final loc = AppLocalizations.of(context)!;
    if (!await askForConfirmation(
      context: context,
      title: Text(loc.recipePhotoDelete),
      confirmText: loc.delete,
    )) {
      return;
    }
    final ok =
        await _api.deleteRecipePhoto(widget.recipe, p).catchError((_) => false);
    if (!mounted) return;
    if (ok) {
      setState(() => _photos = _photos.where((x) => x.id != p.id).toList());
    } else {
      showSnackbar(context: context, content: Text(loc.error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(loc.recipePhotos, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 6),
        SizedBox(
          height: 88,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _photos.length + 1,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              if (i == 0) {
                return Semantics(
                  button: true,
                  label: loc.recipePhotoAdd,
                  excludeSemantics: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _adding ? null : _add,
                    child: Ink(
                      width: 88,
                      decoration: BoxDecoration(
                        color: scheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Center(
                        child: _adding
                            ? const CircularProgressIndicator()
                            : Icon(Icons.add_a_photo_rounded,
                                color: scheme.onSecondaryContainer),
                      ),
                    ),
                  ),
                );
              }
              final p = _photos[i - 1];
              final by = widget.household.member
                  ?.firstWhereOrNull((m) => m.id == p.userId);
              final title = [
                if (by != null) by.name,
                '${p.createdAt.day}/${p.createdAt.month}/${p.createdAt.year}',
              ].join(' · ');
              final image = getImageProvider(context, p.photo);

              return Semantics(
                image: true,
                button: true,
                label: title,
                onLongPressHint: _mayDelete(p) ? loc.delete : null,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => PhotoViewPage(
                      imageProvider: image,
                      title: title,
                      heroTag: 'recipe-photo-${p.id}',
                    ),
                  )),
                  onLongPress: _mayDelete(p) ? () => _delete(p) : null,
                  child: Hero(
                    tag: 'recipe-photo-${p.id}',
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image(
                        image: getImageProvider(
                          context,
                          p.photo,
                          maxWidth: 264,
                          maxHeight: 264,
                        ),
                        width: 88,
                        height: 88,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          width: 88,
                          color: scheme.surfaceContainerHighest,
                          child: const Icon(Icons.broken_image_outlined),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
