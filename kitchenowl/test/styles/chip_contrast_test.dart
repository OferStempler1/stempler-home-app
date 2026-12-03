import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/styles/themes.dart';
import 'package:material_ui/material_ui.dart';

// WCAG contrast ratio between two colours (the first blended on the second).
double contrast(Color text, Color back) {
  final a = Color.alphaBlend(text, back).computeLuminance(),
      b = back.computeLuminance();

  return (max(a, b) + 0.05) / (min(a, b) + 0.05);
}

void main() {
  // Guards against white-on-white chips: the label actually drawn on every
  // chip kind and state must read on that chip's fill, on the page and on a
  // card, in light and dark.
  for (final (name, theme) in [
    ('light', AppThemes.light()),
    ('dark', AppThemes.dark()),
  ]) {
    testWidgets('chip labels are readable ($name)', (t) async {
      final chips = {
        'action': ActionChip(label: const Text('a'), onPressed: () {}),
        'choice': ChoiceChip(
            label: const Text('b'), selected: false, onSelected: (_) {}),
        'choice selected': ChoiceChip(
            label: const Text('c'), selected: true, onSelected: (_) {}),
        'filter': FilterChip(
            label: const Text('d'), selected: false, onSelected: (_) {}),
        'filter selected': FilterChip(
            label: const Text('e'), selected: true, onSelected: (_) {}),
      };
      await t.pumpWidget(MaterialApp(
        theme: theme,
        home: Scaffold(body: Wrap(children: chips.values.toList())),
      ));
      final chip = theme.chipTheme;
      for (final MapEntry(key: kind, value: w) in chips.entries) {
        final label = (w as dynamic).label as Text;
        final drawn = t
            .renderObject<RenderParagraph>(find.text(label.data!))
            .text
            .style!
            .color!;
        final selected = kind.endsWith('selected');
        final fill = (selected ? chip.selectedColor : chip.backgroundColor) ??
            Colors.transparent;
        for (final under in [
          theme.colorScheme.surface,
          theme.cardTheme.color ?? theme.colorScheme.surface,
        ]) {
          expect(contrast(drawn, Color.alphaBlend(fill, under)),
              greaterThanOrEqualTo(4.5),
              reason: '$kind chip: $drawn on $fill');
        }
      }
    });
  }
}
