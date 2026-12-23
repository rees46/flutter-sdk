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
}) => PersonalizationInboxPage(
  messages: [for (var n = from; n >= to; n--) _m(n, unread: unread)],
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
}) => MaterialApp(
  navigatorKey: navigator,
  home: MediaQuery(
    data: MediaQueryData(size: const Size(800, 600), padding: padding),
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: 402, height: 600, child: screen),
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
      expect(pages, [1, 2, 3, 4]);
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
