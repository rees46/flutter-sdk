// Interactive widgets of a slide (DEV-4962, `widgets.md`, the web's `stories-widget`):
// the `widget` element of the free layout, the renderers by `widget_type` (`vote`), the
// answer API (409 with the previous answer), the pause while answering, the cache of the
// answer until the feed is loaded again, `goToSlide` of the player and `widget_answer`.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk/src/stories/stories_response.dart'
    show parseStoriesBlockV3, storyWidgetGotoOf;
import 'package:rees46_sdk/src/ui/components/personalization_story_poll.dart';
import 'package:rees46_sdk/src/ui/widgets/stories_api_v3.dart';
import 'package:rees46_sdk/src/ui/widgets/stories_poll.dart'
    show StoryPollStore, StoryPollTexts;
import 'package:shared_preferences/shared_preferences.dart';

import 'stories_v3_harness.dart';

Map<String, dynamic> _vote({
  String uniqid = 'w1',
  bool showResults = false,
  bool allowReanswer = false,
  Object? answer,
  Object? results,
  Object? gotoA,
  String type = 'vote',
  Map<String, dynamic>? frame,
}) => <String, dynamic>{
  'type': 'widget',
  'widget_type': type,
  'uniqid': uniqid,
  'frame': frame ?? <String, dynamic>{'x': 4, 'y': 40, 'w': 92},
  'question': 'Coffee or tea?',
  'allow_reanswer': allowReanswer,
  'show_results': showResults,
  'options': <Map<String, dynamic>>[
    <String, dynamic>{'id': 'a', 'label': 'Coffee', 'goto_slide_id': ?gotoA},
    <String, dynamic>{'id': 'b', 'label': 'Tea'},
  ],
  'range': <String, dynamic>{'min': 1, 'max': 5},
  'labels': <String, dynamic>{},
  'settings': <String, dynamic>{},
  'answer': answer,
  'results': results,
};

Map<String, dynamic> _slide(
  String id,
  List<Map<String, dynamic>> elements, {
  int duration = 30,
  Object? layout = 2,
}) => <String, dynamic>{
  'id': id,
  'layout': ?layout,
  'type': 'image',
  'background': '',
  'duration': duration,
  'elements': <Map<String, dynamic>>[
    <String, dynamic>{
      'type': 'text_block',
      'text_input': 'Slide $id',
      'font_size': 20,
      'y_offset': 10,
    },
    ...elements,
  ],
};

StoriesBlock _block(List<Map<String, dynamic>> slides, {Object? score}) =>
    parseStoriesBlockV3(<String, dynamic>{
      'id': 1,
      'stories': <Map<String, dynamic>>[
        <String, dynamic>{'id': 1, 'widget_score': score, 'slides': slides},
      ],
    });

const Map<String, dynamic> _results = <String, dynamic>{
  'total': 5,
  'options': <Map<String, dynamic>>[
    <String, dynamic>{'id': 'a', 'count': 3, 'percent': 60},
    <String, dynamic>{'id': 'b', 'count': 2, 'percent': 40},
  ],
};

