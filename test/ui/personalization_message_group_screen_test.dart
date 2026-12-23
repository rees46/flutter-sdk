import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import 'kit_host.dart';
import 'showings_support.dart';

const PersonalizationInboxGroup _group = PersonalizationInboxGroup(
  id: 'orders',
  title: 'Orders',
  details: 'Order and return status updates',
  avatarView: PersonalizationAvatarView.info,
);

/// Message number [n]: the bigger, the newer.
PersonalizationInboxMessage _m(
  int n, {
  String date = 'Today',
  bool unread = false,
  bool clickable = true,
  String? text,
}) => PersonalizationInboxMessage(
  id: '$n',
  title: 'Title $n',
  text: text ?? 'Message $n',
  time: '9:00',
  date: date,
  unread: unread,
  clickable: clickable,
);

/// Messages [from] down to [to], newest first.
PersonalizationInboxPage _page(
  int from,
  int to, {
  bool more = false,
  bool unread = false,
  String date = 'Today',
  Set<int> without = const {},
}) => PersonalizationInboxPage(
  messages: [
    for (var n = from; n >= to; n--)
      if (!without.contains(n)) _m(n, unread: unread, date: date),
  ],
  hasMore: more,
);

/// Pages of the host answered by hand.
class _Loader {
  final List<(int, Completer<PersonalizationInboxPage>)> calls = [];

  Future<PersonalizationInboxPage> call(int page) {
    final completer = Completer<PersonalizationInboxPage>();
    calls.add((page, completer));
    return completer.future;
  }

  List<int> get pages => [for (final (page, _) in calls) page];

  Completer<PersonalizationInboxPage> get last => calls.last.$2;
}

/// The feed in a 402×600 box; the title is 40 of it.
Widget _host(
  Widget screen, {
  GlobalKey<NavigatorState>? navigator,
  EdgeInsets padding = EdgeInsets.zero,
  double height = 600,
}) => MaterialApp(
  navigatorKey: navigator,
  home: MediaQuery(
    data: MediaQueryData(size: const Size(800, 600), padding: padding),
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: 402, height: height, child: screen),
    ),
  ),
);

/// The bubble of message [n]: without the place of the tail and the margins.
Rect _bubble(WidgetTester tester, int n) => tester.getRect(
  find
      .ancestor(
        of: find.text('Message $n'),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is DecoratedBox && widget.decoration is ShapeDecoration,
        ),
      )
      .first,
);

ScrollPosition _position(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(
        of: find.byType(CustomScrollView),
        matching: find.byType(Scrollable),
      ),
    )
    .position;

/// Drags the feed by [dy] and lets it settle: positive — to the older ones.
Future<void> _scroll(WidgetTester tester, double dy) async {
  final position = _position(tester);
  position.jumpTo(
    (position.pixels + dy).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    ),
  );
  await tester.pump();
  await tester.pump();
}

/// The messages now on the screen, the lowest first.
List<int> _shown(WidgetTester tester) => [
  for (var n = 300; n > -50; n--)
    if (find.text('Message $n').evaluate().isNotEmpty &&
        _bubble(tester, n).top < 600 &&
        _bubble(tester, n).bottom > 40)
      n,
];

