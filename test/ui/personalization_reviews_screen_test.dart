import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import 'kit_host.dart';
import 'showings_support.dart';

/// The host's loader of the tests: the pages asked for, each answered by the test.
class _Loader {
  final List<int> pages = [];
  final List<Completer<PersonalizationReviewsPage>> calls = [];

  Future<PersonalizationReviewsPage> call(int page) {
    pages.add(page);
    calls.add(Completer<PersonalizationReviewsPage>());
    return calls.last.future;
  }

  Completer<PersonalizationReviewsPage> get last => calls.last;
}

PersonalizationReviewRecord _review(
  String id, {
  String? name,
  String? statusText,
  PersonalizationStatusView status = PersonalizationStatusView.info,
  List<ImageProvider> photos = const [],
}) => PersonalizationReviewRecord(
  id: id,
  name: name ?? 'Product $id',
  rating: 4,
  date: '19 September 2025',
  time: '10:35',
  sections: [PersonalizationReviewSection(title: 'Comment', text: 'Text $id')],
  statusText: statusText,
  status: status,
  photos: photos,
);

/// Reviews [from]…[to]: new objects every time, as a host makes them.
List<PersonalizationReviewRecord> _range(int from, int to) => [
  for (var i = from; i <= to; i++) _review('$i'),
];

PersonalizationReviewsPage _page(
  List<PersonalizationReviewRecord> reviews, {
  bool hasMore = false,
  int? total,
  int waiting = 0,
}) => PersonalizationReviewsPage(
  reviews: reviews,
  hasMore: hasMore,
  total: total,
  waitingCount: waiting,
);

/// By its content, so every review is in the tree; 402 wide, as in the mock-up.
Widget _tall(Widget screen) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: 402, child: screen),
      ),
    ),
  ),
);

Widget _host(Widget screen, {EdgeInsets padding = EdgeInsets.zero}) =>
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(size: const Size(800, 600), padding: padding),
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: 402, height: 600, child: screen),
        ),
      ),
    );

List<String?> _shown(WidgetTester tester) => [
  for (final review in tester.widgetList<PersonalizationUserReview>(
    find.byType(PersonalizationUserReview, skipOffstage: false),
  ))
    review.productName,
];

List<String> _names(int from, int to) => [
  for (var i = from; i <= to; i++) 'Product $i',
];

PersonalizationButton? _more(WidgetTester tester) => tester
    .widgetList<PersonalizationButton>(
      find.byWidgetPredicate(
        (widget) =>
            widget is PersonalizationButton && widget.label == 'Load more',
        skipOffstage: false,
      ),
    )
    .firstOrNull;

/// The toast of an error stays 2 seconds: let it go before the test ends.
Future<void> _toastGone(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pumpAndSettle();
}

final Finder _row = find.widgetWithText(
  PersonalizationMenuItem,
  'Waiting for your reviews',
);

