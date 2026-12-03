import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/cubits/recipe_cubit.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/services/cooking_timers.dart';
import 'package:kitchenowl/styles/themes.dart';
import 'package:kitchenowl/widgets/recipe/step_timers.dart';
import 'package:kitchenowl/widgets/recipe_markdown_body.dart';
import 'package:material_ui/material_ui.dart';

import '../cubits/local_only_transaction_handler.dart';

const recipe = Recipe(
  id: 7,
  name: 'עוגה',
  description: '1. מערבבים קמח וסוכר.\n'
      '2. מכניסים למקפיא לחצי שעה, ואז אופים 25 דקות עד שהעוגה מזהיבה ומתייצבת היטב.\n'
      '3. מגישים.',
);

void main() {
  setUpAll(() async {
    final bytes = File('fonts/Assistant-wght.ttf').readAsBytesSync();
    await (FontLoader(AppThemes.fontFamily)
          ..addFont(Future.value(ByteData.view(bytes.buffer))))
        .load();
  });

  testWidgets('steps: number beside the text, times start timers', (t) async {
    t.view.physicalSize = const Size(400 * 2, 700 * 2);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final timers = CookingTimers.instance;
    addTearDown(() => timers.timers.toList().forEach(timers.remove));
    final cubit =
        RecipeCubit.forTesting(LocalOnlyTransactionHandler(), null, recipe, 1);
    final shot = GlobalKey();
    await t.pumpWidget(MaterialApp(
      theme: AppThemes.light(),
      localizationsDelegates: [
        ...AppLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('he'),
      builder: (context, child) => RepaintBoundary(
        key: shot,
        child: Stack(fit: StackFit.expand, children: [
          child!,
          Overlay(initialEntries: [
            OverlayEntry(builder: (_) => const CookingTimersPill()),
          ]),
        ]),
      ),
      home: RepaintBoundary(
        child: Scaffold(
          body: BlocProvider.value(
            value: cubit,
            child: const Padding(
              padding: EdgeInsets.fromLTRB(16, 140, 16, 0),
              child: RecipeMarkdownBody(recipe: recipe, timerRoute: '/r/7'),
            ),
          ),
        ),
      ),
    ));
    await t.pump();

    // The circle middle is level with the middle of the first line.
    final circle = t.getRect(find.text('1'));
    final step = t.getRect(find.textContaining('מערבבים').first);
    expect((circle.center.dy - step.center.dy).abs(), lessThan(2)); // one line
    expect(circle.left, greaterThan(step.right)); // RTL: number on the right

    await t.tap(find.text('לחצי שעה'));
    await t.tap(find.text('25 דקות'));
    await t.pump();
    expect(timers.timers.map((x) => x.label),
        ['עוגה · לחצי שעה', 'עוגה · 25 דקות']);
    expect(timers.timers.first.left(timers.now).inMinutes, 29);

    await t.tap(find.byIcon(Icons.expand_more_rounded));
    await t.pump();
    expect(t.takeException(), isNull);

    final out = Platform.environment['SHOT'];
    if (out != null) {
      await t.runAsync(() async {
        final img = await (shot.currentContext!.findRenderObject()
                as RenderRepaintBoundary)
            .toImage(pixelRatio: 2);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File(out).writeAsBytesSync(png!.buffer.asUint8List());
      });
    }
  });
}