void main() {
  group('the feed', () {
    test(
      'a widget of layout 2: its fields, the previous answer and the shares',
      () {
        final block = _block(<Map<String, dynamic>>[
          _slide('101', <Map<String, dynamic>>[
            _vote(
              showResults: true,
              allowReanswer: true,
              gotoA: 103,
              answer: <String, dynamic>{
                'option_ids': <String>['a'],
                'value': null,
                'text': null,
                'score': 2,
              },
              results: _results,
            ),
          ]),
        ], score: 7);
        final story = block.stories.single;
        expect(story.widgetScore, 7);
        final widget = story.slides.single.elements
            .whereType<StoryWidgetElement>()
            .single;
        expect(widget.widgetType, 'vote');
        expect(widget.uniqid, 'w1');
        expect(widget.frame, const StoryElementFrame(x: 4, y: 40, w: 92));
        expect(widget.question, 'Coffee or tea?');
        expect(widget.allowReanswer, isTrue);
        expect(widget.showResults, isTrue);
        expect(
          <String>[for (final o in widget.options) o.id],
          <String>['a', 'b'],
        );
        expect(widget.options.first.gotoSlideId, '103');
        expect(widget.options.last.gotoSlideId, isNull);
        expect(widget.range, <String, Object?>{'min': 1, 'max': 5});
        expect(widget.answer!.optionIds, <String>['a']);
        expect(widget.answer!.score, 2);
        expect(widget.results!.total, 5);
        expect(widget.results!.percentOf('a'), 60);
        expect(widget.results!.percentOf('x'), 0);
        expect(StoryWidgetRenderers.draws(widget), isTrue);
      },
    );

    test(
      'only in the free layout with a frame; unknown types are not drawn',
      () {
        StoryWidgetElement? widgetOf(Map<String, dynamic> slide) {
          final elements = _block(<Map<String, dynamic>>[
            slide,
          ]).stories.single.slides.single.elements;
          final widgets = elements.whereType<StoryWidgetElement>();
          return widgets.isEmpty ? null : widgets.single;
        }

        expect(
          widgetOf(_slide('1', <Map<String, dynamic>>[_vote()], layout: null)),
          isNull,
        );
        expect(
          widgetOf(
            _slide('1', <Map<String, dynamic>>[_vote()..remove('frame')]),
          ),
          isNull,
        );
        expect(
          widgetOf(
            _slide('1', <Map<String, dynamic>>[_vote()..remove('uniqid')]),
          ),
          isNull,
        );
        final quiz = widgetOf(
          _slide('1', <Map<String, dynamic>>[_vote(type: 'quiz')]),
        )!;
        expect(StoryWidgetRenderers.draws(quiz), isFalse);
        final lonely = widgetOf(
          _slide('1', <Map<String, dynamic>>[
            _vote()
              ..['options'] = <Map<String, dynamic>>[
                <String, dynamic>{'id': 'a', 'label': 'One'},
              ],
          ]),
        )!;
        expect(
          StoryWidgetRenderers.draws(lonely),
          isFalse,
          reason: '2+ options',
        );
        // The old feed knows nothing of widgets.
        final old = StorySlide.fromJson(
          _slide('1', <Map<String, dynamic>>[_vote()]),
        );
        expect(old.elements.whereType<StoryWidgetElement>(), isEmpty);
      },
    );

    test('the slide after the answer: the server, else the chosen option', () {
      final widget =
          _block(<Map<String, dynamic>>[
                _slide('1', <Map<String, dynamic>>[_vote(gotoA: 103)]),
              ]).stories.single.slides.single.elements
              .whereType<StoryWidgetElement>()
              .single;
      expect(
        storyWidgetGotoOf(widget, const StoryWidgetReply(gotoSlideId: '105')),
        '105',
      );
      expect(
        storyWidgetGotoOf(
          widget,
          const StoryWidgetReply(
            answer: StoryWidgetAnswer(optionIds: <String>['a']),
          ),
        ),
        '103',
      );
      expect(
        storyWidgetGotoOf(
          widget,
          const StoryWidgetReply(),
          const StoryWidgetAnswer(optionIds: <String>['a']),
        ),
        '103',
      );
      expect(
        storyWidgetGotoOf(
          widget,
          const StoryWidgetReply(
            answer: StoryWidgetAnswer(optionIds: <String>['b']),
          ),
        ),
        isNull,
      );
    });
  });

  group('the player', () {
    final h = StoriesV3Harness();

    /// Bodies of `widget_answers`.
    final answers = <Map<String, dynamic>>[];
    final answerUris = <Uri>[];

    /// How the server answers the next answer: status and payload; a [Completer] —
    /// waits for it.
    late ({int status, Map<String, dynamic> payload}) Function(
      Map<String, dynamic> body,
    )
    reply;
    Completer<void>? hold;

    setUp(() {
      h.setUp();
      // Every test starts on a device without kept answers.
      SharedPreferences.setMockInitialValues(<String, Object>{});
      StoryPollStore.instance = StoryPollStore();
      answers.clear();
      answerUris.clear();
      hold = null;
      reply = (body) => (
        status: 200,
        payload: <String, dynamic>{
          'answer': <String, dynamic>{
            'option_ids': body['option_ids'],
            'value': null,
            'text': null,
            'score': 0,
          },
          'score': 0,
        },
      );
      final send = StoriesApiV3.send;
      StoriesApiV3.send = (method, uri, body) async {
        if (method == 'POST' && uri.path.endsWith('/widget_answers')) {
          final json = jsonDecode(body!) as Map<String, dynamic>;
          answers.add(json);
          answerUris.add(uri);
          final wait = hold;
          if (wait != null) await wait.future;
          final r = reply(json);
          return (
            status: r.status,
            body: jsonEncode(<String, dynamic>{
              'status': r.status == 200 ? 'success' : 'error',
              'payload': r.payload,
            }),
          );
        }
        return send(method, uri, body);
      };
    });
    tearDown(h.tearDown);

    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await h.bar(tester);
      await h.open(tester, 'Story 5');
    }

    Finder option(String id) =>
        find.byKey(ValueKey<String>('story-widget-option-$id'));

    bool lit(WidgetTester tester, String id) =>
        tester
            .widget<Container>(
              find
                  .descendant(of: option(id), matching: find.byType(Container))
                  .first,
            )
            .foregroundDecoration !=
        null;

    List<SdkEvent> widgetAnswers() => <SdkEvent>[
      for (final event in h.got)
        if (event.type == 'widget_answer') event,
    ];

    testWidgets('a vote: the answer by a tap, the pause while it is sent, the '
        'chosen option lit, widget_answer', (tester) async {
      h.stories.add(
        harnessStory(5, <Map<String, dynamic>>[
          _slide('101', <Map<String, dynamic>>[_vote()], duration: 2),
          _slide('102', const <Map<String, dynamic>>[]),
        ]),
      );
      await open(tester);
      expect(find.byType(PersonalizationStoryWidget), findsOneWidget);
      expect(find.text('Coffee or tea?'), findsOneWidget);
      expect(lit(tester, 'a'), isFalse);

      hold = Completer<void>();
      await tester.tap(option('a'));
      await tester.pump();
      expect(lit(tester, 'a'), isTrue, reason: 'lit at once');
      // Sending holds the slide: 2 s go by, the slide stays.
      await h.wait(tester, const Duration(seconds: 3));
      expect(find.text('Slide 101'), findsOneWidget);
      expect(
        answerUris.single.path,
        '/api/v3/storefront/stories/block/widget_answers',
      );
      expect(answers.single, <String, dynamic>{
        'shop_id': 'shop',
        'did': 'did-1',
        'sid': 'sid-1',
        'segment': answers.single['segment'],
        'stream': answers.single['stream'],
        'story_id': '5',
        'slide_id': '101',
        'widget_id': 'w1',
        'option_ids': <Object?>['a'],
      });
      expect(widgetAnswers(), isEmpty, reason: 'not accepted yet');

      hold!.complete();
      await tester.pump();
      await tester.pump();
      expect(lit(tester, 'a'), isTrue);
      expect(lit(tester, 'b'), isFalse);
      expect(find.text('Answer again'), findsNothing);
      final event = widgetAnswers().single;
      expect(event.campaignId, 5);
      expect(event.slideId, 101);
      expect(event.params, <String, Object?>{
        'widget_type': 'vote',
        'widget_id': 'w1',
        'option_ids': <Object?>['a'],
        'score': 0,
      });
      // Not on the server as an event: the server writes it itself.
      expect(h.sent().where((e) => e.startsWith('widget')), isEmpty);
      // The slide runs again: its 2 s are over.
      await h.wait(tester, const Duration(milliseconds: 2500));
      await h.settle(tester);
      expect(find.text('Slide 102'), findsOneWidget);
      await h.tapCross(tester);
    });

    testWidgets('a finger on the card holds the slide', (tester) async {
      h.stories.add(
        harnessStory(5, <Map<String, dynamic>>[
          _slide('101', <Map<String, dynamic>>[_vote()], duration: 1),
          _slide('102', const <Map<String, dynamic>>[]),
        ]),
      );
      await open(tester);
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Coffee or tea?')),
      );
      await h.wait(tester, const Duration(seconds: 2));
      expect(find.text('Slide 101'), findsOneWidget);
      await gesture.up();
      await h.wait(tester, const Duration(milliseconds: 1500));
      await h.settle(tester);
      expect(find.text('Slide 102'), findsOneWidget);
      await h.tapCross(tester);
    });

    testWidgets('show_results: the shares; allow_reanswer: "Answer again" and '
        'a new answer', (tester) async {
      reply = (body) => (
        status: 200,
        payload: <String, dynamic>{
          'answer': <String, dynamic>{'option_ids': body['option_ids']},
          'results': _results,
        },
      );
      h.stories.add(
        harnessStory(5, <Map<String, dynamic>>[
          _slide('101', <Map<String, dynamic>>[
            _vote(showResults: true, allowReanswer: true),
          ]),
        ]),
      );
      await open(tester);
      expect(find.text('60%'), findsNothing);
      await tester.tap(option('b'));
      await tester.pump();
      await tester.pump();
      expect(find.text('60%'), findsOneWidget);
      expect(find.text('40%'), findsOneWidget);
      expect(lit(tester, 'b'), isTrue);
      await tester.tap(find.text('Answer again'));
      await tester.pump();
      expect(find.text('60%'), findsNothing, reason: 'the form again');
      expect(lit(tester, 'b'), isTrue, reason: 'the previous answer is shown');
      await tester.tap(option('a'));
      await tester.pump();
      await tester.pump();
      expect(answers, hasLength(2));
      expect(answers.last['option_ids'], <Object?>['a']);
      expect(lit(tester, 'a'), isTrue);
      expect(lit(tester, 'b'), isFalse);
      expect(widgetAnswers(), hasLength(2));
      await h.tapCross(tester);
    });

    testWidgets('the answer from the feed is shown; without allow_reanswer — '
        'no link', (tester) async {
      h.stories.add(
        harnessStory(5, <Map<String, dynamic>>[
          _slide('101', <Map<String, dynamic>>[
            _vote(
              showResults: true,
              answer: <String, dynamic>{
                'option_ids': <String>['a'],
              },
              results: _results,
            ),
          ]),
        ]),
      );
      await open(tester);
      expect(lit(tester, 'a'), isTrue);
      expect(find.text('60%'), findsOneWidget);
      expect(find.text('Answer again'), findsNothing);
      await tester.tap(option('b'), warnIfMissed: false);
      await tester.pump();
      expect(answers, isEmpty, reason: 'answered');
      await h.tapCross(tester);
    });

    group('the answer on the device', () {
      const key = 'personalization.storiesPolls.shop.stories_widget_did-1_5_w1';

      Future<void> device(Map<String, Object> values) async {
        SharedPreferences.setMockInitialValues(values);
        StoryPollStore.instance = StoryPollStore();
        await StoryPollStore.instance.load();
      }

      String kept(List<String> options) => jsonEncode(<String, Object?>{
        'answer': <String, Object?>{'option_ids': options},
        'results': null,
        'saved_at': DateTime.now().millisecondsSinceEpoch,
      });

      testWidgets('kept by shop, did, campaign and widget; a new feed without '
          'an answer shows it', (tester) async {
        await device(<String, Object>{});
        h.stories.add(
          harnessStory(5, <Map<String, dynamic>>[
            _slide('101', <Map<String, dynamic>>[_vote()]),
          ]),
        );
        await open(tester);
        await tester.tap(option('a'));
        await tester.pump();
        await tester.pump();
        final preferences = await SharedPreferences.getInstance();
        expect(preferences.getKeys(), <String>{key});
        final record =
            jsonDecode(preferences.getString(key)!) as Map<String, dynamic>;
        expect(record['answer'], <String, dynamic>{
          'option_ids': <Object?>['a'],
          'score': 0,
        });
        expect(record['saved_at'], isA<int>());
        await h.tapCross(tester);

        // A new feed: new elements without the answer.
        await open(tester);
        expect(lit(tester, 'a'), isTrue);
        expect(lit(tester, 'b'), isFalse);
        await tester.tap(option('b'), warnIfMissed: false);
        await tester.pump();
        expect(answers, hasLength(1), reason: 'answered');
        await h.tapCross(tester);
      });

      testWidgets('the feed answer wins; a kept answer of options the widget '
          'no longer has is dropped', (tester) async {
        await device(<String, Object>{
          key: kept(<String>['a']),
        });
        h.stories.add(
          harnessStory(5, <Map<String, dynamic>>[
            _slide('101', <Map<String, dynamic>>[
              _vote(
                answer: <String, dynamic>{
                  'option_ids': <String>['b'],
                },
              ),
            ]),
          ]),
        );
        await open(tester);
        expect(lit(tester, 'b'), isTrue);
        expect(lit(tester, 'a'), isFalse);
        await h.tapCross(tester);

        await device(<String, Object>{
          key: kept(<String>['z']),
        });
        h.stories
          ..clear()
          ..add(
            harnessStory(5, <Map<String, dynamic>>[
              _slide('101', <Map<String, dynamic>>[_vote()]),
            ]),
          );
        await open(tester);
        expect(lit(tester, 'a'), isFalse);
        expect(lit(tester, 'b'), isFalse);
        await tester.tap(option('b'));
        await tester.pump();
        expect(answers, hasLength(1), reason: 'the form is back');
        await tester.pump();
        await h.tapCross(tester);
      });
    });

    testWidgets('409 with the previous answer: shown, no event; an error: '
        'the error text, no event', (tester) async {
      reply = (body) => (
        status: 409,
        payload: <String, dynamic>{
          'answer': <String, dynamic>{
            'option_ids': <String>['b'],
          },
        },
      );
      h.stories.add(
        harnessStory(5, <Map<String, dynamic>>[
          _slide('101', <Map<String, dynamic>>[
            _vote(),
            _vote(
              uniqid: 'w2',
              frame: <String, dynamic>{'x': 4, 'y': 70, 'w': 92},
            ),
          ]),
        ]),
      );
      await open(tester);
      await tester.tap(option('a').first);
      await tester.pump();
      await tester.pump();
      expect(lit(tester, 'b'), isTrue, reason: 'the answer the server keeps');
      expect(widgetAnswers(), isEmpty);

      reply = (body) => (status: 409, payload: <String, dynamic>{});
      final second = find.descendant(
        of: find.byKey(const ValueKey<String>('story-widget-w2')),
        matching: option('a'),
      );
      await tester.tap(second);
      await tester.pump();
      await tester.pump();
      expect(find.text(StoryPollTexts.defaultError), findsOneWidget);
      expect(widgetAnswers(), isEmpty);
      await h.tapCross(tester);
    });

    testWidgets(
      'goto_slide_id: 0.4 s later the slide of the option, the jumped '
      'slides empty, "back" to the widget; the answer is kept',
      (tester) async {
        h.stories.add(
          harnessStory(5, <Map<String, dynamic>>[
            _slide('101', <Map<String, dynamic>>[_vote(gotoA: 104)]),
            _slide('102', const <Map<String, dynamic>>[]),
            _slide('103', const <Map<String, dynamic>>[]),
            _slide('104', const <Map<String, dynamic>>[]),
          ]),
        );
        await open(tester);
        await tester.tap(option('a'));
        await tester.pump();
        await tester.pump();
        await h.wait(tester, const Duration(milliseconds: 300));
        expect(find.text('Slide 101'), findsOneWidget);
        await h.wait(tester, const Duration(milliseconds: 200));
        await h.settle(tester);
        expect(find.text('Slide 104'), findsOneWidget);
        final progress = tester.widget<PersonalizationStoryProgress>(
          find.byType(PersonalizationStoryProgress),
        );
        expect(progress.current, 3);
        expect(progress.skipped, <int>{1, 2});
        expect(h.sent().where((e) => e.startsWith('view ')), <String>[
          'view 5/101',
          'view 5/104',
        ]);

        // "Back" — the slide of the widget, answered.
        await tester.tapAt(const Offset(20, 400));
        await h.settle(tester);
        expect(find.text('Slide 101'), findsOneWidget);
        expect(lit(tester, 'a'), isTrue, reason: 'the answer is kept');
        expect(
          tester
              .widget<PersonalizationStoryProgress>(
                find.byType(PersonalizationStoryProgress),
              )
              .skipped,
          isEmpty,
        );
        await h.tapCross(tester);

        // Opened again from the same feed — still answered.
        await h.open(tester, 'Story 5');
        expect(find.text('Slide 101'), findsOneWidget);
        expect(lit(tester, 'a'), isTrue);
        await h.tapCross(tester);

        // The feed loaded again without the answer — the one kept on the device.
        await h.bar(tester);
        await h.open(tester, 'Story 5');
        expect(lit(tester, 'a'), isTrue);
        await h.tapCross(tester);
      },
    );

    testWidgets('goto with the shares: 1.5 s; the visitor left — no jump', (
      tester,
    ) async {
      reply = (body) => (
        status: 200,
        payload: <String, dynamic>{
          'answer': <String, dynamic>{'option_ids': body['option_ids']},
          'results': _results,
          'goto_slide_id': 103,
        },
      );
      h.stories.add(
        harnessStory(5, <Map<String, dynamic>>[
          _slide('101', <Map<String, dynamic>>[_vote(showResults: true)]),
          _slide('102', const <Map<String, dynamic>>[]),
          _slide('103', const <Map<String, dynamic>>[]),
        ]),
      );
      await open(tester);
      await tester.tap(option('b'));
      await tester.pump();
      await tester.pump();
      await h.wait(tester, const Duration(milliseconds: 1000));
      expect(find.text('Slide 101'), findsOneWidget);
      await h.wait(tester, const Duration(milliseconds: 600));
      await h.settle(tester);
      expect(find.text('Slide 103'), findsOneWidget);
      await h.tapCross(tester);

      // Left before the jump: nothing happens.
      h.stories
        ..clear()
        ..add(
          harnessStory(6, <Map<String, dynamic>>[
            _slide('201', <Map<String, dynamic>>[
              _vote(uniqid: 'w9', showResults: true),
            ]),
            _slide('202', const <Map<String, dynamic>>[]),
            _slide('203', const <Map<String, dynamic>>[]),
          ]),
        );
      reply = (body) => (
        status: 200,
        payload: <String, dynamic>{
          'answer': <String, dynamic>{'option_ids': body['option_ids']},
          'goto_slide_id': 203,
        },
      );
      await h.bar(tester);
      await h.open(tester, 'Story 6');
      await tester.tap(option('a'));
      await tester.pump();
      await tester.pump();
      await tester.tapAt(const Offset(370, 200));
      await h.settle(tester);
      expect(find.text('Slide 202'), findsOneWidget);
      await h.wait(tester, const Duration(seconds: 1));
      expect(find.text('Slide 202'), findsOneWidget);
      await h.tapCross(tester);
    });

    testWidgets('an unknown type and the old feed draw no widget', (
      tester,
    ) async {
      h.stories.add(
        harnessStory(5, <Map<String, dynamic>>[
          _slide('101', <Map<String, dynamic>>[_vote(type: 'quiz')]),
        ]),
      );
      await open(tester);
      expect(find.byType(PersonalizationStoryWidget), findsNothing);
      expect(find.text('Coffee or tea?'), findsNothing);
      await h.tapCross(tester);
    });
  });

  group('the API', () {
    test('409 without the previous answer is an error', () async {
      final h = StoriesV3Harness()..setUp();
      addTearDown(h.tearDown);
      StoriesApiV3.send = (method, uri, body) async =>
          (status: 409, body: '{"status":"error","message":"stopped"}');
      await expectLater(
        StoriesApiV3.answerWidget(
          h.sdk,
          'app.example',
          code: 'block',
          storyId: '5',
          slideId: '101',
          widgetId: 'w1',
          optionIds: <String>['a'],
        ),
        throwsA(
          isA<StoriesV3Exception>().having((e) => e.status, 'status', 409),
        ),
      );
    });

    test('the reply: answer, score, widget_score, results, goto', () async {
      final h = StoriesV3Harness()..setUp();
      addTearDown(h.tearDown);
      StoriesApiV3.send = (method, uri, body) async => (
        status: 200,
        body: jsonEncode(<String, dynamic>{
          'status': 'success',
          'payload': <String, dynamic>{
            'answer': <String, dynamic>{
              'option_ids': <String>['a'],
              'score': 3,
            },
            'score': 3,
            'widget_score': 10,
            'results': _results,
            'goto_slide_id': 104,
          },
        }),
      );
      final reply = await StoriesApiV3.answerWidget(
        h.sdk,
        'app.example',
        code: 'block',
        storyId: '5',
        slideId: '101',
        widgetId: 'w1',
        optionIds: <String>['a'],
      );
      expect(reply.answer!.optionIds, <String>['a']);
      expect(reply.score, 3);
      expect(reply.widgetScore, 10);
      expect(reply.results!.percentOf('b'), 40);
      expect(reply.gotoSlideId, '104');
      expect(reply.previous, isFalse);
    });
  });
}
