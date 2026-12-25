import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk/src/ui/components/personalization_icon_button.dart';

import 'kit_host.dart';
import 'showings_support.dart';

const List<PersonalizationInboxGroup> _groups = [
  PersonalizationInboxGroup(
    id: 'orders',
    title: 'Orders',
    details: 'Order and return status updates',
    time: 'Now',
    unreadCount: 5,
    avatarView: PersonalizationAvatarView.info,
  ),
  PersonalizationInboxGroup(
    id: 'promo',
    title: 'Promotions',
    details: 'New deals, arrivals and special offers',
    time: '9:00',
    unreadCount: 2,
    initials: '%',
    avatarView: PersonalizationAvatarView.danger,
  ),
  PersonalizationInboxGroup(id: 'bonuses', title: 'bonuses'),
];

const List<PersonalizationInboxGroup> _read = [
  PersonalizationInboxGroup(id: 'orders', title: 'Orders'),
];

/// Calls of the host answered by hand.
class _Calls<T> {
  final List<Completer<T>> calls = [];

  Future<T> call() {
    final completer = Completer<T>();
    calls.add(completer);
    return completer.future;
  }

  Completer<T> get last => calls.last;
}

typedef _Loader = _Calls<List<PersonalizationInboxGroup>>;

/// The screen in a 402-wide box, as in the mock-up.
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

List<PersonalizationMessageGroup> _cards(WidgetTester tester) => tester
    .widgetList<PersonalizationMessageGroup>(
      find.byType(PersonalizationMessageGroup),
    )
    .toList();

List<int> _badges(WidgetTester tester) => [
  for (final card in _cards(tester)) card.unreadCount,
];

final Finder _readAll = find.bySemanticsLabel('Mark all as read');

/// The toast of an error stays 2 seconds: let it go before the test ends.
Future<void> _toastGone(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pumpAndSettle();
}

const String _readAllError = 'Could not mark the messages as read. Try again.';

