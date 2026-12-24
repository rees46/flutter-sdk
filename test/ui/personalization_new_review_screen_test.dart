import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import 'auth_support.dart';
import 'kit_host.dart';
import 'showings_support.dart';

/// The host's submit of the tests: what was sent, each call answered by the test.
class _FakeSubmit {
  final List<(String, PersonalizationReviewForm)> sent = [];
  final List<Completer<PersonalizationReviewSubmitResult>> _answers = [];

  Future<PersonalizationReviewSubmitResult> call(
    PersonalizationReviewItem item,
    PersonalizationReviewForm form,
  ) {
    sent.add((item.id, form));
    _answers.add(Completer<PersonalizationReviewSubmitResult>());
    return _answers.last.future;
  }

  void ok([int? call]) => _answers[call ?? _answers.length - 1].complete(
    PersonalizationReviewSubmitResult.ok,
  );

  void error([String? message]) =>
      _answers.last.complete(PersonalizationReviewSubmitResult.error(message));

  void fail(Object error, [int? call]) =>
      _answers[call ?? _answers.length - 1].completeError(error);
}

List<PersonalizationReviewItem> _items(List<String> ids) => [
  for (final id in ids)
    PersonalizationReviewItem(id: id, name: 'Product $id', brand: 'Brand'),
];

const String _sentText = 'Thank you! Your review has been sent.';
const String _errorText = 'Could not send the review. Try again.';
const String _placeholder = 'Would you recommend this product?';
const String _yes = 'I recommend this product';
const String _no = 'I do not recommend this product';

final Finder _stars = find.byType(PersonalizationReviewStars);
final Finder _photos = find.byType(PersonalizationReviewPhotos);
final Finder _add = find.bySemanticsLabel('Add photo');

/// The product on the screen; `null` — everything is reviewed.
String? _current(WidgetTester tester) => tester
    .widgetList<PersonalizationReviewedProduct>(
      find.byType(PersonalizationReviewedProduct),
    )
    .firstOrNull
    ?.name
    .replaceFirst('Product ', '');

int _rating(WidgetTester tester) =>
    tester.widget<PersonalizationReviewStars>(_stars).value.round();

String _text(WidgetTester tester, String label) =>
    tester.widget<EditableText>(inputOf(label)).controller.text;

bool _sendOn(WidgetTester tester) =>
    buttonOf(tester, 'Send review').onPressed != null;

Finder _button(String label) =>
    find.widgetWithText(PersonalizationButton, label);

Future<void> _rate(WidgetTester tester, int stars) async {
  await tester.tapAt(
    tester.getTopLeft(_stars) + Offset(26.0 * (stars - 1) + 12, 12),
  );
  await tester.pump();
}

