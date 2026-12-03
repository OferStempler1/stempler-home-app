import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:http/http.dart' as http;
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/services/api/api_service.dart';
import 'package:material_ui/material_ui.dart';

/// A household / list symbol from the server's `/symbols/manifest.json`.
typedef SymbolInfo = ({String slug, String group, String he});

// shortcut: Hebrew group headings for this family's fork, localize if shared.
const symbolGroups = {
  'winged': 'מכונפים',
  'animal': 'חיות',
  'figure': 'דמויות',
  'object': 'חפצים',
  'emblem': 'סמלים',
  'plant': 'צמחים',
};

String _serverRoot() =>
    ApiService.getInstance().baseUrl.replaceFirst(RegExp(r'/api$'), '');

String symbolUrl(String slug) => '${_serverRoot()}/symbols/tile/256/$slug.png';

/// Keeps the manifest's order; groups follow their first entry.
Map<String, List<SymbolInfo>> parseSymbolManifest(String body) {
  final groups = <String, List<SymbolInfo>>{};
  for (final e in jsonDecode(body) as List) {
    final s = (
      slug: e['slug'] as String,
      group: e['group'] as String,
      he: e['he'] as String
    );
    groups.putIfAbsent(s.group, () => []).add(s);
  }

  return groups;
}

// shortcut: manifest cached in memory only (images use the disk cache), refetched each app start.
Future<Map<String, List<SymbolInfo>>>? _manifest;

Future<Map<String, List<SymbolInfo>>> loadSymbols() => _manifest ??= http
        .get(Uri.parse('${_serverRoot()}/symbols/manifest.json'))
        .then((res) {
      if (res.statusCode != 200) throw Exception(res.statusCode);
      return parseSymbolManifest(utf8.decode(res.bodyBytes));
    }).catchError((Object e) {
      _manifest = null;
      throw e;
    });

class SymbolImage extends StatelessWidget {
  final String slug;
  final double size;

  const SymbolImage(this.slug, {super.key, this.size = 40});

  @override
  Widget build(BuildContext context) => CachedNetworkImage(
        imageUrl: symbolUrl(slug),
        width: size,
        height: size,
        errorWidget: (context, url, error) => SizedBox.square(dimension: size),
      );
}

/// Opens the picker; returns the chosen slug, or null when dismissed.
Future<String?> showSymbolPicker(BuildContext context, {String? selected}) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      // Above the household page's bottom navigation bar.
      useRootNavigator: true,
      showDragHandle: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.95,
        builder: (context, controller) => FutureBuilder(
          future: loadSymbols(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(child: Text(AppLocalizations.of(context)!.error));
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            return CustomScrollView(
              controller: controller,
              slivers: [
                for (final group in snapshot.data!.entries) ...[
                  SliverPadding(
                    padding:
                        const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 4),
                    sliver: SliverToBoxAdapter(
                      child: Text(
                        symbolGroups[group.key] ?? group.key,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    sliver: SliverGrid.extent(
                      maxCrossAxisExtent: 96,
                      childAspectRatio: 0.8,
                      children: [
                        for (final s in group.value)
                          _SymbolCell(
                            symbol: s,
                            selected: s.slug == selected,
                            onTap: () => Navigator.of(context).pop(s.slug),
                          ),
                      ],
                    ),
                  ),
                ],
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            );
          },
        ),
      ),
    );

class _SymbolCell extends StatelessWidget {
  final SymbolInfo symbol;
  final bool selected;
  final VoidCallback onTap;

  const _SymbolCell({
    required this.symbol,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: selected
              ? BoxDecoration(
                  border: Border.all(
                    color: Theme.of(context).colorScheme.primary,
                    width: 3,
                  ),
                  borderRadius: BorderRadius.circular(12),
                )
              : null,
          child: Column(
            children: [
              Expanded(child: SymbolImage(symbol.slug, size: 64)),
              Text(
                symbol.he,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        ),
      );
}

/// "Symbol" row for household and list forms.
class SymbolListTile extends StatelessWidget {
  final String? icon;
  final void Function(String slug) onChanged;

  const SymbolListTile({super.key, this.icon, required this.onChanged});

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: icon == null
            ? const Icon(Icons.emoji_symbols_rounded)
            : SymbolImage(icon!),
        title: Text(AppLocalizations.of(context)!.symbol),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () async {
          final slug = await showSymbolPicker(context, selected: icon);
          if (slug != null) onChanged(slug);
        },
      );
}
