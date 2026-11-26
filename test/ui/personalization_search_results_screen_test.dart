import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk/src/pigeon/personalization_api.g.dart' as pigeon;

/// Host API that answers `searchFull` from memory: [total] products, a page of the
/// requested limit at a time. While [hold] is set, answers wait for it.
class _FakeHostApi extends pigeon.PersonalizationHostApi {
  static const int total = 200;

  /// Pages asked for, in order.
  final List<int> pages = <int>[];
  Completer<void>? hold;

  /// Pages that fail while listed here.
  final Set<int> failing = <int>{};

  /// `search` events tracked.
  int searches = 0;

  @override
  Future<String> legacySearchFull(
    String query,
    String? paramsJson,
    String? shopId,
  ) async {
    final params = jsonDecode(paramsJson!) as Map<String, dynamic>;
    final page = params['page'] as int;
    final limit = params['limit'] as int;
    pages.add(page);
    await hold?.future;
    if (failing.contains(page)) throw StateError('offline');
    final from = (page - 1) * limit;
    return jsonEncode(<String, Object>{
      'products': <Map<String, Object>>[
        for (int i = from; i < from + limit && i < total; i++)
          <String, Object>{'id': '$i', 'name': 'Item $i', 'price': i},
      ],
      'products_total': total,
    });
  }

  @override
  Future<void> trackSearch(
    String query,
    List<String>? results,
    String? shopId,
  ) async {
    searches++;
  }
}

Widget _host(Widget screen) => MaterialApp(
  home: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(width: 400, height: 600, child: screen),
  ),
);