/// The whole feed from the top: the numbers of the messages and the days over them.
Future<List<Object>> _whole(WidgetTester tester) async {
  await _scroll(tester, 100000);
  await _scroll(tester, 100000);
  final rows = <Object>[];
  while (true) {
    final built = <(double, Object)>[
      for (final element
          in find
              .byWidgetPredicate(
                (widget) =>
                    widget is PersonalizationMessage ||
                    widget is PersonalizationMessageDate,
                skipOffstage: false,
              )
              .evaluate())
        (
          (element.renderObject! as RenderBox).localToGlobal(Offset.zero).dy,
          switch (element.widget) {
            PersonalizationMessage(:final title) => int.parse(
              title!.split(' ').last,
            ),
            final widget => (widget as PersonalizationMessageDate).label,
          },
        ),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    for (final (top, row) in built) {
      // What is built below the screen is not all in its place yet.
      if (top < 600 && !rows.contains(row)) rows.add(row);
    }
    final position = _position(tester);
    if (position.pixels <= position.minScrollExtent) return rows;
    await _scroll(tester, -200);
  }
}

void main() {
  var shops = 0;
  PersonalizationSdk newSdk() =>
      PersonalizationSdk(shopId: 'message-group-shop-${shops++}');

  Future<_Loader> pumpFeed(
    WidgetTester tester,
    PersonalizationInboxPage first, {
    GlobalKey<NavigatorState>? navigator,
    ValueChanged<List<PersonalizationInboxMessage>>? onRead,
    ValueChanged<PersonalizationInboxMessage>? onMessageClick,
    ValueChanged<Object>? onError,
    EdgeInsets padding = EdgeInsets.zero,
  }) async {
    final loader = _Loader();
    await tester.pumpWidget(
      _host(
        PersonalizationMessageGroupScreen(
          group: _group,
          screenName: null,
          loader: loader.call,
          onRead: onRead,
          onMessageClick: onMessageClick,
          onError: onError,
          iconBuilder: kitIcon,
        ),
        navigator: navigator,
        padding: padding,
      ),
    );
    await tester.pump();
    loader.last.complete(first);
    await tester.pump();
    await tester.pump();
    return loader;
  }

  group('feed', () {
    testWidgets('the title of the group stays; the days with their messages, '
        'the old above, the new below, the gaps of the mock-up; a short feed '
        'starts under the title', (tester) async {
      var backs = 0;
      await tester.pumpWidget(
        _host(
          PersonalizationMessageGroupScreen(
            group: _group,
            screenName: null,
            loader: (_) async => PersonalizationInboxPage(
              messages: [
                _m(4),
                _m(3, date: '20 December 2026'),
                _m(2, date: '20 December 2026'),
                _m(1, date: '19 December 2026'),
              ],
            ),
            onBack: () => backs++,
            iconBuilder: kitIcon,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final title = tester.widget<PersonalizationPageTitle>(
        find.byType(PersonalizationPageTitle),
      );
      expect(title.title, 'Orders');
      expect(title.description, 'Order and return status updates');
      final avatar = tester.widget<PersonalizationAvatar>(
        find.byType(PersonalizationAvatar),
      );
      expect(avatar.initials, 'O');
      expect(avatar.view, PersonalizationAvatarView.info);
      await tester.tap(find.bySemanticsLabel('Back'));
      expect(backs, 1);

      Rect day(String label) => tester.getRect(
        find.ancestor(
          of: find.text(label),
          matching: find.byType(PersonalizationMessageDate),
        ),
      );
      final first = day('19 December 2026');
      expect(first.top, 40 + 16);
      expect(first.left, 16);
      expect(first.width, 370);
      expect(_bubble(tester, 1).top - first.bottom, 8);
      expect(_bubble(tester, 1).left, 16);
      final second = day('20 December 2026');
      expect(second.top - _bubble(tester, 1).bottom, 16);
      expect(_bubble(tester, 2).top - second.bottom, 8);
      expect(_bubble(tester, 3).top - _bubble(tester, 2).bottom, 8);
      expect(day('Today').top - _bubble(tester, 3).bottom, 16);
      expect(_bubble(tester, 4).top - day('Today').bottom, 8);
      expect(find.byType(PersonalizationMessageDate), findsNWidgets(3));
    });

    testWidgets('a bubble is at most 85 % of the 370 of the mock-up', (
      tester,
    ) async {
      await pumpFeed(
        tester,
        PersonalizationInboxPage(messages: [_m(1, text: 'Word ' * 60)]),
      );
      final bubble = tester.getRect(
        find
            .ancestor(
              of: find.text('Title 1'),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is DecoratedBox &&
                    widget.decoration is ShapeDecoration,
              ),
            )
            .first,
      );
      expect(bubble.left, 16);
      expect(bubble.width, closeTo(370 * 0.85, 0.01));
    });

    testWidgets('a long feed opens at the newest, above the bottom safe area; '
        'the rows far above are not built', (tester) async {
      await pumpFeed(
        tester,
        _page(200, 1),
        padding: const EdgeInsets.only(bottom: 34),
      );
      expect(_bubble(tester, 200).bottom, 600 - 34 - 16);
      expect(find.text('Message 1', skipOffstage: false), findsNothing);
      expect(
        tester
            .widgetList(
              find.byType(PersonalizationMessage, skipOffstage: false),
            )
            .length,
        lessThan(30),
      );
      expect(find.byType(PersonalizationPageTitle), findsOneWidget);
      await _scroll(tester, 2000);
      expect(find.text('Orders').hitTestable(), findsOne);
      expect(find.text('Message 200'), findsNothing);
    });

    testWidgets('the date is a plain text, a message is one element of the '
        'reader', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpFeed(tester, _page(2, 2));
      expect(
        tester.getSemantics(find.text('Today')),
        matchesSemantics(label: 'Today'),
      );
      expect(find.bySemanticsLabel('Title 2\nMessage 2\n9:00'), findsOne);
      semantics.dispose();
    });

    testWidgets('right to left: the bubbles from the right margin', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          Directionality(
            textDirection: TextDirection.rtl,
            child: PersonalizationMessageGroupScreen(
              group: _group,
              screenName: null,
              loader: (_) async => _page(100, 81),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_bubble(tester, 100).right, 402 - 16);
      expect(_bubble(tester, 100).bottom, 600 - 16);
      expect(_bubble(tester, 100).left, greaterThan(16));
    });

    testWidgets('no messages, even with hasMore; the host\'s text', (
      tester,
    ) async {
      final loader = await pumpFeed(
        tester,
        const PersonalizationInboxPage(messages: [], hasMore: true),
      );
      await tester.pumpAndSettle();
      expect(find.text('No messages here yet.'), findsOneWidget);
      expect(tester.getCenter(find.text('No messages here yet.')).dx, 201);
      expect(loader.pages, [1]);
    });

    testWidgets('no bounded height: by its content, with every page', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SingleChildScrollView(
            child: PersonalizationMessageGroupScreen(
              group: _group,
              screenName: null,
              loader: (page) async => _page(
                60 - 20 * page + 20,
                60 - 20 * page + 1,
                more: page < 3,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(PersonalizationMessage), findsNWidgets(60));
    });
  });

  group('first load', () {
    testWidgets('the loader, the error with Retry and onError, the feed; the '
        'log has the kind of the error only', (tester) async {
      final loader = _Loader();
      final errors = <Object>[];
      final logs = <String?>[];
      final print = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message);
      try {
        await tester.pumpWidget(
          _host(
            PersonalizationMessageGroupScreen(
              group: _group,
              screenName: null,
              loader: loader.call,
              onError: errors.add,
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(PersonalizationLoader), findsOneWidget);
        loader.last.completeError(StateError('?shop_secret=abc'));
        await tester.pump();
      } finally {
        debugPrint = print;
      }
      expect(find.text('Could not load the messages.'), findsOneWidget);
      expect(errors, hasLength(1));
      expect(logs.join(), contains('StateError'));
      expect(logs.join(), isNot(contains('abc')));
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(find.byType(PersonalizationLoader), findsOneWidget);
      loader.last.complete(_page(3, 1));
      await tester.pumpAndSettle();
      expect(find.byType(PersonalizationMessage), findsNWidgets(3));
      expect(loader.pages, [1, 1]);
    });

    testWidgets('a loader given later loads at once', (tester) async {
      Widget screen(Future<PersonalizationInboxPage> Function(int)? loader) =>
          _host(
            PersonalizationMessageGroupScreen(
              group: _group,
              screenName: null,
              loader: loader,
            ),
          );
      await tester.pumpWidget(screen(null));
      await tester.pump();
      expect(find.byType(PersonalizationLoader), findsOneWidget);
      await tester.pumpWidget(screen((_) async => _page(3, 1)));
      await tester.pumpAndSettle();
      expect(find.byType(PersonalizationMessage), findsNWidgets(3));
    });
  });

  group('older pages', () {
    testWidgets('scrolled near the top the next page loads, once; what is on '
        'the screen does not move', (tester) async {
      final loader = await pumpFeed(tester, _page(100, 81, more: true));
      expect(loader.pages, [1]);
      await _scroll(tester, 5000);
      expect(loader.pages, [1, 2]);
      await _scroll(tester, -40);
      await _scroll(tester, 5000);
      expect(loader.pages, [1, 2]);
      expect(find.byType(PersonalizationLoader), findsOneWidget);

      await _scroll(tester, -20);
      final before = _bubble(tester, 83);
      // A repeat (a new message shifted the pages) is not shown twice.
      loader.last.complete(_page(81, 61, more: true));
      await tester.pump();
      await tester.pump();
      expect(_bubble(tester, 83), before);
      expect(find.text('Message 81', skipOffstage: false), findsOneWidget);
      expect(
        _bubble(tester, 81).top - _bubble(tester, 80).bottom,
        8,
        reason: 'one day through the seam of the pages',
      );

      await _scroll(tester, 5000);
      await _scroll(tester, 5000);
      expect(loader.pages, [1, 2, 3]);
      loader.last.complete(_page(60, 58));
      await tester.pump();
      await tester.pump();
      await _scroll(tester, 5000);
      expect(loader.pages, [1, 2, 3]);
      expect(find.text('Message 58'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
    });

    testWidgets('all on the screen with hasMore: it loads on by itself, and '
        'stays at the newest', (tester) async {
      final loader = await pumpFeed(tester, _page(100, 99, more: true));
      expect(loader.pages, [1, 2]);
      loader.last.complete(_page(98, 97, more: true));
      await tester.pump();
      await tester.pump();
      expect(loader.pages, [1, 2, 3]);
      loader.last.complete(_page(96, 80, more: true));
      await tester.pump();
      await tester.pump();
      expect(_bubble(tester, 100).bottom, 600 - 16);
      expect(loader.pages, [1, 2, 3]);
    });

    testWidgets('an empty page with hasMore is the end', (tester) async {
      final loader = await pumpFeed(tester, _page(3, 1, more: true));
      loader.last.complete(
        const PersonalizationInboxPage(messages: [], hasMore: true),
      );
      await tester.pumpAndSettle();
      expect(loader.pages, [1, 2]);
    });

    testWidgets('a host that answers every page with the same one is asked a '
        'few times, not without end', (tester) async {
      final pages = <int>[];
      await tester.pumpWidget(
        _host(
          PersonalizationMessageGroupScreen(
            group: _group,
            screenName: null,
            loader: (page) async {
              pages.add(page);
              return _page(3, 1, more: true);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(pages, [1, 2, 3, 4, 5, 6]);
      expect(find.byType(PersonalizationMessage), findsNWidgets(3));
    });

    testWidgets('a failure: Retry above the feed and onError, no load by '
        'itself; Retry asks the same page', (tester) async {
      final errors = <Object>[];
      final loader = await pumpFeed(
        tester,
        _page(3, 1, more: true),
        onError: errors.add,
      );
      expect(loader.pages, [1, 2]);
      loader.last.completeError(StateError('offline'));
      await tester.pumpAndSettle();
      expect(errors, hasLength(1));
      expect(loader.pages, [1, 2]);
      expect(find.text('Could not load the messages.'), findsNothing);
      expect(
        tester.getRect(find.text('Retry')).bottom,
        lessThan(tester.getRect(find.text('Today')).top),
      );
      // Another size of the screen, a scroll: still not by itself.
      final position = _position(tester);
      ScrollUpdateNotification(
        metrics: position.copyWith(),
        context: position.context.storageContext,
      ).dispatch(position.context.notificationContext);
      await tester.pump();
      expect(loader.pages, [1, 2]);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(loader.pages, [1, 2, 2]);
      expect(find.text('Retry'), findsNothing);
      loader.last.complete(_page(0, 0));
      await tester.pumpAndSettle();
      expect(find.byType(PersonalizationMessage), findsNWidgets(4));
    });
  });

  group('shown again', () {
    Future<(_Loader, GlobalKey<NavigatorState>, List<Object>)> pumpLive(
      WidgetTester tester,
      PersonalizationInboxPage first, {
      double up = 0,
    }) async {
      final key = GlobalKey<NavigatorState>();
      final errors = <Object>[];
      final loader = await pumpFeed(
        tester,
        first,
        navigator: key,
        onError: errors.add,
      );
      if (up > 0) await _scroll(tester, up);
      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      expect(loader.pages, [1, 1]);
      return (loader, key, errors);
    }

    testWidgets('at the bottom: page 1 merged, the new one is shown at the '
        'bottom, the known one updated', (tester) async {
      final (loader, _, _) = await pumpLive(tester, _page(100, 81));
      expect(find.byType(PersonalizationLoader), findsNothing);
      loader.last.complete(
        PersonalizationInboxPage(
          messages: [
            _m(101, date: 'Later'),
            _m(100, text: 'Changed 100'),
            _m(99),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(_bubble(tester, 101).bottom, 600 - 16);
      expect(find.text('Changed 100'), findsOneWidget);
      expect(find.text('Later'), findsOneWidget);
      expect(loader.pages, [1, 1]);
    });

    testWidgets('scrolled up: nothing moves, the new ones are below, twice; '
        'back at the bottom, the next ones are shown', (tester) async {
      final (loader, key, _) = await pumpLive(tester, _page(100, 81), up: 500);
      final before = _bubble(tester, 92);
      loader.last.complete(_page(103, 90));
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(_bubble(tester, 92), before);

      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      loader.last.complete(_page(105, 95));
      await tester.pump();
      await tester.pump();
      expect(_bubble(tester, 92), before);

      await _scroll(tester, -100000);
      await _scroll(tester, -100000);
      expect(_bubble(tester, 105).bottom, 600 - 16);
      expect(_bubble(tester, 101).top - _bubble(tester, 100).bottom, 8);
      for (var n = 101; n < 105; n++) {
        expect(_bubble(tester, n + 1).top - _bubble(tester, n).bottom, 8);
      }

      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      loader.last.complete(_page(106, 100));
      await tester.pumpAndSettle();
      expect(_bubble(tester, 106).bottom, 600 - 16);
      expect(_position(tester).pixels, 0);
      expect(_position(tester).minScrollExtent, 0);
    });

    testWidgets('new ones below while the feed is flung: it goes on from '
        'where it is', (tester) async {
      final (loader, _, _) = await pumpLive(tester, _page(100, 41), up: 800);
      await tester.fling(
        find.byType(CustomScrollView),
        const Offset(0, 100),
        1500,
      );
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      final shown = [
        for (var n = 100; n > 40; n--)
          if (find.text('Message $n').evaluate().isNotEmpty) n,
      ];
      final n = shown[shown.length ~/ 2];
      final before = _bubble(tester, n).top;
      loader.last.complete(_page(102, 90));
      await tester.pump();
      expect(_bubble(tester, n).top, closeTo(before, 0.5));
      await tester.pump(const Duration(milliseconds: 16));
      expect(_bubble(tester, n).top - before, inInclusiveRange(0, 40));
      await tester.pumpAndSettle();
    });

    for (final up in [0.0, 500.0]) {
      testWidgets('page 1 is the truth for its messages, from $up: a removed '
          'one goes, an older one gets to the top, the order is of the '
          'page', (tester) async {
        final (loader, _, _) = await pumpLive(tester, _page(40, 21), up: up);
        final held = _shown(tester).firstWhere((n) => n != 35);
        final before = _bubble(tester, held);
        loader.last.complete(_page(40, 20, without: {35}));
        await tester.pump();
        await tester.pump();
        expect(tester.takeException(), isNull);
        if (up > 0) expect(_bubble(tester, held), before);
        expect(await _whole(tester), [
          'Today',
          for (var n = 20; n <= 40; n++)
            if (n != 35) n,
        ]);
        expect(_bubble(tester, 40).bottom, 600 - 16);
      });
    }

    testWidgets('an unknown one in the middle of page 1 gets to its place; '
        'one removed and one longer below the screen do not move it', (
      tester,
    ) async {
      final (loader, _, _) = await pumpLive(
        tester,
        _page(100, 61, without: {97}),
        up: 1200,
      );
      final held = _shown(tester);
      final before = [for (final n in held) _bubble(tester, n)];
      expect(held.first, lessThan(95));
      final messages = [
        for (final message in _page(100, 80, without: {99}).messages)
          message.id == '98' ? _m(98, text: 'Longer ' * 60) : message,
      ];
      loader.last.complete(PersonalizationInboxPage(messages: messages));
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect([for (final n in held) _bubble(tester, n)], before);
      expect(await _whole(tester), [
        'Today',
        for (var n = 61; n <= 100; n++)
          if (n != 99) n,
      ]);
    });

    testWidgets('the message at the bottom of the screen removed: the ones '
        'above stay; all of them removed — the nearest is there', (
      tester,
    ) async {
      final (loader, key, _) = await pumpLive(tester, _page(100, 41), up: 1200);
      final shown = _shown(tester);
      final before = _bubble(tester, shown[1]);
      loader.last.complete(_page(100, 41, without: {shown.first}));
      await tester.pump();
      await tester.pump();
      expect(_bubble(tester, shown[1]), before);

      final gone = {shown.first, ..._shown(tester)};
      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      loader.last.complete(_page(100, 41, without: gone));
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      final now = _shown(tester);
      final all = [
        for (var n = 100; n > 40; n--)
          if (!gone.contains(n)) n,
      ];
      final near = all.where((n) => n < gone.reduce((a, b) => a < b ? a : b));
      expect(now, contains(near.first));
      expect(await _whole(tester), ['Today', ...all.reversed]);
    });

    testWidgets('at the top, some of the oldest removed: the feed is at its '
        'top at once, not after a scroll back', (tester) async {
      final (loader, _, _) = await pumpLive(tester, _page(100, 81), up: 5000);
      loader.last.complete(_page(100, 81, without: {82, 83, 84}));
      await tester.pump();
      await tester.pump();
      expect(_bubble(tester, 81).top, 40 + 16 + 20 + 8);
      await tester.pumpAndSettle();
      expect(_bubble(tester, 81).top, 40 + 16 + 20 + 8);
    });

    testWidgets('the older pages go on after page 1 is shown again: the next '
        'one, and the last one once more when something was removed', (
      tester,
    ) async {
      for (final removed in [false, true]) {
        final (loader, _, _) = await pumpLive(
          tester,
          _page(100, 81, more: true),
        );
        await _scroll(tester, 5000);
        loader.last.complete(_page(80, 61, more: true));
        await tester.pump();
        expect(loader.pages, [1, 1, 2]);
        loader.calls[1].$2.complete(
          _page(100, 81, more: true, without: {if (removed) 90}),
        );
        await tester.pump();
        await tester.pump();
        await _scroll(tester, 100000);
        await _scroll(tester, 100000);
        expect(loader.pages, [1, 1, 2, removed ? 2 : 3]);
        loader.last.complete(_page(removed ? 79 : 60, 60, more: true));
        await tester.pump();
        await tester.pump();
        await _scroll(tester, 100000);
        await _scroll(tester, 100000);
        expect(loader.pages.last, removed ? 3 : 4);
        loader.last.complete(_page(59, 59));
        await tester.pump();
        await tester.pump();
        expect(await _whole(tester), [
          'Today',
          for (var n = 59; n <= 100; n++)
            if (!removed || n != 90) n,
        ]);
        await tester.pumpWidget(const SizedBox());
      }
    });

    for (final (loaded, fails) in [(1, false), (2, false), (2, true)]) {
      testWidgets('something removed while page ${loaded + 1} is on its way: '
          'its ${fails ? 'failure' : 'answer'} is dropped, the last loaded '
          'page is asked again, nothing is lost on the seam', (tester) async {
        // The host: 100 to 21, by 20.
        final all = [for (var n = 100; n > 20; n--) n];
        final asked = <int>[];
        final errors = <Object>[];
        Completer<void>? held;
        Future<PersonalizationInboxPage> answer(int page) async {
          asked.add(page);
          final messages = [
            for (final n in all.skip(page * 20 - 20).take(20)) _m(n),
          ];
          final more = all.length > page * 20;
          final late = held;
          held = null;
          await late?.future;
          return PersonalizationInboxPage(messages: messages, hasMore: more);
        }

        final key = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          _host(
            PersonalizationMessageGroupScreen(
              group: _group,
              screenName: null,
              loader: answer,
              onError: errors.add,
            ),
            navigator: key,
          ),
        );
        await tester.pumpAndSettle();
        for (var page = 2; page <= loaded; page++) {
          await _scroll(tester, 100000);
          await tester.pumpAndSettle();
        }
        expect(asked, [for (var page = 1; page <= loaded; page++) page]);

        final late = held = Completer<void>();
        await _scroll(tester, 100000);
        expect(asked.last, loaded + 1);
        asked.clear();
        all.remove(90);
        // Not settled: the loader spins.
        key.currentState!.push(pagesOver.values.first());
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        key.currentState!.pop();
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(asked.take(2), [1, loaded == 1 ? 2 : loaded]);
        if (fails) {
          late.completeError(StateError('offline'));
        } else {
          late.complete();
        }
        await tester.pumpAndSettle();
        expect(errors, isEmpty);
        expect(find.text('Retry'), findsNothing);
        for (var i = 0; i < 6; i++) {
          await _scroll(tester, 100000);
          await tester.pumpAndSettle();
        }
        expect(find.byType(PersonalizationLoader), findsNothing);
        expect(await _whole(tester), [
          'Today',
          for (var n = 21; n <= 100; n++)
            if (n != 90) n,
        ]);
      });
    }

    for (final (where, up) in [
      ('at the bottom', 0.0),
      ('in page 1', 500.0),
      ('in page 2', 100000.0),
    ]) {
      testWidgets('midnight between the showings, $where: only page 1 with its '
          'new days stays, the older pages load anew', (tester) async {
        final key = GlobalKey<NavigatorState>();
        final loader = await pumpFeed(
          tester,
          _page(100, 81, more: true),
          navigator: key,
        );
        await _scroll(tester, 5000);
        loader.last.complete(_page(80, 61, more: true));
        await tester.pump();
        await tester.pump();
        await _scroll(tester, -100000);
        if (up > 0) await _scroll(tester, up);
        final late = loader.pages.length > 2 ? loader.last : null;
        // Not settled: the loader of page 3 spins.
        key.currentState!.push(pagesOver.values.first());
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        key.currentState!.pop();
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        final held = _shown(tester).first;
        final before = _bubble(tester, held);
        loader.last.complete(
          PersonalizationInboxPage(
            messages: [
              _m(101),
              ..._page(100, 82, date: 'Yesterday').messages,
            ],
            hasMore: true,
          ),
        );
        await tester.pump();
        await tester.pump();
        // An answer of the feed before midnight.
        late?.complete(_page(60, 41, more: true));
        await tester.pump();
        expect(tester.takeException(), isNull);
        if (up == 500) {
          expect(_bubble(tester, held), before);
        } else {
          expect(_bubble(tester, 101).bottom, 600 - 16);
        }
        loader.calls.removeWhere((call) => call.$2.isCompleted);
        expect(await _whole(tester), [
          'Yesterday',
          for (var n = 82; n <= 100; n++) n,
          'Today',
          101,
        ]);
        expect(loader.pages, [2]);
        loader.last.complete(_page(81, 62, date: 'Yesterday'));
        await tester.pump();
        await tester.pump();
        expect((await _whole(tester)).take(3), ['Yesterday', 62, 63]);
      });
    }

    testWidgets('a taller screen while the new ones are below: no empty place '
        'above the old ones; all fits — under the title', (tester) async {
      final key = GlobalKey<NavigatorState>();
      final loader = _Loader();
      Widget host(double height) => _host(
        PersonalizationMessageGroupScreen(
          group: _group,
          screenName: null,
          loader: loader.call,
        ),
        navigator: key,
        height: height,
      );
      tester.view.physicalSize = const Size(800, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(host(300));
      await tester.pump();
      loader.last.complete(_page(105, 100));
      await tester.pumpAndSettle();
      await _scroll(tester, 5000);
      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      loader.last.complete(_page(115, 100));
      await tester.pumpAndSettle();
      double top() => tester
          .getRect(
            find.ancestor(
              of: find.text('Today'),
              matching: find.byType(PersonalizationMessageDate),
            ),
          )
          .top;
      expect(top(), 40 + 16);
      await tester.pumpWidget(host(800));
      await tester.pumpAndSettle();
      expect(top(), 40 + 16);
      // Nor can it be scrolled there.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(top(), 40 + 16);
      await _scroll(tester, -5000);
      await _scroll(tester, -5000);
      expect(_bubble(tester, 115).bottom, 800 - 16);

      await tester.pumpWidget(host(3000));
      await tester.pumpAndSettle();
      expect(top(), 40 + 16);
      expect(find.byType(PersonalizationMessage), findsNWidgets(16));
    });

    testWidgets('nothing in common: the feed starts anew, from the bottom and '
        'page 2; a page of the old one is dropped', (tester) async {
      final (loader, key, _) = await pumpLive(
        tester,
        _page(100, 81, more: true),
        up: 500,
      );
      await _scroll(tester, 5000);
      expect(loader.pages, [1, 1, 2]);
      final older = loader.last;
      loader.calls[1].$2.complete(_page(200, 181, more: true));
      await tester.pump();
      await tester.pump();
      expect(_bubble(tester, 200).bottom, 600 - 16);
      older.complete(_page(80, 61));
      await tester.pump();
      await _scroll(tester, 5000);
      expect(find.text('Message 80', skipOffstage: false), findsNothing);
      expect(find.text('Message 100', skipOffstage: false), findsNothing);
      expect(loader.pages, [1, 1, 2, 2]);
      expect(key.currentState, isNotNull);
    });

    testWidgets('an answer overtaken by a newer load of page 1 is dropped', (
      tester,
    ) async {
      final (loader, key, _) = await pumpLive(tester, _page(3, 1));
      final old = loader.last;
      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      loader.last.complete(_page(4, 1));
      await tester.pumpAndSettle();
      old.complete(
        PersonalizationInboxPage(
          messages: [
            _m(4, text: 'Old 4'),
            _m(3),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Message 4'), findsOneWidget);
      expect(find.text('Old 4'), findsNothing);
    });

    testWidgets('a failure keeps the feed: onError only', (tester) async {
      final (loader, _, errors) = await pumpLive(tester, _page(3, 1));
      loader.last.completeError(StateError('offline'));
      await tester.pumpAndSettle();
      expect(errors, hasLength(1));
      expect(find.byType(PersonalizationMessage), findsNWidgets(3));
      expect(find.text('Retry'), findsNothing);
    });

    testWidgets('it reports "message_group" on every showing', (tester) async {
      final sdk = newSdk();
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        _host(
          PersonalizationMessageGroupScreen(
            group: _group,
            sdk: sdk,
            loader: (_) async => _page(3, 1),
          ),
          navigator: key,
        ),
      );
      await tester.pumpAndSettle();
      final engine = sdk.popups.engine;
      expect(engine.screen, 'message_group');
      engine.screenOpened('elsewhere');
      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      expect(engine.screen, 'message_group');
    });
  });

  testWidgets('another group starts anew and drops the late answers of the '
      'first; the same one with a new title keeps the feed', (tester) async {
    final read = <String>[];
    final first = _Loader();
    final second = _Loader();
    Widget screen(PersonalizationInboxGroup group, _Loader loader) => _host(
      PersonalizationMessageGroupScreen(
        group: group,
        screenName: null,
        loader: loader.call,
        onRead: (messages) =>
            read.addAll([for (final message in messages) message.id]),
      ),
    );
    await tester.pumpWidget(screen(_group, first));
    await tester.pump();
    first.last.complete(_page(3, 1, more: true, unread: true));
    await tester.pump();
    await tester.pump();
    expect(first.pages, [1, 2]);
    await tester.pumpWidget(
      screen(
        const PersonalizationInboxGroup(id: 'orders', title: 'My orders'),
        first,
      ),
    );
    await tester.pump();
    expect(find.text('My orders'), findsOneWidget);
    expect(find.byType(PersonalizationMessage), findsNWidgets(3));
    expect(first.pages, [1, 2]);

    await tester.pumpWidget(
      screen(
        const PersonalizationInboxGroup(id: 'promo', title: 'Promotions'),
        second,
      ),
    );
    await tester.pump();
    expect(find.byType(PersonalizationMessage), findsNothing);
    expect(find.byType(PersonalizationLoader), findsOneWidget);
    expect(second.pages, [1]);
    first.last.complete(_page(0, -5, unread: true));
    await tester.pump();
    expect(find.byType(PersonalizationMessage), findsNothing);
    second.last.complete(_page(2, 2, unread: true));
    await tester.pumpAndSettle();
    expect(find.byType(PersonalizationMessage), findsOneWidget);
    expect(read, ['3', '2', '1', '2']);
  });

  testWidgets('another group while the feed is flung: the host may call '
      'setState on the end of a scroll', (tester) async {
    var ends = 0;
    late StateSetter set;
    var group = _group;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return NotificationListener<ScrollEndNotification>(
              onNotification: (_) {
                setState(() => ends++);
                return false;
              },
              child: PersonalizationMessageGroupScreen(
                group: group,
                screenName: null,
                loader: (_) async => _page(100, 41),
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, 200),
      2000,
    );
    await tester.pump(const Duration(milliseconds: 16));
    expect(_position(tester).isScrollingNotifier.value, isTrue);
    set(
      () =>
          group = const PersonalizationInboxGroup(id: 'promo', title: 'Promo'),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_bubble(tester, 100).bottom, 600 - 16);
  });

  group('onRead', () {
    testWidgets('the unread of every loaded page, each once, after the frame: '
        'the host may call setState', (tester) async {
      final read = <List<String>>[];
      final key = GlobalKey<NavigatorState>();
      final loader = _Loader();
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) => PersonalizationMessageGroupScreen(
              group: _group,
              screenName: null,
              loader: loader.call,
              onRead: (messages) => setState(
                () => read.add([for (final message in messages) message.id]),
              ),
            ),
          ),
          navigator: key,
        ),
      );
      await tester.pump();
      loader.last.complete(
        PersonalizationInboxPage(
          messages: [_m(4, unread: true), _m(3), _m(2, unread: true)],
          hasMore: true,
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(read, [
        ['4', '2'],
      ]);
      await tester.pump();
      loader.last.complete(_page(1, 0, unread: true));
      await tester.pumpAndSettle();
      expect(read.skip(1), [
        ['1', '0'],
      ]);
      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      loader.last.complete(_page(5, 2, unread: true));
      await tester.pumpAndSettle();
      expect(read.skip(2), [
        ['5', '3'],
      ]);
    });

    testWidgets('what comes under a page over the screen is not read until '
        'the page is closed', (tester) async {
      final read = <String>[];
      final key = GlobalKey<NavigatorState>();
      final loader = _Loader();
      await tester.pumpWidget(
        _host(
          PersonalizationMessageGroupScreen(
            group: _group,
            screenName: null,
            loader: loader.call,
            onRead: (messages) =>
                read.addAll([for (final message in messages) message.id]),
          ),
          navigator: key,
        ),
      );
      await tester.pump();
      key.currentState!.push(pagesOver.values.first());
      await tester.pumpAndSettle();
      loader.last.complete(_page(1, 1, unread: true));
      await tester.pumpAndSettle();
      expect(read, isEmpty);
      key.currentState!.pop();
      await tester.pumpAndSettle();
      expect(read, ['1']);
    });
  });

  testWidgets('a tap on a message with onMessageClick: the whole bubble is '
      'one button; not for clickable false, not without the handler', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final taps = <String>[];
    final page = PersonalizationInboxPage(
      messages: [_m(2, clickable: false), _m(1)],
    );
    await pumpFeed(
      tester,
      page,
      onMessageClick: (message) => taps.add(message.id),
    );
    await tester.tapAt(_bubble(tester, 1).topRight + const Offset(-3, 30));
    await tester.tap(find.text('Message 2'));
    // Beside the bubble.
    await tester.tapAt(_bubble(tester, 1).centerRight + const Offset(20, 0));
    expect(taps, ['1']);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Title 1\nMessage 1\n9:00')),
      matchesSemantics(
        label: 'Title 1\nMessage 1\n9:00',
        isButton: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Title 2\nMessage 2\n9:00')),
      matchesSemantics(label: 'Title 2\nMessage 2\n9:00'),
    );
    await tester.pumpWidget(const SizedBox());
    await pumpFeed(tester, page);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Title 1\nMessage 1\n9:00')),
      matchesSemantics(label: 'Title 1\nMessage 1\n9:00'),
    );
    semantics.dispose();
  });
}