void main() {
  var shops = 0;
  PersonalizationSdk newSdk() =>
      PersonalizationSdk(shopId: 'new-review-shop-${shops++}');

  late _FakeSubmit submit;
  late List<String> submitted;
  late int finished;

  setUp(() {
    submit = _FakeSubmit();
    submitted = [];
    finished = 0;
  });

  Widget screen(
    List<PersonalizationReviewItem> items, {
    String? startItemId,
    bool noSubmit = false,
    Future<List<ImageProvider>> Function(int remaining)? onAddPhotos,
    int maxPhotos = 5,
    PersonalizationSdk? sdk,
    String? screenName,
    void Function(PersonalizationReviewItem, PersonalizationReviewForm)?
    onSubmitted,
    VoidCallback? onBack,
  }) => PersonalizationNewReviewScreen(
    items: items,
    startItemId: startItemId,
    submit: noSubmit ? null : submit.call,
    onSubmitted: onSubmitted ?? (item, form) => submitted.add(item.id),
    onFinished: () => finished++,
    onAddPhotos: onAddPhotos,
    maxPhotos: maxPhotos,
    onBack: onBack ?? () {},
    sdk: sdk,
    screenName: screenName,
    iconBuilder: kitIcon,
  );

  /// The test window is tall enough for the whole form.
  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    double height = 1000,
    GlobalKey<NavigatorState>? navigator,
  }) async {
    tester.view.physicalSize = Size(402, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(authHost(screen, navigator: navigator));
    await tester.pump();
  }

  Future<void> send(WidgetTester tester) async {
    await tester.ensureVisible(_button('Send review'));
    await tester.tap(_button('Send review'));
    await tester.pump();
  }

  Future<void> choose(WidgetTester tester, String shown, String option) async {
    await tester.tap(find.text(shown));
    await tester.pumpAndSettle();
    await tester.tap(find.text(option).last);
    await tester.pumpAndSettle();
  }

  group('the form', () {
    testWidgets('the mock-up: the product, stars MD, Select MD, three fields '
        'of 76 with labels, photos, the buttons', (tester) async {
      var backs = 0;
      await pump(
        tester,
        screen(
          _items(['a', 'b', 'c']),
          startItemId: 'b',
          onAddPhotos: (_) async => const [],
          onBack: () => backs++,
        ),
      );
      expect(tester.takeException(), isNull);
      expect(_current(tester), 'b');
      Rect of(Finder finder) => tester.getRect(finder);
      expect(find.text('New review'), findsOneWidget);
      expect(
        of(find.byType(PersonalizationPageTitle)),
        const Rect.fromLTWH(16, 0, 370, 40),
      );
      expect(
        of(find.byType(PersonalizationReviewedProduct)),
        const Rect.fromLTWH(16, 56, 370, 120),
      );
      expect(of(_stars), const Rect.fromLTWH(16, 192, 128, 24));
      final fields = find.byType(PersonalizationInputField);
      expect(of(fields.at(0)), const Rect.fromLTWH(16, 232, 370, 40));
      final select = tester.widget<PersonalizationInputField>(fields.at(0));
      expect(select.type, PersonalizationInputFieldType.select);
      expect(select.placeholder, _placeholder);
      for (final (i, label) in [
        'Advantages',
        'Disadvantages',
        'Comment',
      ].indexed) {
        expect(
          of(fields.at(i + 1)),
          Rect.fromLTWH(16, 288 + 120.0 * i, 370, 104),
        );
        final field = fieldOf(tester, label);
        expect(field.multiline, isTrue);
        expect(field.size, PersonalizationInputFieldSize.md);
      }
      expect(of(find.text('Product photos')).top, 648);
      expect(of(find.text('Product photos')).height, 20);
      expect(of(find.text('Up to 5 photos')).top, 672);
      expect(of(find.text('Up to 5 photos')).height, 20);
      expect(of(_add), const Rect.fromLTWH(16, 700, 60, 60));
      expect(of(_button('Send review')), const Rect.fromLTWH(16, 792, 370, 40));
      expect(of(_button('Previous')), const Rect.fromLTWH(16, 848, 179, 40));
      expect(of(_button('Next')), const Rect.fromLTWH(207, 848, 179, 40));
      expect(
        buttonOf(tester, 'Send review').view,
        PersonalizationButtonView.primary,
      );
      for (final (label, start, end) in [
        ('Previous', PersonalizationIcons.arrowLeft, null),
        ('Next', null, PersonalizationIcons.arrowRight),
      ]) {
        final button = buttonOf(tester, label);
        expect(button.view, PersonalizationButtonView.secondary);
        expect((button.iconStart, button.iconEnd), (start, end));
      }
      await tester.tap(find.bySemanticsLabel('Back'));
      expect(backs, 1);
    });

    testWidgets('no handler of photos — no photos, Send 32 under the comment; '
        'the end above the bottom safe area', (tester) async {
      tester.view.padding = const FakeViewPadding(bottom: 34);
      await pump(tester, screen(_items(['a', 'b'])), height: 600);
      expect(_photos, findsNothing);
      expect(find.text('Product photos'), findsNothing);
      expect(
        tester.getRect(_button('Send review')).top -
            tester.getRect(find.byType(PersonalizationInputField).last).bottom,
        32,
      );
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -2000),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(_button('Next')).bottom, 600 - 34 - 16);
    });

    testWidgets('no bounded height: by its content; no submit — Send off', (
      tester,
    ) async {
      await pump(
        tester,
        SingleChildScrollView(child: screen(_items(['a']), noSubmit: true)),
      );
      expect(tester.takeException(), isNull);
      await _rate(tester, 5);
      expect(_sendOn(tester), isFalse);
    });

    testWidgets('Send is off without a rating; the form goes trimmed, the '
        'recommendation null when not chosen, no photos', (tester) async {
      await pump(tester, screen(_items(['a'])));
      expect(_rating(tester), 0);
      expect(_sendOn(tester), isFalse);
      await tester.enterText(inputOf('Advantages'), '  Light \n fast\n');
      await tester.enterText(inputOf('Comment'), '   ');
      await tester.pump();
      expect(_sendOn(tester), isFalse);
      await _rate(tester, 4);
      expect(_rating(tester), 4);
      await send(tester);
      expect(submit.sent, [
        (
          'a',
          const PersonalizationReviewForm(
            rating: 4,
            advantages: 'Light \n fast',
          ),
        ),
      ]);
      submit.error();
      await toastGone(tester);

      await choose(tester, _placeholder, _no);
      expect(find.text(_no), findsOneWidget);
      await send(tester);
      expect(submit.sent.last.$2.recommended, isFalse);
      submit.error();
      await toastGone(tester);
      await choose(tester, _no, _yes);
      await tester.enterText(inputOf('Disadvantages'), 'None');
      await tester.enterText(inputOf('Comment'), ' Good ');
      await tester.pump();
      await send(tester);
      expect(
        submit.sent.last.$2,
        const PersonalizationReviewForm(
          rating: 4,
          recommended: true,
          advantages: 'Light \n fast',
          disadvantages: 'None',
          comment: 'Good',
        ),
      );
    });

    testWidgets('the stars are adjustable for the reader, a touch is taken 10 '
        'under them; a field reads its label', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester, screen(_items(['a'])));
      final node = tester.getSemantics(find.bySemanticsLabel('Rating'));
      expect(
        node,
        isSemantics(
          label: 'Rating',
          value: '0 / 5',
          isSlider: true,
          hasIncreaseAction: true,
        ),
      );
      await tester.tapAt(tester.getBottomLeft(_stars) + const Offset(64, 8));
      await tester.pump();
      expect(_rating(tester), 3);
      expect(find.bySemanticsLabel('Advantages'), findsOneWidget);
      semantics.dispose();
    });
  });

  group('sending', () {
    testWidgets('once: the button busy, the form, the select and the ways off, '
        'late keys are not taken', (tester) async {
      await pump(
        tester,
        screen(
          _items(['a', 'b', 'c']),
          startItemId: 'b',
          onAddPhotos: (_) async => const [],
        ),
      );
      await _rate(tester, 5);
      await tester.enterText(inputOf('Comment'), 'Good');
      await tester.pump();
      final press = buttonOf(tester, 'Send review').onPressed!;
      press();
      press();
      await tester.pump();
      expect(submit.sent, hasLength(1));
      expect(busy(tester, 'Send review'), isTrue);
      expect(buttonOf(tester, 'Previous').onPressed, isNull);
      expect(buttonOf(tester, 'Next').onPressed, isNull);
      for (final field in tester.widgetList<PersonalizationInputField>(
        find.byType(PersonalizationInputField),
      )) {
        expect(field.enabled, isFalse);
      }
      await _rate(tester, 1);
      expect(_rating(tester), 5);
      await tester.tap(find.text(_placeholder), warnIfMissed: false);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(_yes), findsNothing);
      tester.widget<EditableText>(inputOf('Comment')).controller.text = 'Goood';
      expect(_text(tester, 'Comment'), 'Good');

      submit.error();
      await tester.pump();
      expect(busy(tester, 'Send review'), isFalse);
      expect(_sendOn(tester), isTrue);
      await tester.enterText(inputOf('Comment'), 'Better');
      expect(_text(tester, 'Comment'), 'Better');
      await toastGone(tester);
    });

    testWidgets('an error keeps everything typed: the host\'s text or the '
        'default; an exception — the default, its kind in the log only', (
      tester,
    ) async {
      final logs = <String?>[];
      final print = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message);
      try {
        await pump(tester, screen(_items(['a', 'b'])));
        await _rate(tester, 2);
        await tester.enterText(inputOf('Comment'), 'Private');
        await tester.pump();
        for (final (answer, text) in <(void Function(), String)>[
          (() => submit.error('No such order'), 'No such order'),
          (() => submit.error(), _errorText),
          (() => submit.error(''), _errorText),
          (() => submit.fail(StateError('secret')), _errorText),
        ]) {
          await send(tester);
          answer();
          await tester.pump();
          final toast = find.byType(PersonalizationToast);
          expect(tester.widget<PersonalizationToast>(toast).text, text);
          expect(tester.getRect(toast).top, 16);
          await toastGone(tester);
          expect(_current(tester), 'a');
          expect(_rating(tester), 2);
          expect(_text(tester, 'Comment'), 'Private');
        }
      } finally {
        debugPrint = print;
      }
      expect(submit.sent, hasLength(4));
      expect(submitted, isEmpty);
      expect(logs.join(), contains('StateError'));
      for (final private in ['secret', 'Private', 'No such order']) {
        expect(logs.join(), isNot(contains(private)));
      }
    });

    testWidgets('ok: the toast, onSubmitted, the next product from the top of '
        'the page, the one before when there is no next, then onFinished', (
      tester,
    ) async {
      await pump(
        tester,
        screen(_items(['a', 'b', 'c']), startItemId: 'b'),
        height: 500,
      );
      await _rate(tester, 5);
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -2000),
      );
      await tester.pumpAndSettle();
      await send(tester);
      submit.ok();
      await tester.pump();
      expect(find.text(_sentText), findsOneWidget);
      expect(submitted, ['b']);
      expect(_current(tester), 'c');
      expect(_rating(tester), 0);
      expect(tester.getRect(find.byType(PersonalizationPageTitle)).top, 0);
      expect(finished, 0);
      await toastGone(tester);

      await _rate(tester, 1);
      await send(tester);
      submit.ok();
      await tester.pump();
      expect(_current(tester), 'a');
      expect(_button('Previous'), findsNothing);
      expect(_button('Next'), findsNothing);
      await toastGone(tester);

      await _rate(tester, 3);
      await send(tester);
      submit.ok();
      await tester.pump();
      expect(submitted, ['b', 'c', 'a']);
      expect(finished, 1);
      expect(_current(tester), isNull);
      final state = tester.widget<PersonalizationState>(
        find.byType(PersonalizationState),
      );
      expect(state.icon, PersonalizationIcons.star);
      expect(state.message, 'You have reviewed everything.');
      expect(state.actionText, isNull);
      await toastGone(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a host that throws in onSubmitted does not break the screen', (
      tester,
    ) async {
      await pump(
        tester,
        screen(_items(['a']), onSubmitted: (_, _) => throw StateError('host')),
      );
      await _rate(tester, 5);
      await send(tester);
      submit.ok();
      await toastGone(tester);
      expect(tester.takeException(), isNull);
      expect(finished, 1);
    });

    testWidgets('an answer after the screen is gone does nothing', (
      tester,
    ) async {
      for (final ok in [true, false]) {
        await pump(tester, screen(_items(['a', 'b'])));
        await _rate(tester, 5);
        await send(tester);
        await tester.pumpWidget(authHost(const SizedBox()));
        ok ? submit.ok() : submit.fail(StateError('gone'));
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.byType(PersonalizationToast), findsNothing);
        expect(submitted, isEmpty);
      }
    });

    testWidgets('another instance: the form starts anew, with neither the '
        'drafts nor the products sent; a late answer of the one before '
        'changes and shows nothing', (tester) async {
      final items = _items(['a', 'b', 'c']);
      for (final ok in [true, false]) {
        submitted.clear();
        await tester.pumpWidget(const SizedBox());
        await pump(tester, screen(items, startItemId: 'b', sdk: newSdk()));
        await _rate(tester, 5);
        await send(tester);
        submit.ok();
        await tester.pump();
        await toastGone(tester);
        expect(submitted, ['b']);
        expect(_current(tester), 'c');
        await tester.tap(_button('Previous'));
        await tester.pumpAndSettle();
        await _rate(tester, 4);
        await choose(tester, _placeholder, _yes);
        await tester.enterText(inputOf('Comment'), 'Old');
        await tester.pump();
        await send(tester);
        final late = submit.sent.length - 1;

        await tester.pumpWidget(
          authHost(screen(items, startItemId: 'a', sdk: newSdk())),
        );
        await tester.pump();
        expect(_current(tester), 'a');
        expect(_rating(tester), 0);
        expect(find.text(_placeholder), findsOneWidget);
        expect(_text(tester, 'Comment'), '');
        expect(busy(tester, 'Send review'), isFalse);
        // What was sent to the shop before is a product of this one.
        await tester.tap(_button('Next'));
        await tester.pumpAndSettle();
        expect(_current(tester), 'b');
        await tester.tap(_button('Previous'));
        await tester.pumpAndSettle();
        await _rate(tester, 2);
        await tester.enterText(inputOf('Comment'), 'New');
        await tester.pump();
        await send(tester);
        ok ? submit.ok(late) : submit.fail(StateError('late'), late);
        await tester.pump();
        await tester.pump();
        expect(find.byType(PersonalizationToast), findsNothing);
        expect(submitted, ['b']);
        expect(_current(tester), 'a');
        expect(busy(tester, 'Send review'), isTrue);
        submit.ok();
        await tester.pump();
        expect(submitted, ['b', 'a']);
        expect(submit.sent.last.$2.comment, 'New');
        expect(_current(tester), 'b');
        await toastGone(tester);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('another instance while the last product is sent: the late ok '
        'does not finish the form', (tester) async {
      await pump(tester, screen(_items(['a']), sdk: newSdk()));
      await _rate(tester, 5);
      await send(tester);
      await tester.pumpWidget(
        authHost(screen(_items(['a', 'b']), sdk: newSdk())),
      );
      await tester.pump();
      submit.ok();
      await tester.pump();
      await tester.pump();
      expect(finished, 0);
      expect(submitted, isEmpty);
      expect(find.byType(PersonalizationToast), findsNothing);
      expect(find.text('You have reviewed everything.'), findsNothing);
      expect(_current(tester), 'a');
      expect(_rating(tester), 0);
      expect(busy(tester, 'Send review'), isFalse);
      await tester.tap(_button('Next'));
      await tester.pumpAndSettle();
      expect(_current(tester), 'b');
    });

    testWidgets('an ok under another page: the product goes, onSubmitted, no '
        'toast', (tester) async {
      final key = GlobalKey<NavigatorState>();
      await pump(tester, screen(_items(['a', 'b'])), navigator: key);
      await _rate(tester, 5);
      await send(tester);
      key.currentState!.push(pagesOver.values.first());
      await tester.pumpAndSettle();
      submit.ok();
      await tester.pump();
      expect(find.byType(PersonalizationToast), findsNothing);
      expect(submitted, ['a']);
      key.currentState!.pop();
      await tester.pumpAndSettle();
      expect(_current(tester), 'b');
    });
  });

  group('the products', () {
    testWidgets('Previous and Next by the place: the first only Next, the last '
        'only Previous across the width, one — neither; what is typed stays '
        'by the product', (tester) async {
      await pump(tester, screen(_items(['a', 'b', 'c'])));
      expect(_current(tester), 'a');
      expect(_button('Previous'), findsNothing);
      expect(tester.getRect(_button('Next')).width, 370);
      await _rate(tester, 5);
      await choose(tester, _placeholder, _yes);
      await tester.enterText(inputOf('Advantages'), 'First');
      await tester.tap(_button('Next'));
      await tester.pumpAndSettle();
      expect(_current(tester), 'b');
      expect(_rating(tester), 0);
      expect(find.text(_placeholder), findsOneWidget);
      expect(_text(tester, 'Advantages'), '');
      await _rate(tester, 2);
      await tester.enterText(inputOf('Advantages'), 'Second');
      await tester.tap(_button('Next'));
      await tester.pumpAndSettle();
      expect(_current(tester), 'c');
      expect(_button('Next'), findsNothing);
      expect(tester.getRect(_button('Previous')).width, 370);
      for (final (name, rating, text) in [
        ('b', 2, 'Second'),
        ('a', 5, 'First'),
      ]) {
        await tester.tap(_button('Previous'));
        await tester.pumpAndSettle();
        expect(_current(tester), name);
        expect(_rating(tester), rating);
        expect(_text(tester, 'Advantages'), text);
      }
      expect(find.text(_yes), findsOneWidget);
      await pump(tester, screen(_items(['a'])));
      expect(_button('Next'), findsNothing);
    });

    testWidgets('repeats by id go; an unknown start is the first; no products '
        '— the state, no onFinished', (tester) async {
      await pump(tester, screen(_items(['a', 'a', 'b']), startItemId: 'x'));
      expect(_current(tester), 'a');
      await tester.tap(_button('Next'));
      await tester.pump();
      expect(_current(tester), 'b');
      expect(_button('Next'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await pump(tester, screen(const []));
      expect(find.text('You have reviewed everything.'), findsOneWidget);
      expect(finished, 0);
      await pump(tester, screen(_items(['a', 'b']), startItemId: 'b'));
      expect(_current(tester), 'b');
    });

    testWidgets('new products: the open one stays with what is typed; gone — '
        'the nearest of those that stayed; what is typed for the gone goes', (
      tester,
    ) async {
      await pump(
        tester,
        screen(_items(['a', 'b', 'c', 'd']), startItemId: 'b'),
      );
      await _rate(tester, 3);
      await tester.enterText(inputOf('Comment'), 'Kept');
      Future<void> give(List<String> ids) async {
        await tester.pumpWidget(authHost(screen(_items(ids))));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await give(['x', 'b', 'a', 'd']);
      expect(_current(tester), 'b');
      expect(_text(tester, 'Comment'), 'Kept');
      // Between "x" and "a": the next first.
      await give(['x', 'a', 'd']);
      expect(_current(tester), 'a');
      await give(['d', 'b']);
      expect(_current(tester), 'd');
      await tester.tap(_button('Next'));
      await tester.pump();
      expect(_current(tester), 'b');
      expect(_rating(tester), 0);
      expect(_text(tester, 'Comment'), '');
      await give(['y', 'z']);
      expect(_current(tester), 'z');
      await give([]);
      expect(_current(tester), isNull);
      expect(finished, 0);
    });

    testWidgets('new products while sending wait for the answer', (
      tester,
    ) async {
      for (final ok in [true, false]) {
        submitted.clear();
        await tester.pumpWidget(const SizedBox());
        await pump(tester, screen(_items(['a', 'b', 'c']), startItemId: 'b'));
        await _rate(tester, 5);
        await send(tester);
        // Without the one sent and the one before it.
        await tester.pumpWidget(authHost(screen(_items(['c', 'n']))));
        await tester.pump();
        expect(_current(tester), 'b');
        expect(busy(tester, 'Send review'), isTrue);
        expect(_button('Previous'), findsOneWidget);
        ok ? submit.ok() : submit.error();
        await tester.pump();
        expect(submitted, ok ? ['b'] : isEmpty);
        expect(_current(tester), 'c');
        expect(_button('Previous'), findsNothing);
        expect(_button('Next'), findsOneWidget);
        await toastGone(tester);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('a product sent does not come back with a list that still has '
        'it', (tester) async {
      await pump(tester, screen(_items(['a', 'b'])));
      await _rate(tester, 5);
      await send(tester);
      submit.ok();
      await tester.pump();
      await tester.pumpWidget(authHost(screen(_items(['a', 'b']))));
      await tester.pump();
      expect(_current(tester), 'b');
      expect(_button('Previous'), findsNothing);
      await toastGone(tester);
    });

    testWidgets('the products sent do not come back with a list the host has '
        'changed but not loaded anew, after the last one too', (tester) async {
      List<PersonalizationReviewItem> renamed(int time) => [
        for (final id in ['a', 'b'])
          PersonalizationReviewItem(
            id: id,
            name: 'Product $id',
            brand: '$time',
          ),
      ];
      await pump(tester, screen(renamed(0)));
      for (final (time, left) in ['b', null].indexed) {
        await _rate(tester, 5);
        await send(tester);
        submit.ok();
        await tester.pump();
        await tester.pumpWidget(authHost(screen(renamed(time + 1))));
        await tester.pump();
        expect(_current(tester), left);
        await toastGone(tester);
      }
      expect(finished, 1);
      expect(find.text('You have reviewed everything.'), findsOneWidget);
    });
  });

  group('photos', () {
    testWidgets('added by the host up to the limit, the call has the places '
        'left, one call at a time; an empty answer and a failure change '
        'nothing; sent with the form', (tester) async {
      final one = await kitPicture(tester);
      final two = await kitPicture(tester, color: Colors.red);
      final asked = <int>[];
      final answers = <Completer<List<ImageProvider>>>[];
      await pump(
        tester,
        screen(
          _items(['a']),
          maxPhotos: 3,
          onAddPhotos: (remaining) {
            asked.add(remaining);
            answers.add(Completer<List<ImageProvider>>());
            return answers.last.future;
          },
        ),
      );
      expect(find.text('Up to 3 photos'), findsOneWidget);
      await tester.tap(_add);
      await tester.tap(_add);
      expect(asked, [3]);
      answers.last.complete([one]);
      await tester.pumpAndSettle();
      List<ImageProvider> shown() =>
          tester.widget<PersonalizationReviewPhotos>(_photos).photos;
      expect(shown(), [one]);

      await tester.tap(_add);
      expect(asked, [3, 2]);
      answers.last.complete(const []);
      await tester.pumpAndSettle();
      expect(shown(), [one]);
      await tester.tap(_add);
      answers.last.completeError(StateError('no access'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(shown(), [one]);

      await tester.tap(_add);
      expect(asked, [3, 2, 2, 2]);
      answers.last.complete([two, one, two]);
      await tester.pumpAndSettle();
      expect(shown(), [one, two, one]);
      expect(_add, findsNothing);

      await tester.tapAt(
        tester.getTopRight(find.bySemanticsLabel('Photo 1 of 3')) +
            const Offset(-5, 5),
      );
      await tester.pumpAndSettle();
      expect(shown(), [two, one]);
      await _rate(tester, 5);
      await send(tester);
      expect(submit.sent.single.$2.photos, [two, one]);
      submit.error();
      await toastGone(tester);
      expect(shown(), [two, one]);
    });

    testWidgets('a photo opens the viewer; the last one removed there closes '
        'it', (tester) async {
      final photos = [
        await kitPicture(tester),
        await kitPicture(tester, color: Colors.red),
      ];
      await pump(
        tester,
        screen(_items(['a']), onAddPhotos: (_) async => photos),
      );
      await tester.tap(_add);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Photo 2 of 2'));
      await tester.pumpAndSettle();
      final viewer = find.byType(PersonalizationReviewPhotoViewer);
      expect(
        tester.widget<PersonalizationReviewPhotoViewer>(viewer).initialIndex,
        1,
      );
      await tester.tap(find.bySemanticsLabel('Remove photo'));
      await tester.pumpAndSettle();
      expect(tester.widget<PersonalizationReviewPhotoViewer>(viewer).photos, [
        photos.first,
      ]);
      await tester.tap(find.bySemanticsLabel('Remove photo'));
      await tester.pumpAndSettle();
      expect(viewer, findsNothing);
      expect(
        tester.widget<PersonalizationReviewPhotos>(_photos).photos,
        isEmpty,
      );
    });

    testWidgets('while the host picks them the review cannot be sent, of any '
        'product; an empty answer and a failure let it go', (tester) async {
      final photo = await kitPicture(tester);
      final answers = <Completer<List<ImageProvider>>>[];
      await pump(
        tester,
        screen(
          _items(['a', 'b']),
          onAddPhotos: (_) {
            answers.add(Completer<List<ImageProvider>>());
            return answers.last.future;
          },
        ),
      );
      await _rate(tester, 5);
      for (final answer in <void Function()>[
        () => answers.last.complete(const []),
        () => answers.last.completeError(StateError('no access')),
        () => answers.last.complete([photo]),
      ]) {
        expect(_sendOn(tester), isTrue);
        final press = buttonOf(tester, 'Send review').onPressed!;
        await tester.tap(_add);
        // Pressed in the same frame.
        press();
        await tester.pump();
        expect(_sendOn(tester), isFalse);
        expect(busy(tester, 'Send review'), isFalse);
        await tester.tap(_button('Next'));
        await tester.pumpAndSettle();
        await _rate(tester, 3);
        expect(_sendOn(tester), isFalse);
        await tester.tap(_button('Previous'));
        await tester.pumpAndSettle();
        answer();
        await tester.pumpAndSettle();
        expect(submit.sent, isEmpty);
      }
      await send(tester);
      expect(submit.sent.single.$2.photos, [photo]);
      submit.error();
      await toastGone(tester);
    });

    testWidgets('another instance while the host picks: the form can be sent, '
        'the photos of the one before are dropped and do not end a pick of '
        'this one', (tester) async {
      final photo = await kitPicture(tester);
      final answers = <Completer<List<ImageProvider>>>[];
      Widget form() => screen(
        _items(['a']),
        sdk: newSdk(),
        onAddPhotos: (_) {
          answers.add(Completer<List<ImageProvider>>());
          return answers.last.future;
        },
      );
      await pump(tester, form());
      await tester.tap(_add);
      await tester.pumpWidget(authHost(form()));
      await tester.pump();
      await _rate(tester, 5);
      expect(_sendOn(tester), isTrue);
      await tester.tap(_add);
      await tester.pump();
      answers.first.complete([photo]);
      await tester.pumpAndSettle();
      expect(answers, hasLength(2));
      expect(_sendOn(tester), isFalse);
      List<ImageProvider> shown() =>
          tester.widget<PersonalizationReviewPhotos>(_photos).photos;
      expect(shown(), isEmpty);
      answers.last.complete([photo]);
      await tester.pumpAndSettle();
      expect(_sendOn(tester), isTrue);
      expect(shown(), [photo]);
    });

    testWidgets('photos that come after a step to another product stay with '
        'their own; for one gone they are dropped', (tester) async {
      final photo = await kitPicture(tester);
      final answers = <Completer<List<ImageProvider>>>[];
      Future<List<ImageProvider>> add(int _) {
        answers.add(Completer<List<ImageProvider>>());
        return answers.last.future;
      }

      await pump(tester, screen(_items(['a', 'b']), onAddPhotos: add));
      await tester.tap(_add);
      await tester.tap(_button('Next'));
      await tester.pump();
      answers.last.complete([photo]);
      await tester.pumpAndSettle();
      List<ImageProvider> shown() =>
          tester.widget<PersonalizationReviewPhotos>(_photos).photos;
      expect(shown(), isEmpty);
      await tester.tap(_button('Previous'));
      await tester.pumpAndSettle();
      expect(shown(), [photo]);
      await tester.tap(_add);
      await tester.pumpWidget(
        authHost(screen(_items(['b']), onAddPhotos: add)),
      );
      await tester.pump();
      answers.last.complete([photo]);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(shown(), isEmpty);
    });
  });

  group('the keyboard', () {
    /// 600 high, the title and the product above; the keyboard takes 300.
    Future<void> open(WidgetTester tester, String label) async {
      await tester.ensureVisible(inputOf(label));
      await tester.tap(inputOf(label));
      await tester.pump();
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
    }

    EditableText input(WidgetTester tester, String label) =>
        tester.widget<EditableText>(inputOf(label));

    testWidgets('the focused field with its label is above it; the page '
        'scrolls to Send; a drag of the page takes the keyboard away', (
      tester,
    ) async {
      await pump(tester, screen(_items(['a', 'b'])), height: 600);
      for (final label in ['Advantages', 'Comment']) {
        await open(tester, label);
        final field = tester.getRect(
          find.byWidgetPredicate(
            (widget) =>
                widget is PersonalizationInputField && widget.label == label,
          ),
        );
        expect(field.top, greaterThanOrEqualTo(0));
        expect(field.bottom, lessThanOrEqualTo(300));
        expect(input(tester, label).focusNode.hasFocus, isTrue);
        tester.view.viewInsets = FakeViewPadding.zero;
        await tester.pumpAndSettle();
      }
      await open(tester, 'Comment');
      await tester.drag(
        find.byType(PersonalizationInputField).at(2),
        const Offset(0, -1000),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      expect(input(tester, 'Comment').focusNode.hasFocus, isFalse);
      expect(
        tester.getRect(_button('Send review')).bottom,
        lessThanOrEqualTo(300),
      );
    });

    testWidgets('a tap beside the fields takes it away', (tester) async {
      await pump(tester, screen(_items(['a'])), height: 600);
      await tester.tap(inputOf('Advantages'));
      await tester.pump();
      expect(input(tester, 'Advantages').focusNode.hasFocus, isTrue);
      await tester.tapAt(const Offset(8, 200));
      await tester.pump();
      expect(input(tester, 'Advantages').focusNode.hasFocus, isFalse);
    });

    testWidgets('the menu of the recommendation opens once the keyboard is '
        'gone, under its field; and in half a second if it stays', (
      tester,
    ) async {
      for (final goes in [true, false]) {
        await tester.pumpWidget(const SizedBox());
        tester.view.viewInsets = FakeViewPadding.zero;
        await pump(tester, screen(_items(['a'])), height: 700);
        await open(tester, 'Disadvantages');
        await tester.tap(find.text(_placeholder));
        await tester.pump();
        expect(input(tester, 'Disadvantages').focusNode.hasFocus, isFalse);
        expect(find.text(_yes), findsNothing);
        if (goes) {
          tester.view.viewInsets = FakeViewPadding.zero;
          await tester.pumpAndSettle();
          expect(
            tester.getRect(find.byType(PersonalizationDropdownMenu)).top,
            tester
                    .getRect(find.byType(PersonalizationInputField).first)
                    .bottom +
                4,
          );
        } else {
          await tester.pump(const Duration(milliseconds: 600));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text(_yes));
        await tester.pumpAndSettle();
        expect(find.text(_yes), findsOneWidget);
      }
    });
  });

  group('the menu and the viewer do not outlive their product', () {
    final menu = find.byType(PersonalizationDropdownMenu);
    final viewer = find.byType(PersonalizationReviewPhotoViewer);

    late PersonalizationSdk sdk;
    setUp(() => sdk = newSdk());

    /// What takes the product or the screen away from under what is open.
    Map<String, Future<void> Function(WidgetTester, GlobalKey<NavigatorState>)>
    ways(Widget Function(List<String> ids, PersonalizationSdk sdk) form) {
      Future<void> host(
        WidgetTester tester,
        GlobalKey<NavigatorState> key,
        Widget body,
      ) => tester.pumpWidget(authHost(body, navigator: key));
      return {
        'the product goes': (tester, key) =>
            host(tester, key, form(['b'], sdk)),
        'another instance': (tester, key) =>
            host(tester, key, form(['a', 'b'], newSdk())),
        'the screen goes': (tester, key) => host(tester, key, const SizedBox()),
        'a page over the screen': (tester, key) =>
            openAndClose(tester, key.currentState!, pagesOver.values.first()),
        // Not awaited: it ends with the host's answer.
        'the review is sent': (tester, key) async {
          tester
              .widgetList<PersonalizationButton>(
                find.byType(PersonalizationButton, skipOffstage: false),
              )
              .firstWhere((button) => button.label == 'Send review')
              .onPressed!();
        },
      };
    }

    testWidgets('the open ones close and do not come back', (tester) async {
      final photo = await kitPicture(tester);
      Widget form(List<String> ids, PersonalizationSdk sdk) =>
          screen(_items(ids), sdk: sdk, onAddPhotos: (_) async => [photo]);
      for (final MapEntry(key: name, value: way) in ways(form).entries) {
        for (final open in [menu, viewer]) {
          final key = GlobalKey<NavigatorState>();
          await pump(tester, form(['a', 'b'], sdk), navigator: key);
          await _rate(tester, 5);
          await tester.tap(_add);
          await tester.pumpAndSettle();
          await tester.tap(
            open == menu
                ? find.text(_placeholder)
                : find.bySemanticsLabel('Photo 1 of 1'),
          );
          await tester.pumpAndSettle();
          expect(open, findsOneWidget, reason: name);
          await way(tester, key);
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
          expect(open, findsNothing, reason: name);
          expect(key.currentState!.canPop(), isFalse, reason: name);
          expect(tester.takeException(), isNull, reason: name);
          if (name == 'the review is sent') {
            // The answer does not bring it back either.
            submit.error();
            await toastGone(tester);
            expect(open, findsNothing);
          }
          await tester.pumpWidget(const SizedBox());
        }
      }
    });

    testWidgets('in a tab with its own navigator: a page there and another '
        'tab close them', (tester) async {
      final photo = await kitPicture(tester);
      final inner = GlobalKey<NavigatorState>();
      final tab = ValueNotifier<int>(0);
      addTearDown(tab.dispose);
      await pump(tester, const SizedBox());
      await tester.pumpWidget(
        tabApp(
          inner,
          tab,
          screen(_items(['a']), onAddPhotos: (_) async => [photo]),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(_add);
      await tester.pumpAndSettle();
      for (final open in [menu, viewer]) {
        for (final leave in <Future<void> Function()>[
          () => openAndClose(
            tester,
            inner.currentState!,
            pagesOver.values.first(),
          ),
          () async {
            tab.value = 1;
            await tester.pumpAndSettle();
            tab.value = 0;
          },
        ]) {
          await tester.tap(
            open == menu
                ? find.text(_placeholder)
                : find.bySemanticsLabel('Photo 1 of 1'),
          );
          await tester.pumpAndSettle();
          expect(open, findsOneWidget);
          await leave();
          await tester.pumpAndSettle();
          expect(open, findsNothing);
        }
      }
    });

    testWidgets('a photo and Next pressed in one frame: no viewer over the '
        'next product', (tester) async {
      final photo = await kitPicture(tester);
      await pump(
        tester,
        screen(_items(['a', 'b']), onAddPhotos: (_) async => [photo]),
      );
      await tester.tap(_add);
      await tester.pumpAndSettle();
      final next = buttonOf(tester, 'Next').onPressed!;
      await tester.tap(find.bySemanticsLabel('Photo 1 of 1'));
      next();
      await tester.pumpAndSettle();
      expect(viewer, findsNothing);
      expect(_current(tester), 'b');
    });

    testWidgets('a menu that waits for the keyboard does not open', (
      tester,
    ) async {
      Widget form(List<String> ids, PersonalizationSdk sdk) =>
          screen(_items(ids), sdk: sdk);
      final all = {
        ...ways(form),
        'a step to another product and back':
            (WidgetTester tester, GlobalKey<NavigatorState> _) async {
              buttonOf(tester, 'Next').onPressed!();
              await tester.pump();
              buttonOf(tester, 'Previous').onPressed!();
              await tester.pump();
            },
        'a sending that fails at once':
            (WidgetTester tester, GlobalKey<NavigatorState> _) async {
              buttonOf(tester, 'Send review').onPressed!();
              await tester.pump();
              submit.error();
              await tester.pump();
            },
      };
      for (final MapEntry(key: name, value: way) in all.entries) {
        for (final goes in [true, false]) {
          final key = GlobalKey<NavigatorState>();
          tester.view.viewInsets = FakeViewPadding.zero;
          await pump(tester, form(['a', 'b'], sdk), navigator: key);
          await _rate(tester, 5);
          await tester.tap(inputOf('Advantages'));
          tester.view.viewInsets = const FakeViewPadding(bottom: 300);
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text(_placeholder));
          await tester.tap(find.text(_placeholder));
          await tester.pump();
          expect(menu, findsNothing, reason: name);
          if (name.startsWith('a page')) {
            // It settles within the half a second the menu waits.
            key.currentState!.push(
              PageRouteBuilder<void>(
                transitionDuration: Duration.zero,
                pageBuilder: (_, _, _) => const SizedBox(),
              ),
            );
            await tester.pump();
            await tester.pump();
            key.currentState!.pop();
            await tester.pump();
          } else {
            await way(tester, key);
            await tester.pump();
          }
          if (goes) tester.view.viewInsets = FakeViewPadding.zero;
          for (var i = 0; i < 8; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(menu, findsNothing, reason: '$name, $goes');
          if (name == 'the review is sent') submit.error();
          await toastGone(tester);
          expect(menu, findsNothing, reason: '$name, $goes');
          expect(tester.takeException(), isNull, reason: name);
          await tester.pumpWidget(const SizedBox());
        }
      }
    });
  });

  testWidgets('it reports "new_review" on every showing; null nothing', (
    tester,
  ) async {
    final sdk = newSdk();
    final engine = sdk.popups.engine;
    final key = GlobalKey<NavigatorState>();
    await pump(
      tester,
      screen(
        _items(['a']),
        sdk: sdk,
        screenName: PersonalizationNewReviewScreen.defaultScreenName,
      ),
      navigator: key,
    );
    expect(engine.screen, 'new_review');
    engine.screenOpened('elsewhere');
    await openAndClose(tester, key.currentState!, pagesOver.values.first());
    expect(engine.screen, 'new_review');

    final other = newSdk();
    await tester.pumpWidget(const SizedBox());
    await pump(tester, screen(_items(['a']), sdk: other));
    expect(other.popups.engine.screen, isNull);
  });
}