void main() {
  var shops = 0;
  PersonalizationSdk newSdk() =>
      PersonalizationSdk(shopId: 'messages-shop-${shops++}');

  group('list', () {
    testWidgets('the title with back, the cards as the host gives them: 16 '
        'from the sides and the title, 8 between', (tester) async {
      var backs = 0;
      final taps = <String>[];
      await tester.pumpWidget(
        _host(
          PersonalizationMessagesScreen(
            screenName: null,
            loader: () async => _groups,
            onGroupClick: (group) => taps.add(group.id),
            onBack: () => backs++,
            iconBuilder: kitIcon,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Messages'), findsOneWidget);
      final cards = _cards(tester);
      expect(
        [for (final card in cards) card.title],
        ['Orders', 'Promotions', 'bonuses'],
      );
      expect(cards.first.details, 'Order and return status updates');
      expect(cards.first.time, 'Now');
      expect(cards.first.avatarView, PersonalizationAvatarView.info);
      // The first letter of the title unless the host gives its own.
      expect([for (final card in cards) card.initials], ['O', '%', 'B']);
      expect(_badges(tester), [5, 2, 0]);

      final finder = find.byType(PersonalizationMessageGroup);
      final first = tester.getRect(finder.first);
      expect(first.left, 16);
      expect(first.width, 370);
      expect(first.top, PersonalizationPageTitle.height + 16);
      expect(tester.getRect(finder.at(1)).top - first.bottom, 8);

      await tester.tap(find.text('Promotions'));
      expect(taps, ['promo']);
      await tester.tap(find.bySemanticsLabel('Back'));
      expect(backs, 1);
      // Nothing to mark with: no button.
      expect(_readAll, findsNothing);
    });

    testWidgets('no messages: the kit\'s state with message-center, no '
        'button', (tester) async {
      await tester.pumpWidget(
        _host(
          PersonalizationMessagesScreen(
            screenName: null,
            loader: () async => const [],
            onReadAll: () async {},
            iconBuilder: kitIcon,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final state = tester.widget<PersonalizationState>(
        find.byType(PersonalizationState),
      );
      expect(state.icon, PersonalizationIcons.messageCenter);
      expect(state.message, 'You have no messages yet.');
      expect(state.actionText, isNull);
      expect(_readAll, findsNothing);
    });

    testWidgets('the end of the list stays above the bottom safe area', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          PersonalizationMessagesScreen(
            screenName: null,
            loader: () async => [
              for (var i = 0; i < 20; i++)
                PersonalizationInboxGroup(id: '$i', title: 'Group $i'),
            ],
          ),
          padding: const EdgeInsets.only(bottom: 34),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -5000));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byType(PersonalizationMessageGroup).last).bottom,
        600 - 34 - 16,
      );
    });

    testWidgets('no bounded height: by its content', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SingleChildScrollView(
            child: PersonalizationMessagesScreen(
              screenName: null,
              loader: () async => _groups,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_cards(tester), hasLength(3));
    });
  });

  group('loading', () {
    testWidgets('the loader, then an error with Retry and onError, then the '
        'groups; the log has the kind of the error only', (tester) async {
      final loader = _Loader();
      final errors = <Object>[];
      final logs = <String?>[];
      final print = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message);
      try {
        await tester.pumpWidget(
          _host(
            PersonalizationMessagesScreen(
              screenName: null,
              loader: loader.call,
              onError: errors.add,
              iconBuilder: kitIcon,
            ),
          ),
        );
        await tester.pump();
        expect(loader.calls, hasLength(1));
        expect(find.byType(PersonalizationLoader), findsOneWidget);
        loader.last.completeError(StateError('?shop_secret=abc'));
        await tester.pump();
      } finally {
        debugPrint = print;
      }
      expect(find.text('Could not load the messages.'), findsOneWidget);
      expect(errors, [isA<StateError>()]);
      expect(logs.join(), contains('StateError'));
      expect(logs.join(), isNot(contains('abc')));

      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(find.byType(PersonalizationLoader), findsOneWidget);
      expect(loader.calls, hasLength(2));
      loader.last.complete(_groups);
      await tester.pumpAndSettle();
      expect(_cards(tester), hasLength(3));
    });

    testWidgets('without a loader the loader spins; given later it loads at '
        'once, after the build', (tester) async {
      await tester.pumpWidget(
        _host(const PersonalizationMessagesScreen(screenName: null)),
      );
      await tester.pump();
      expect(find.byType(PersonalizationLoader), findsOneWidget);
      final store = ValueNotifier<int>(0);
      addTearDown(store.dispose);
      await tester.pumpWidget(
        _host(
          ValueListenableBuilder<int>(
            valueListenable: store,
            builder: (_, _, _) => PersonalizationMessagesScreen(
              screenName: null,
              loader: () async {
                store.value++;
                return _groups;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_cards(tester), hasLength(3));
    });
  });

  group('showings', () {
    Future<GlobalKey<NavigatorState>> pumpLive(
      WidgetTester tester,
      _Loader loader, {
      PersonalizationSdk? sdk,
      Future<void> Function()? onReadAll,
      ValueChanged<Object>? onError,
    }) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: key,
          home: PersonalizationMessagesScreen(
            sdk: sdk,
            screenName: sdk == null
                ? null
                : PersonalizationMessagesScreen.defaultScreenName,
            loader: loader.call,
            onReadAll: onReadAll,
            onError: onError,
            iconBuilder: kitIcon,
          ),
        ),
      );
      await tester.pump();
      loader.last.complete(_groups);
      await tester.pumpAndSettle();
      return key;
    }

    testWidgets('closing a page over it loads again, the list stays; a '
        'failure is onError only', (tester) async {
      final loader = _Loader();
      final errors = <Object>[];
      final key = await pumpLive(tester, loader, onError: errors.add);
      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      expect(loader.calls, hasLength(2));
      expect(find.byType(PersonalizationLoader), findsNothing);
      expect(_badges(tester), [5, 2, 0]);
      loader.last.completeError(StateError('offline'));
      await tester.pumpAndSettle();
      expect(errors, hasLength(1));
      expect(_badges(tester), [5, 2, 0]);

      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      loader.last.complete(_read);
      await tester.pumpAndSettle();
      expect(_badges(tester), [0]);
      await showAndClose(tester, key.currentState!, notPagesOver.values.first);
      expect(loader.calls, hasLength(3));
    });

    testWidgets('an answer overtaken by a newer load is dropped', (
      tester,
    ) async {
      final loader = _Loader();
      final key = await pumpLive(tester, loader);
      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      final old = loader.last;
      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      loader.last.complete(_read);
      await tester.pumpAndSettle();
      old.complete(_groups);
      await tester.pumpAndSettle();
      expect(_badges(tester), [0]);
    });

    testWidgets('it reports "messages" on every showing; null nothing', (
      tester,
    ) async {
      final sdk = newSdk();
      final engine = sdk.popups.engine;
      final key = await pumpLive(tester, _Loader(), sdk: sdk);
      expect(engine.screen, 'messages');
      engine.screenOpened('elsewhere');
      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      expect(engine.screen, 'messages');

      final other = newSdk();
      await tester.pumpWidget(
        _host(PersonalizationMessagesScreen(sdk: other, screenName: null)),
      );
      await tester.pump();
      expect(other.popups.engine.screen, isNull);
    });

    testWidgets('an answer of "mark all" while a page is over the screen is '
        'dropped: no toast, no second load', (tester) async {
      for (final fails in [false, true]) {
        final loader = _Loader();
        final reading = _Calls<void>();
        final key = await pumpLive(tester, loader, onReadAll: reading.call);
        await tester.tap(_readAll);
        await tester.pump();
        key.currentState!.push(pagesOver.values.first());
        await tester.pumpAndSettle();
        if (fails) {
          reading.last.completeError(StateError('offline'));
        } else {
          reading.last.complete();
        }
        await tester.pumpAndSettle();
        expect(find.byType(PersonalizationToast), findsNothing);
        expect(loader.calls, hasLength(1));
        key.currentState!.pop();
        await tester.pumpAndSettle();
        // The showing loads; the button works again.
        expect(loader.calls, hasLength(2));
        expect(_badges(tester), [5, 2, 0]);
        await tester.tap(_readAll);
        expect(reading.calls, hasLength(2));
        await tester.pumpWidget(const SizedBox());
        reading.last.completeError(StateError('gone'));
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    });
  });

  testWidgets('"mark all" answered after the customer has left and come '
      'back: no badges and a new load', (tester) async {
    final loader = _Loader();
    final reading = _Calls<void>();
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: key,
        home: PersonalizationMessagesScreen(
          screenName: null,
          loader: loader.call,
          onReadAll: reading.call,
          iconBuilder: kitIcon,
        ),
      ),
    );
    await tester.pump();
    loader.last.complete(_groups);
    await tester.pumpAndSettle();
    await tester.tap(_readAll);
    await tester.pump();
    await openAndClose(tester, key.currentState!, pagesOver.values.first());
    expect(loader.calls, hasLength(2));
    // This showing has asked before everything was read.
    final early = loader.last;
    reading.last.complete();
    await tester.pumpAndSettle();
    expect(_badges(tester), [0, 0, 0]);
    expect(loader.calls, hasLength(3));
    early.complete(_groups);
    await tester.pumpAndSettle();
    expect(_badges(tester), [0, 0, 0]);
    loader.last.complete(_read);
    await tester.pumpAndSettle();
    expect(_cards(tester), hasLength(1));
  });

  group('mark all as read', () {
    Future<(_Loader, _Calls<void>, List<Object>)> pumpUnread(
      WidgetTester tester, {
      List<PersonalizationInboxGroup> groups = _groups,
    }) async {
      final loader = _Loader();
      final reading = _Calls<void>();
      final errors = <Object>[];
      await tester.pumpWidget(
        _host(
          PersonalizationMessagesScreen(
            screenName: null,
            loader: loader.call,
            onReadAll: reading.call,
            onError: errors.add,
            iconBuilder: kitIcon,
          ),
        ),
      );
      await tester.pump();
      loader.last.complete(groups);
      await tester.pumpAndSettle();
      return (loader, reading, errors);
    }

    testWidgets('the button is there only with something unread', (
      tester,
    ) async {
      await pumpUnread(tester);
      final button = tester.widget<PersonalizationIconButton>(
        find.ancestor(
          of: kitIconFinder(PersonalizationIcons.messageLeftCheck),
          matching: find.byType(PersonalizationIconButton),
        ),
      );
      expect(button.onPressed, isNotNull);
      // At the right margin, 40 as drawn.
      final rect = tester.getRect(find.byWidget(button));
      expect(rect, const Rect.fromLTWH(402 - 16 - 40, 0, 40, 40));

      await tester.pumpWidget(const SizedBox());
      await pumpUnread(tester, groups: _read);
      expect(_readAll, findsNothing);
    });

    testWidgets('one call however many taps; ok — no badges at once and a '
        'new load', (tester) async {
      final (loader, reading, errors) = await pumpUnread(tester);
      await tester.tap(_readAll);
      await tester.tap(_readAll);
      await tester.pump();
      await tester.tap(_readAll);
      await tester.pump();
      expect(reading.calls, hasLength(1));
      expect(
        tester
            .widgetList<PersonalizationIconButton>(
              find.byType(PersonalizationIconButton),
            )
            .single
            .onPressed,
        isNull,
      );
      expect(_badges(tester), [5, 2, 0]);

      reading.last.complete();
      await tester.pump();
      await tester.pump();
      expect(_badges(tester), [0, 0, 0]);
      expect(_readAll, findsNothing);
      expect(loader.calls, hasLength(2));
      // What the new load says counts.
      loader.last.complete(_groups);
      await tester.pumpAndSettle();
      expect(_badges(tester), [5, 2, 0]);
      expect(errors, isEmpty);
    });

    testWidgets('a failure, thrown at once too: the toast, the badges stay, '
        'the button works again', (tester) async {
      final (loader, reading, errors) = await pumpUnread(tester);
      await tester.tap(_readAll);
      reading.last.completeError(StateError('offline'));
      await tester.pump();
      await tester.pump();
      expect(find.text(_readAllError), findsOneWidget);
      expect(_badges(tester), [5, 2, 0]);
      expect(errors, hasLength(1));
      expect(loader.calls, hasLength(1));
      await tester.tap(_readAll);
      expect(reading.calls, hasLength(2));
      await _toastGone(tester);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _host(
          PersonalizationMessagesScreen(
            screenName: null,
            loader: () async => _groups,
            onReadAll: () => throw StateError('no backend'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(_readAll);
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text(_readAllError), findsOneWidget);
      await _toastGone(tester);
    });

    testWidgets('a load that started before it does not bring the badges '
        'back', (tester) async {
      final loader = _Loader();
      final reading = _Calls<void>();
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: key,
          home: PersonalizationMessagesScreen(
            screenName: null,
            loader: loader.call,
            onReadAll: reading.call,
          ),
        ),
      );
      await tester.pump();
      loader.last.complete(_groups);
      await tester.pumpAndSettle();
      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      final before = loader.last;
      await tester.tap(_readAll);
      reading.last.complete();
      await tester.pump();
      before.complete(_groups);
      await tester.pumpAndSettle();
      expect(_badges(tester), [0, 0, 0]);
    });
  });
}