void main() {
  var shops = 0;
  PersonalizationSdk newSdk() =>
      PersonalizationSdk(shopId: 'reviews-shop-${shops++}');

  group('list', () {
    testWidgets('the mock-up: the title, the row of the waiting in a frame of '
        '370x58, "Your reviews", the reviews 12 / 1 / 12 apart, Count and '
        '"Load more"', (tester) async {
      var waits = 0;
      var backs = 0;
      final products = <String>[];
      await tester.pumpWidget(
        _tall(
          PersonalizationReviewsScreen(
            screenName: null,
            loader: (_) async =>
                _page(_range(1, 3), hasMore: true, total: 55, waiting: 33),
            onWaitingClick: () => waits++,
            onProductClick: (review) => products.add(review.id),
            onBack: () => backs++,
            iconBuilder: kitIcon,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final title = tester.getRect(find.byType(PersonalizationPageTitle));
      expect(title, const Rect.fromLTWH(16, 0, 370, 40));

      expect(tester.getRect(_row), const Rect.fromLTWH(33, 69, 336, 32));
      final item = tester.widget<PersonalizationMenuItem>(_row);
      expect(item.badge, '33');
      expect(item.showChevron, isTrue);
      final frame = find.ancestor(
        of: _row,
        matching: find.byType(DecoratedBox),
      );
      expect(tester.getRect(frame.first), const Rect.fromLTWH(16, 56, 370, 58));
      final box =
          tester.widget<DecoratedBox>(frame.first).decoration as BoxDecoration;
      expect(box.color, isNull);
      expect(
        box.border,
        Border.all(color: PersonalizationColors.light.lineGeneric),
      );
      expect(box.borderRadius, BorderRadius.circular(16));

      final head = find.text('Your reviews');
      expect(tester.getRect(head).top, 130);
      expect(tester.getRect(head).height, 32);
      final style = kitTextStyle(tester, 'Your reviews');
      expect(style.fontSize, 20);
      expect(style.fontWeight, FontWeight.w600);

      final reviews = find.byType(PersonalizationUserReview);
      final first = tester.getRect(reviews.at(0));
      expect(first.topLeft, const Offset(16, 174));
      expect(first.width, 370);
      expect(tester.getRect(reviews.at(1)).top - first.bottom, 25);
      final line = find.byWidgetPredicate(
        (widget) =>
            widget is ColoredBox &&
            widget.color == PersonalizationColors.light.lineGeneric,
      );
      expect(line, findsNWidgets(2));
      expect(
        tester.getRect(line.first),
        Rect.fromLTWH(16, first.bottom + 12, 370, 1),
      );

      final last = tester.getRect(reviews.last);
      final count = find.byType(PersonalizationCount);
      final drawn = tester.widget<PersonalizationCount>(count);
      expect(
        (drawn.prefix, drawn.shown, drawn.separator, drawn.total),
        ('Showed', 3, 'from', 55),
      );
      expect(tester.getRect(count).top - last.bottom, 32);
      final more = find.widgetWithText(PersonalizationButton, 'Load more');
      expect(tester.getRect(more).top - tester.getRect(count).bottom, 16);
      expect(tester.getRect(more).size, const Size(370, 40));
      expect(_more(tester)!.view, PersonalizationButtonView.secondary);
      expect(_more(tester)!.iconStart, PersonalizationIcons.arrowRotateCw);
      expect(
        tester.getRect(find.byType(PersonalizationReviewsScreen)).bottom -
            tester.getRect(more).bottom,
        16,
      );

      await tester.tap(find.text('Waiting for your reviews'));
      expect(waits, 1);
      // The frame is pressed as a whole, once.
      await tester.tapAt(const Offset(200, 59));
      expect(waits, 2);
      await tester.tap(find.text('Product 2'));
      expect(products, ['2']);
      await tester.tap(find.bySemanticsLabel('Back'));
      expect(backs, 1);
    });

    testWidgets('no row without its handler or with nobody waiting; no Count '
        'without a total, no button at the end; no product handler — not a '
        'button', (tester) async {
      Future<void> pump(int waiting, VoidCallback? onWaitingClick) async {
        await tester.pumpWidget(
          _tall(
            PersonalizationReviewsScreen(
              key: UniqueKey(),
              screenName: null,
              loader: (_) async => _page(_range(1, 1), waiting: waiting),
              onWaitingClick: onWaitingClick,
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      for (final (waiting, handler) in <(int, VoidCallback?)>[
        (3, null),
        (0, () {}),
      ]) {
        await pump(waiting, handler);
        expect(_row, findsNothing);
        expect(tester.getRect(find.text('Your reviews')).top, 56);
        expect(find.byType(PersonalizationCount), findsNothing);
        expect(_more(tester), isNull);
        final review = find.byType(PersonalizationUserReview);
        expect(
          tester.widget<PersonalizationUserReview>(review).onProductTap,
          isNull,
        );
        // Nothing under the reviews: the margin only.
        expect(
          tester.getRect(find.byType(PersonalizationReviewsScreen)).bottom -
              tester.getRect(review).bottom,
          16,
        );
      }
      await pump(3, () {});
      expect(_row, findsOneWidget);
    });

    testWidgets('the end of the list stays above the bottom safe area', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          PersonalizationReviewsScreen(
            screenName: null,
            loader: (_) async => _page(_range(1, 10), hasMore: true),
          ),
          padding: const EdgeInsets.only(bottom: 34),
        ),
      );
      await tester.pumpAndSettle();
      // Lazily: not every review is built.
      expect(_shown(tester).length, lessThan(10));
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -9000));
      await tester.pumpAndSettle();
      expect(
        tester
            .getRect(find.widgetWithText(PersonalizationButton, 'Load more'))
            .bottom,
        600 - 34 - 16,
      );
    });

    testWidgets('the status of a review comes from the host', (tester) async {
      await tester.pumpWidget(
        _tall(
          PersonalizationReviewsScreen(
            screenName: null,
            loader: (_) async => _page([
              _review(
                '1',
                statusText: 'On moderation',
                status: PersonalizationStatusView.warning,
              ),
              _review('2'),
            ]),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final status = tester.widget<PersonalizationStatus>(
        find.byType(PersonalizationStatus),
      );
      expect(status.label, 'On moderation');
      expect(status.view, PersonalizationStatusView.warning);
      expect(status.size, PersonalizationStatusSize.sm);
    });

    testWidgets('a photo opens the viewer at it, with no removal', (
      tester,
    ) async {
      final photos = [
        await kitPicture(tester),
        await kitPicture(tester, color: Colors.red),
      ];
      await tester.pumpWidget(
        _tall(
          PersonalizationReviewsScreen(
            screenName: null,
            loader: (_) async => _page([_review('1', photos: photos)]),
            iconBuilder: kitIcon,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Photo 2 of 2'));
      await tester.pumpAndSettle();
      final viewer = tester.widget<PersonalizationReviewPhotoViewer>(
        find.byType(PersonalizationReviewPhotoViewer),
      );
      expect(viewer.photos, photos);
      expect(viewer.initialIndex, 1);
      expect(viewer.onRemove, isNull);
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(PersonalizationReviewPhotoViewer), findsNothing);
    });

    testWidgets('the viewer goes with the screen, with a page over it, with '
        'another instance', (tester) async {
      final photo = await kitPicture(tester);
      final key = GlobalKey<NavigatorState>();
      Widget app(Widget home) => MaterialApp(navigatorKey: key, home: home);
      Widget screen(PersonalizationSdk sdk) => Scaffold(
        body: PersonalizationReviewsScreen(
          screenName: null,
          sdk: sdk,
          loader: (_) async => _page([
            _review('1', photos: [photo]),
          ]),
          iconBuilder: kitIcon,
        ),
      );
      final viewer = find.byType(PersonalizationReviewPhotoViewer);
      Future<void> open() async {
        await tester.pumpAndSettle();
        await tester.tap(find.bySemanticsLabel('Photo 1 of 1'));
        await tester.pumpAndSettle();
        expect(viewer, findsOneWidget);
      }

      await tester.pumpWidget(app(screen(newSdk())));
      await open();
      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      expect(viewer, findsNothing);

      await open();
      await tester.pumpWidget(app(screen(newSdk())));
      await tester.pumpAndSettle();
      expect(viewer, findsNothing);

      await open();
      await tester.pumpWidget(app(const SizedBox()));
      await tester.pumpAndSettle();
      expect(viewer, findsNothing);
      expect(key.currentState!.canPop(), isFalse);

      final page = MaterialPageRoute<void>(builder: (_) => screen(newSdk()));
      key.currentState!.push(page);
      await open();
      key.currentState!.removeRoute(page);
      await tester.pumpAndSettle();
      expect(viewer, findsNothing);
      expect(key.currentState!.canPop(), isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('in a tab with its own navigator: a page there and another '
        'tab close the viewer', (tester) async {
      final photo = await kitPicture(tester);
      final inner = GlobalKey<NavigatorState>();
      final tab = ValueNotifier<int>(0);
      addTearDown(tab.dispose);
      await tester.pumpWidget(
        tabApp(
          inner,
          tab,
          PersonalizationReviewsScreen(
            screenName: null,
            loader: (_) async => _page([
              _review('1', photos: [photo]),
            ]),
            iconBuilder: kitIcon,
          ),
        ),
      );
      final viewer = find.byType(
        PersonalizationReviewPhotoViewer,
        skipOffstage: false,
      );
      for (final leave in <Future<void> Function()>[
        () =>
            openAndClose(tester, inner.currentState!, pagesOver.values.first()),
        () async {
          tab.value = 1;
          await tester.pumpAndSettle();
          tab.value = 0;
        },
      ]) {
        await tester.pumpAndSettle();
        await tester.tap(find.bySemanticsLabel('Photo 1 of 1'));
        await tester.pumpAndSettle();
        expect(viewer, findsOneWidget);
        await leave();
        await tester.pumpAndSettle();
        expect(viewer, findsNothing);
      }
    });
  });

  group('no reviews', () {
    testWidgets('nobody waiting: star, the text and "Start shopping" with its '
        'handler only', (tester) async {
      var shopping = 0;
      for (final handler in <VoidCallback?>[() => shopping++, null]) {
        await tester.pumpWidget(
          _host(
            PersonalizationReviewsScreen(
              key: UniqueKey(),
              screenName: null,
              loader: (_) async => _page(const []),
              onWaitingClick: () {},
              onStartShopping: handler,
              iconBuilder: kitIcon,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final state = tester.widget<PersonalizationState>(
          find.byType(PersonalizationState),
        );
        expect(state.icon, PersonalizationIcons.star);
        expect(state.message, 'You have not left any reviews yet.');
        expect(find.text('Your reviews'), findsNothing);
        final button = find.text('Start shopping');
        if (handler == null) {
          expect(button, findsNothing);
        } else {
          await tester.tap(button);
          expect(shopping, 1);
        }
      }
    });

    testWidgets('somebody waiting: the row, the state under it without the '
        'button, no subtitle', (tester) async {
      await tester.pumpWidget(
        _host(
          PersonalizationReviewsScreen(
            screenName: null,
            loader: (_) async => _page(const [], waiting: 2),
            onWaitingClick: () {},
            onStartShopping: () {},
            iconBuilder: kitIcon,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_row, findsOneWidget);
      final state = find.byType(PersonalizationState);
      expect(tester.widget<PersonalizationState>(state).actionText, isNull);
      expect(tester.getRect(state).top, 40 + 16 + 58);
      expect(find.text('Start shopping'), findsNothing);
      expect(find.text('Your reviews'), findsNothing);
    });
  });

  group('loading', () {
    testWidgets('the loader, then an error with Retry and onError, then the '
        'reviews; the log has the kind of the error only', (tester) async {
      final loader = _Loader();
      final errors = <Object>[];
      final logs = <String?>[];
      final print = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message);
      try {
        await tester.pumpWidget(
          _host(
            PersonalizationReviewsScreen(
              screenName: null,
              loader: loader.call,
              onError: errors.add,
              iconBuilder: kitIcon,
            ),
          ),
        );
        await tester.pump();
        expect(loader.pages, [1]);
        expect(find.byType(PersonalizationLoader), findsOneWidget);
        loader.last.completeError(StateError('?shop_secret=abc'));
        await tester.pump();
      } finally {
        debugPrint = print;
      }
      expect(find.text('Could not load the reviews.'), findsOneWidget);
      expect(errors, [isA<StateError>()]);
      expect(logs.join(), contains('StateError'));
      expect(logs.join(), isNot(contains('abc')));

      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(find.byType(PersonalizationLoader), findsOneWidget);
      expect(loader.pages, [1, 1]);
      loader.last.complete(_page(_range(1, 1)));
      await tester.pumpAndSettle();
      expect(_shown(tester), _names(1, 1));
    });

    testWidgets('without a loader the loader spins; given later it loads at '
        'once, after the build', (tester) async {
      await tester.pumpWidget(
        _host(const PersonalizationReviewsScreen(screenName: null)),
      );
      await tester.pump();
      expect(find.byType(PersonalizationLoader), findsOneWidget);
      final store = ValueNotifier<int>(0);
      addTearDown(store.dispose);
      await tester.pumpWidget(
        _host(
          ValueListenableBuilder<int>(
            valueListenable: store,
            builder: (_, _, _) => PersonalizationReviewsScreen(
              screenName: null,
              loader: (_) async {
                store.value++;
                return _page(_range(1, 1));
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_shown(tester), _names(1, 1));
    });

    testWidgets('pages: "Load more" is off while one loads, repeats by id go, '
        'the waiting are of page 1, an empty page is the end', (tester) async {
      final loader = _Loader();
      await tester.pumpWidget(
        _tall(
          PersonalizationReviewsScreen(
            screenName: null,
            loader: loader.call,
            onWaitingClick: () {},
          ),
        ),
      );
      await tester.pump();
      loader.last.complete(
        _page(
          [..._range(1, 3), _review('2')],
          hasMore: true,
          total: 9,
          waiting: 4,
        ),
      );
      await tester.pumpAndSettle();
      expect(_shown(tester), _names(1, 3));

      final press = _more(tester)!.onPressed!;
      press();
      press();
      await tester.pump();
      expect(loader.pages, [1, 2]);
      expect(_more(tester)!.onPressed, isNull);
      expect(_shown(tester), _names(1, 3));
      loader.last.complete(
        _page(_range(3, 5), hasMore: true, total: 9, waiting: 1),
      );
      await tester.pumpAndSettle();
      expect(_shown(tester), _names(1, 5));
      expect(tester.widget<PersonalizationMenuItem>(_row).badge, '4');
      expect(
        tester
            .widget<PersonalizationCount>(find.byType(PersonalizationCount))
            .shown,
        5,
      );

      _more(tester)!.onPressed!();
      await tester.pump();
      expect(loader.pages, [1, 2, 3]);
      loader.last.complete(_page(const [], hasMore: true));
      await tester.pumpAndSettle();
      expect(_shown(tester), _names(1, 5));
      expect(_more(tester), isNull);
    });

    testWidgets('a page that fails: the list stays, the button works again, '
        'onError and the toast on top', (tester) async {
      final loader = _Loader();
      final errors = <Object>[];
      await tester.pumpWidget(
        _tall(
          PersonalizationReviewsScreen(
            screenName: null,
            loader: loader.call,
            onError: errors.add,
          ),
        ),
      );
      await tester.pump();
      loader.last.complete(_page(_range(1, 2), hasMore: true));
      await tester.pumpAndSettle();
      _more(tester)!.onPressed!();
      await tester.pump();
      loader.last.completeError(StateError('offline'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(errors, hasLength(1));
      final toast = find.byType(PersonalizationToast);
      expect(
        tester.widget<PersonalizationToast>(toast).text,
        'Could not load more reviews. Try again.',
      );
      expect(tester.getRect(toast).top, 16);
      expect(_shown(tester), _names(1, 2));
      _more(tester)!.onPressed!();
      await tester.pump();
      expect(loader.pages, [1, 2, 2]);
      loader.last.complete(_page(_range(3, 4)));
      await _toastGone(tester);
      expect(_shown(tester), _names(1, 4));
      expect(_more(tester), isNull);
    });
  });

  group('showings', () {
    Future<(GlobalKey<NavigatorState>, _Loader)> pumpLive(
      WidgetTester tester, {
      PersonalizationSdk? sdk,
      ValueChanged<Object>? onError,
      bool second = true,
    }) async {
      final loader = _Loader();
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: key,
          home: Scaffold(
            body: SingleChildScrollView(
              child: PersonalizationReviewsScreen(
                sdk: sdk,
                screenName: sdk == null
                    ? null
                    : PersonalizationReviewsScreen.defaultScreenName,
                loader: loader.call,
                onError: onError,
                onWaitingClick: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      loader.last.complete(
        _page(_range(1, 2), hasMore: true, total: 5, waiting: 2),
      );
      await tester.pumpAndSettle();
      if (second) {
        _more(tester)!.onPressed!();
        await tester.pump();
        loader.last.complete(_page(_range(3, 4), hasMore: true, total: 5));
        await tester.pumpAndSettle();
        expect(_shown(tester), _names(1, 4));
      }
      return (key, loader);
    }

    Future<void> showAgain(
      WidgetTester tester,
      GlobalKey<NavigatorState> key,
    ) => openAndClose(tester, key.currentState!, pagesOver.values.first());

    testWidgets('page 1 the same: the pages stay, only the waiting and the '
        'total are new', (tester) async {
      final (key, loader) = await pumpLive(tester);
      await showAgain(tester, key);
      expect(loader.pages, [1, 2, 1]);
      // The list is on the screen while it loads.
      expect(find.byType(PersonalizationLoader), findsNothing);
      expect(_shown(tester), _names(1, 4));
      loader.last.complete(
        _page(_range(1, 2), hasMore: true, total: 6, waiting: 1),
      );
      await tester.pumpAndSettle();
      expect(_shown(tester), _names(1, 4));
      expect(tester.widget<PersonalizationMenuItem>(_row).badge, '1');
      final count = tester.widget<PersonalizationCount>(
        find.byType(PersonalizationCount),
      );
      expect((count.shown, count.total), (4, 6));
      _more(tester)!.onPressed!();
      expect(loader.pages.last, 3);
    });

    testWidgets('page 1 changed — another review, another content, one less — '
        'takes the place of everything, its hasMore too', (tester) async {
      for (final next in [
        [_review('0'), _review('1')],
        [_review('1'), _review('2', statusText: 'Published')],
        [_review('1')],
      ]) {
        final (key, loader) = await pumpLive(tester);
        await showAgain(tester, key);
        loader.last.complete(_page(next));
        await tester.pumpAndSettle();
        expect(_shown(tester), [for (final review in next) review.name]);
        expect(_more(tester), isNull);
        expect(find.byType(PersonalizationCount), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a page on its way when page 1 has changed is dropped, when '
        'it is the same is added', (tester) async {
      for (final changed in [true, false]) {
        final (key, loader) = await pumpLive(tester, second: false);
        _more(tester)!.onPressed!();
        await tester.pump();
        final older = loader.last;
        await showAgain(tester, key);
        loader.last.complete(
          _page(changed ? _range(0, 1) : _range(1, 2), hasMore: true),
        );
        await tester.pumpAndSettle();
        expect(_more(tester)!.onPressed, changed ? isNotNull : isNull);
        older.complete(_page(_range(3, 4)));
        await tester.pumpAndSettle();
        expect(_shown(tester), changed ? _names(0, 1) : _names(1, 4));
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a failure is onError only; an answer overtaken by a newer '
        'load is dropped', (tester) async {
      final errors = <Object>[];
      final (key, loader) = await pumpLive(tester, onError: errors.add);
      await showAgain(tester, key);
      loader.last.completeError(StateError('offline'));
      await tester.pumpAndSettle();
      expect(errors, hasLength(1));
      expect(find.byType(PersonalizationToast), findsNothing);
      expect(_shown(tester), _names(1, 4));

      await showAgain(tester, key);
      final old = loader.last;
      await showAgain(tester, key);
      loader.last.complete(_page(_range(7, 8)));
      await tester.pumpAndSettle();
      old.complete(_page(_range(5, 6)));
      await tester.pumpAndSettle();
      expect(_shown(tester), _names(7, 8));
    });

    testWidgets('a failed page while another page is over the screen: no '
        'toast; an answer after the screen is gone does nothing', (
      tester,
    ) async {
      final errors = <Object>[];
      final (key, loader) = await pumpLive(
        tester,
        onError: errors.add,
        second: false,
      );
      _more(tester)!.onPressed!();
      await tester.pump();
      key.currentState!.push(pagesOver.values.first());
      await tester.pumpAndSettle();
      loader.last.completeError(StateError('offline'));
      await tester.pumpAndSettle();
      expect(errors, hasLength(1));
      expect(find.byType(PersonalizationToast), findsNothing);
      key.currentState!.pop();
      await tester.pumpAndSettle();
      _more(tester)!.onPressed!();
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      for (final call in loader.calls.where((call) => !call.isCompleted)) {
        call.completeError(StateError('gone'));
      }
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(errors, hasLength(1));
    });

    testWidgets('another instance: the screen starts anew', (tester) async {
      final loader = _Loader();
      Widget screen(PersonalizationSdk sdk) =>
          _tall(PersonalizationReviewsScreen(sdk: sdk, loader: loader.call));
      await tester.pumpWidget(screen(newSdk()));
      await tester.pump();
      final late = loader.last;
      await tester.pumpWidget(screen(newSdk()));
      await tester.pump();
      expect(loader.pages, [1, 1]);
      late.complete(_page(_range(1, 2)));
      await tester.pump();
      expect(find.byType(PersonalizationLoader), findsOneWidget);
      loader.last.complete(_page(_range(3, 3)));
      await tester.pumpAndSettle();
      expect(_shown(tester), _names(3, 3));
    });

    testWidgets('it reports "reviews" on every showing; null nothing', (
      tester,
    ) async {
      final sdk = newSdk();
      final engine = sdk.popups.engine;
      final (key, _) = await pumpLive(tester, sdk: sdk);
      expect(engine.screen, 'reviews');
      engine.screenOpened('elsewhere');
      await showAgain(tester, key);
      expect(engine.screen, 'reviews');

      final other = newSdk();
      await tester.pumpWidget(
        _host(PersonalizationReviewsScreen(sdk: other, screenName: null)),
      );
      await tester.pump();
      expect(other.popups.engine.screen, isNull);
    });
  });
}