ScrollPosition _position(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byType(PersonalizationCatalog),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;

/// Physics that do not pull an emptied list back into range by themselves, as the
/// platform defaults do: the jump to the top has to come from the screen.
class _PlainScrollBehavior extends ScrollBehavior {
  const _PlainScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const ClampingScrollPhysics();
}

/// Every card that exists, on screen or in the cache area around it.
int _cards() => find
    .byType(PersonalizationProductCard, skipOffstage: false)
    .evaluate()
    .length;

const int _total = _FakeHostApi.total;

void main() {
  late _FakeHostApi api;
  late PersonalizationSdk sdk;

  setUp(() {
    api = _FakeHostApi();
    sdk = PersonalizationSdk(api: api);
  });

  testWidgets('hearts of the host\'s set, also on the cards loaded later; a '
      'press gives the raw product', (tester) async {
    final changes = <(SearchProduct, bool)>[];
    Widget screen({Set<String> ids = const <String>{}, bool hearts = true}) =>
        _host(
          PersonalizationSearchResultsScreen(
            sdk: sdk,
            query: 'jacket',
            pageSize: 2,
            favoriteIds: ids,
            onFavoriteChanged: hearts
                ? (product, isFavorite) => changes.add((product, isFavorite))
                : null,
          ),
        );
    List<bool> checked() => [
      for (final heart in tester.widgetList<PersonalizationHeartBadge>(
        find.byType(PersonalizationHeartBadge, skipOffstage: false),
      ))
        heart.checked,
    ];
    await tester.pumpWidget(screen(hearts: false));
    await tester.pump();
    expect(checked(), isEmpty);

    await tester.pumpWidget(screen(ids: {'0', '3'}));
    expect(checked(), [true, false]);
    tester
        .widget<PersonalizationCatalog>(find.byType(PersonalizationCatalog))
        .onLoadMore!();
    await tester.pump();
    expect(checked(), [true, false, false, true]);

    await tester.tap(find.byType(PersonalizationHeartBadge).first);
    expect(changes.single.$1.id, '0');
    expect(changes.single.$1.name, 'Item 0');
    expect(changes.single.$2, isFalse);
  });

  testWidgets('infinite scroll asks for the next page half a screen before '
      'the end, once', (tester) async {
    await tester.pumpWidget(
      _host(
        PersonalizationSearchResultsScreen(
          sdk: sdk,
          query: 'jacket',
          infiniteScroll: true,
        ),
      ),
    );
    await tester.pump();
    expect(api.pages, <int>[1]);

    final position = _position(tester);
    position.jumpTo(100);
    await tester.pump();
    expect(api.pages, <int>[1]);

    api.hold = Completer<void>();
    position.jumpTo(
      position.maxScrollExtent - position.viewportDimension / 2 + 1,
    );
    await tester.pump();
    expect(api.pages, <int>[1, 2]);

    // The page is still in flight: scrolling on does not ask for it again.
    position.jumpTo(position.maxScrollExtent);
    await tester.pump();
    expect(api.pages, <int>[1, 2]);

    // Once it is in, the next approach to the end asks for the one after.
    api.hold!.complete();
    api.hold = null;
    await tester.pump();
    position.jumpTo(position.maxScrollExtent);
    await tester.pump();
    expect(api.pages, <int>[1, 2, 3]);
  });

  testWidgets('ten loaded pages keep a screenful of cards, not two hundred', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        PersonalizationSearchResultsScreen(
          sdk: sdk,
          query: 'jacket',
          infiniteScroll: true,
        ),
      ),
    );
    await tester.pump();

    for (int i = 0; i < 100 && api.pages.length < 10; i++) {
      final position = _position(tester);
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
    }
    expect(api.pages, <int>[for (int page = 1; page <= 10; page++) page]);
    // Settle at the real end: the extent of a lazy list is an estimate.
    for (int i = 0; i < 50; i++) {
      final position = _position(tester);
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
      if (position.pixels == position.maxScrollExtent) break;
    }

    expect(find.text('Item 199'), findsOneWidget);
    expect(_cards(), inInclusiveRange(1, 30));
  });

  testWidgets('a new query starts from the top', (tester) async {
    Widget screen(String query) => _host(
      ScrollConfiguration(
        behavior: const _PlainScrollBehavior(),
        child: PersonalizationSearchResultsScreen(sdk: sdk, query: query),
      ),
    );
    await tester.pumpWidget(screen('jacket'));
    await tester.pump();
    _position(tester).jumpTo(1000);
    await tester.pump();
    expect(_position(tester).pixels, 1000);

    await tester.pumpWidget(screen('coat'));
    await tester.pump();

    expect(_position(tester).pixels, 0);
    expect(api.pages, <int>[1, 1]);
  });

  testWidgets('cards go without a rating unless asked for', (tester) async {
    bool showRating() => tester
        .widget<PersonalizationCatalog>(find.byType(PersonalizationCatalog))
        .showRating;

    await tester.pumpWidget(
      _host(PersonalizationSearchResultsScreen(sdk: sdk, query: 'jacket')),
    );
    await tester.pump();
    expect(showRating(), isFalse);

    await tester.pumpWidget(
      _host(
        PersonalizationSearchResultsScreen(
          sdk: sdk,
          query: 'jacket',
          showRating: true,
        ),
      ),
    );
    await tester.pump();
    expect(showRating(), isTrue);
  });

  testWidgets('a failed first page shows the error and retries it', (
    tester,
  ) async {
    final errors = <Object>[];
    api.failing.add(1);
    await tester.pumpWidget(
      _host(
        PersonalizationSearchResultsScreen(
          sdk: sdk,
          query: 'jacket',
          onError: errors.add,
        ),
      ),
    );
    await tester.pump();

    const errorText =
        'Something went wrong. Check your connection and try again.';
    expect(find.text(errorText), findsOneWidget);
    expect(find.text('No results for your request.'), findsNothing);
    // No magnifier over an error: it is not an empty answer.
    expect(
      tester
          .widget<PersonalizationEmptyState>(
            find.byType(PersonalizationEmptyState),
          )
          .showIcon,
      isFalse,
    );
    expect(find.widgetWithText(PersonalizationButton, 'Retry'), findsOneWidget);
    expect(errors, hasLength(1));
    expect(_cards(), 0);
    // No "Found 0 products" above the error.
    expect(find.text('Found'), findsNothing);

    api.failing.clear();
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(find.text('Found'), findsOneWidget);

    expect(api.pages, <int>[1, 1]);
    expect(find.text(errorText), findsNothing);
    expect(find.text('Retry'), findsNothing);
    expect(find.text('Item 0'), findsOneWidget);
    expect(errors, hasLength(1));
    // A retry asks for the page again, it is not a new search.
    expect(api.searches, 1);
  });

  testWidgets('the found count waits for the first page of each request', (
    tester,
  ) async {
    api.hold = Completer<void>();
    Widget screen(String? sortBy) => _host(
      PersonalizationSearchResultsScreen(
        sdk: sdk,
        query: 'jacket',
        sortBy: sortBy,
      ),
    );
    await tester.pumpWidget(screen(null));
    await tester.pump();
    // Loading: the filter button is there, "Found 0 products" is not.
    expect(find.text('Found'), findsNothing);
    expect(find.byType(PersonalizationButton), findsWidgets);

    api.hold!.complete();
    api.hold = null;
    await tester.pump();
    expect(find.text('Found'), findsOneWidget);
    expect(find.text('$_total'), findsOneWidget);

    api.hold = Completer<void>();
    await tester.pumpWidget(screen('price'));
    await tester.pump();
    expect(find.text('Found'), findsNothing);

    api.hold!.complete();
    api.hold = null;
    await tester.pump();
    expect(find.text('Found'), findsOneWidget);
  });

  testWidgets('a failed next page turns load more into retry', (tester) async {
    final errors = <Object>[];
    await tester.pumpWidget(
      _host(
        PersonalizationSearchResultsScreen(
          sdk: sdk,
          query: 'jacket',
          errorText: 'Oops',
          retryText: 'Again',
          onError: errors.add,
        ),
      ),
    );
    await tester.pump();
    PersonalizationCatalog catalog() => tester.widget<PersonalizationCatalog>(
      find.byType(PersonalizationCatalog),
    );
    expect(catalog().loadMoreText, 'Load more');

    api.failing.add(2);
    catalog().onLoadMore!();
    await tester.pump();

    expect(api.pages, <int>[1, 2]);
    expect(errors, hasLength(1));
    expect(catalog().loadMoreText, 'Again');
    expect(catalog().loading, isFalse);
    // The loaded page stays, and the error text is for a failed first page only.
    expect(find.text('Item 0'), findsOneWidget);
    expect(catalog().emptyText, isNot('Oops'));
    expect(find.text('Oops'), findsNothing);

    api.failing.clear();
    catalog().onLoadMore!();
    await tester.pump();

    expect(api.pages, <int>[1, 2, 2]);
    expect(catalog().loadMoreText, 'Load more');
    expect(catalog().count!.shown, 40);
    expect(api.searches, 1);
  });

  testWidgets('infinite scroll stops at a failed page until it is retried', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        PersonalizationSearchResultsScreen(
          sdk: sdk,
          query: 'jacket',
          infiniteScroll: true,
        ),
      ),
    );
    await tester.pump();

    api.failing.add(2);
    final position = _position(tester);
    position.jumpTo(position.maxScrollExtent);
    await tester.pump();
    expect(api.pages, <int>[1, 2]);

    position.jumpTo(position.maxScrollExtent - 1);
    await tester.pump();
    position.jumpTo(position.maxScrollExtent);
    await tester.pump();
    expect(api.pages, <int>[1, 2]);

    final catalog = tester.widget<PersonalizationCatalog>(
      find.byType(PersonalizationCatalog),
    );
    expect(catalog.loadMoreText, 'Retry');
    api.failing.clear();
    catalog.onLoadMore!();
    await tester.pump();
    expect(api.pages, <int>[1, 2, 2]);
  });

  testWidgets('empty error and retry texts fall back to the defaults', (
    tester,
  ) async {
    api.failing.add(1);
    await tester.pumpWidget(
      _host(
        PersonalizationSearchResultsScreen(
          sdk: sdk,
          query: 'jacket',
          errorText: null,
          retryText: '',
        ),
      ),
    );
    await tester.pump();

    expect(
      find.text(PersonalizationSearchResultsScreen.defaultErrorText),
      findsOneWidget,
    );
    expect(find.widgetWithText(PersonalizationButton, 'Retry'), findsOneWidget);

    api.failing
      ..clear()
      ..add(2);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    final catalog = tester.widget<PersonalizationCatalog>(
      find.byType(PersonalizationCatalog),
    );
    catalog.onLoadMore!();
    await tester.pump();
    expect(api.pages, <int>[1, 1, 2]);
    expect(
      tester
          .widget<PersonalizationCatalog>(find.byType(PersonalizationCatalog))
          .loadMoreText,
      'Retry',
    );
  });

  testWidgets('the title stands at the top, the cards 24 under it: its 8 and '
      'the 16 of the grid', (tester) async {
    await tester.pumpWidget(
      _host(PersonalizationSearchResultsScreen(sdk: sdk, query: 'jacket')),
    );
    await tester.pump();
    final title = tester.getRect(
      find.byType(PersonalizationSearchResultsTitle),
    );
    final card = tester.getRect(find.byType(PersonalizationProductCard).first);
    expect(title.top, 0);
    expect(card.top - title.bottom, 24);
  });
}
