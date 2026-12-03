import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/cubits/recipe_browse_cubit.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/models/recipe_filter.dart';
import 'package:kitchenowl/models/tag.dart';

Recipe r(int id, String name,
        {int time = 0,
        List<int> liked = const [],
        List<String> tags = const [],
        String source = ''}) =>
    Recipe(
      id: id,
      name: name,
      source: source,
      time: time,
      likedBy: liked,
      tags: {for (final t in tags) Tag(name: t)},
    );

final own = [
  r(1, 'שקשוקה', time: 25, liked: [7], tags: ['ארוחת בוקר', 'חלבי']),
  r(2, 'מרק עדשים', time: 50, tags: ['מרק', 'פרווה']),
  r(3, 'עוף בתנור', time: 90, liked: [7, 9], tags: ['מנה עיקרית', 'בשרי']),
  r(4, 'סלט', tags: ['סלט']),
];

Future<void> flush() => Future<void>.delayed(Duration.zero);

void main() {
  group('RecipeFilter', () {
    List<String> names(RecipeFilter f) =>
        f.apply(own).map((e) => e.name).toList();

    test('time ranges leave out unknown times', () {
      expect(names(const RecipeFilter(time: RecipeTime.upTo30)), ['שקשוקה']);
      expect(names(const RecipeFilter(time: RecipeTime.upTo60)),
          ['מרק עדשים', 'שקשוקה']);
      expect(names(const RecipeFilter(time: RecipeTime.over60)), ['עוף בתנור']);
    });

    test('liked by any chosen member, type, kosher, search', () {
      expect(names(const RecipeFilter(likedBy: {9})), ['עוף בתנור']);
      expect(names(const RecipeFilter(types: {'מרק', 'סלט'})),
          ['סלט', 'מרק עדשים']);
      expect(names(const RecipeFilter(kosher: RecipeKosher.dairy)), ['שקשוקה']);
      expect(names(const RecipeFilter(query: 'מרק')), ['מרק עדשים']);
    });

    test('site matches the source host without www; copies only on the server',
        () {
      final fromSites = [
        r(1, 'סלט', source: 'https://foody.co.il/foody_recipe/x/'),
        r(2, 'פתיתים', source: 'https://www.10dakot.co.il/recipe/y/'),
        r(3, 'חומוס', source: 'kitchenowl:///recipe/12'),
      ];
      List<String> on(Set<String> sites) => RecipeFilter(sites: sites)
          .apply(fromSites)
          .map((e) => e.name)
          .toList();
      expect(on({'10dakot.co.il'}), ['פתיתים']);
      expect(on({'10dakot.co.il', 'foody.co.il'}), ['פתיתים', 'סלט']);
      expect(const RecipeFilter(sites: {'foody.co.il'}).isEmpty, isFalse);
    });

    test('orders: fastest puts unknown last, loved by likes', () {
      expect(names(const RecipeFilter(sort: RecipeSort.quickest)),
          ['שקשוקה', 'מרק עדשים', 'עוף בתנור', 'סלט']);
      expect(
          names(const RecipeFilter(sort: RecipeSort.liked)).first, 'עוף בתנור');
    });

    test('library and community sources find none of ours', () {
      expect(names(const RecipeFilter(source: RecipeSource.library)), isEmpty);
      expect(names(const RecipeFilter(source: RecipeSource.public)), isEmpty);
      expect(names(const RecipeFilter(source: RecipeSource.mine)).length, 4);
    });

    test('server query and clearing', () {
      const f = RecipeFilter(
          query: ' עוף ',
          likedBy: {7, 9},
          time: RecipeTime.upTo60,
          source: RecipeSource.mine);
      expect(f.toQuery(2, 20), {
        'page': '2',
        'limit': '20',
        'query': 'עוף',
        'source': 'mine',
        'liked_by': '7,9',
        'max_time': '60',
      });
      expect(
          const RecipeFilter(
            time: RecipeTime.over60,
            types: {'מרקים', 'קינוחים'},
            kosher: RecipeKosher.dairy,
            sort: RecipeSort.quickest,
          ).toQuery(0, 10),
          {
            'page': '0',
            'limit': '10',
            'min_time': '61',
            'tags': 'מרקים,קינוחים',
            'sort': 'quickest',
          });
      expect(
          const RecipeFilter(sites: {'foody.co.il', '10dakot.co.il'})
              .toQuery(0, 10)['site'],
          'foody.co.il,10dakot.co.il');
      expect(f.cleared().isEmpty, isTrue);
      expect(f.cleared().query, ' עוף ');
      expect(f.copyWith(time: () => null).time, isNull);
    });
  });

  group('RecipeBrowseCubit', () {
    test('pages the server until an empty page', () async {
      final asked = <int>[];
      final c = RecipeBrowseCubit(
        fetchPage: (f, p, l) async {
          asked.add(p);
          return p < 2 ? [r(p * 10, 'מתכון $p')] : [];
        },
        ownRecipes: () async => own,
        isOffline: () => false,
        pageSize: 1,
      );
      await flush();
      await c.loadMore();
      await c.loadMore();
      await c.loadMore();
      expect(asked, [0, 1, 2]);
      expect(c.state.recipes.length, 2);
      expect(c.state.allLoaded, isTrue);
      await c.close();
    });

    test('a short page ends the list; kosher narrows each page', () async {
      final asked = <int>[];
      final c = RecipeBrowseCubit(
        fetchPage: (f, p, l) async {
          asked.add(p);
          return [
            r(1, 'פשטידה', tags: ['חלבי']),
            r(2, 'עוף', tags: ['בשרי']),
          ];
        },
        ownRecipes: () async => own,
        isOffline: () => false,
        pageSize: 10,
        filter: const RecipeFilter(kosher: RecipeKosher.dairy),
      );
      await flush();
      await c.loadMore();
      expect(asked, [0]);
      expect(c.state.allLoaded, isTrue);
      expect(c.state.recipes.map((e) => e.name), ['פשטידה']);
      await c.close();
    });

    test('a page the kosher filter empties loads the next one', () async {
      final c = RecipeBrowseCubit(
        fetchPage: (f, p, l) async => switch (p) {
          0 => [
              r(1, 'עוף', tags: ['בשרי'])
            ],
          1 => [
              r(2, 'פשטידה', tags: ['חלבי'])
            ],
          _ => [],
        },
        ownRecipes: () async => own,
        isOffline: () => false,
        pageSize: 1,
        filter: const RecipeFilter(kosher: RecipeKosher.dairy),
      );
      await flush();
      await flush();
      expect(c.state.recipes.map((e) => e.name), ['פשטידה']);
      await c.close();
    });

    test('falls back to own recipes when the server cannot browse', () async {
      final c = RecipeBrowseCubit(
        fetchPage: (f, p, l) async => null,
        ownRecipes: () async => own,
        isOffline: () => false,
        pageSize: 1,
        filter: const RecipeFilter(kosher: RecipeKosher.meat),
      );
      await flush();
      expect(c.state.recipes.map((e) => e.name), ['עוף בתנור']);
      expect(c.state.allLoaded, isTrue);
      await c.close();
    });

    test('a failed later page waits for retry', () async {
      var fail = false;
      final c = RecipeBrowseCubit(
        fetchPage: (f, p, l) async =>
            fail ? throw Exception('500') : [r(p, 'x$p')],
        ownRecipes: () async => own,
        isOffline: () => false,
        pageSize: 1,
      );
      await flush();
      fail = true;
      await c.loadMore();
      expect(c.state.failed, isTrue);
      await c.loadMore();
      expect(c.state.recipes.length, 1);
      fail = false;
      await c.retry();
      expect(c.state.recipes.length, 2);
      await c.close();
    });

    test('a failed first page shows ours with a retry from page 0', () async {
      var fail = true;
      final asked = <int>[];
      final c = RecipeBrowseCubit(
        fetchPage: (f, p, l) async {
          asked.add(p);
          if (fail) throw Exception('500');
          return p == 0 ? [r(50, 'שרת')] : [];
        },
        ownRecipes: () async => own,
        isOffline: () => false,
        pageSize: 1,
      );
      await flush();
      expect(c.state.failed, isTrue);
      expect(c.state.recipes.length, 4);
      await c.loadMore(); // no paging while failed
      fail = false;
      await c.retry();
      expect(asked, [0, 0]);
      expect(c.state.recipes.map((e) => e.name), ['שרת']);
      expect(c.state.failed, isFalse);
      await c.close();
    });

    test('refresh keeps the cards until the answer, then replaces them',
        () async {
      var n = 0;
      final c = RecipeBrowseCubit(
        fetchPage: (f, p, l) async => p == 0 ? [r(1, 'v${n++}')] : [],
        ownRecipes: () async => own,
        isOffline: () => false,
        pageSize: 1,
      );
      await flush();
      final refreshing = c.refresh();
      expect(c.state.recipes.map((e) => e.name), ['v0']);
      expect(c.state.loading, isFalse);
      await refreshing;
      expect(c.state.recipes.map((e) => e.name), ['v1']);
      await c.close();
      await c.refresh(); // after close: no throw
    });

    test('a slow answer for an old filter is dropped', () async {
      final c = RecipeBrowseCubit(
        fetchPage: (f, p, l) async {
          if (f.query == 'old')
            await Future<void>.delayed(const Duration(milliseconds: 20));
          return [r(1, f.query)];
        },
        ownRecipes: () async => own,
        isOffline: () => false,
        pageSize: 1,
        filter: const RecipeFilter(query: 'old'),
      );
      c.setFilter(const RecipeFilter(query: 'new'));
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(c.state.recipes.map((e) => e.name), ['new']);
      await c.close();
    });

    test('closing mid-load does not throw', () async {
      final c = RecipeBrowseCubit(
        fetchPage: (f, p, l) async {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          return [];
        },
        ownRecipes: () async => own,
        isOffline: () => false,
        pageSize: 1,
      );
      await c.close();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });

    test('offline never asks the server', () async {
      var asked = 0;
      final c = RecipeBrowseCubit(
        fetchPage: (f, p, l) async {
          asked++;
          return [];
        },
        ownRecipes: () async => own,
        isOffline: () => true,
      );
      await flush();
      expect(asked, 0);
      expect(c.state.recipes.length, 4);
      await c.close();
    });
  });
}
