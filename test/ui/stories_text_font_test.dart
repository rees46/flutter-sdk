// The font of the project in a text block of a slide (`font_family`, DEV-4947): the
// Flutter family of that name, the base family `font_type` (as without it) as the
// fallback, a warning once per name the app does not have; any `font_size` 8–96.

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk/src/core/sdk_logs.dart';
import 'package:rees46_sdk/src/stories/stories_response.dart'
    show parseStoriesBlockV3;
import 'package:rees46_sdk/src/ui/widgets/stories_support.dart';

/// `FontManifest.json` with [families]; `null` — the bundle has none.
class _Fonts extends CachingAssetBundle {
  _Fonts(this.families);

  final List<String>? families;
  int reads = 0;

  @override
  Future<ByteData> load(String key) async {
    reads++;
    final families = this.families;
    if (key != 'FontManifest.json' || families == null) {
      throw FlutterError('no $key');
    }
    final json = jsonEncode(<Map<String, Object>>[
      for (final family in families)
        <String, Object>{'family': family, 'fonts': <Object>[]},
    ]);
    return ByteData.sublistView(utf8.encode(json));
  }

  @override
  Future<String> loadString(String key, {bool cache = true}) async =>
      utf8.decode((await load(key)).buffer.asUint8List());
}

StoryTextBlockElement _block(Map<String, dynamic> element, {bool v3 = true}) {
  final json = <String, dynamic>{
    'type': 'text_block',
    'text_input': 'Hello',
    ...element,
  };
  if (!v3) return StoryTextBlockElement.fromJson(json);
  return parseStoriesBlockV3(<String, dynamic>{
        'id': 1,
        'stories': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 1,
            'slides': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 1,
                'type': 'image',
                'elements': <Map<String, dynamic>>[json],
              },
            ],
          },
        ],
      }).stories.single.slides.single.elements.single
      as StoryTextBlockElement;
}

void main() {
  final logs = <SdkLogMessage>[];

  setUp(() {
    logs.clear();
    StoriesFonts.reset();
    StoriesFonts.bundle = _Fonts(<String>['Tele2 Sans']);
    SdkLogs.handler = logs.add;
  });

  tearDown(() {
    StoriesFonts.reset();
    StoriesFonts.bundle = rootBundle;
    SdkLogs.reset();
    PersonalizationTheme.configure();
  });

  group('parsing', () {
    test('font_family of API v3: a name of the dashboard, else none', () {
      String family(Object? value) =>
          _block(<String, dynamic>{'font_family': value}).fontFamily;
      expect(family('Tele2 Sans'), 'Tele2 Sans');
      expect(family(' Tele2_Sans-Bold.v2 '), 'Tele2_Sans-Bold.v2');
      expect(family('Шрифт 1'), 'Шрифт 1', reason: 'letters of any script');
      expect(family('a' * 64), 'a' * 64);
      expect(family('a' * 65), '', reason: 'longer than 64');
      expect(family('Bad"Name'), '');
      expect(family('Bad;Name'), '');
      expect(family(''), '');
      expect(family(null), '');
      expect(family(5), '');
      expect(_block(const <String, dynamic>{}).fontFamily, '');
      expect(
        _block(<String, dynamic>{
          'font_family': 'Tele2 Sans',
        }, v3: false).fontFamily,
        '',
        reason: 'the old feed',
      );
    });

    test('any font_size 8–96, not only the old list', () {
      for (final size in <String>['8', '13', '17', '25', '64', '96']) {
        final block = _block(<String, dynamic>{'font_size': size});
        expect(block.fontSize, double.parse(size));
        expect(
          storyTextBlock(block, newFeed: true).fontSize,
          double.parse(size),
        );
      }
      expect(_block(<String, dynamic>{'font_size': 17}).fontSize, 17);
    });
  });

  group('storyTextBlock', () {
    test('the font of the project over the base family', () {
      final sans = storyTextBlock(
        _block(<String, dynamic>{
          'font_family': 'Tele2 Sans',
          'font_type': 'sans-serif',
          'font_size': '17',
          'bold': true,
          'italic': true,
        }),
        newFeed: true,
      );
      expect(sans.fontFamily, 'Tele2 Sans');
      expect(sans.fontFamilyFallback, isNull, reason: 'the font of the theme');
      expect(sans.fontSize, 17);
      expect(sans.bold, isTrue);
      expect(sans.italic, isTrue);

      final serif = storyTextBlock(
        _block(<String, dynamic>{
          'font_family': 'Tele2 Serif',
          'font_type': 'serif',
        }),
        newFeed: true,
      );
      expect(serif.fontFamily, 'Tele2 Serif');
      expect(serif.fontFamilyFallback, <String>[
        'serif',
        'Georgia',
        'Times New Roman',
      ]);

      final mono = storyTextBlock(
        _block(<String, dynamic>{
          'font_family': 'Tele2 Mono',
          'font_type': 'monospace',
        }),
        newFeed: true,
      );
      expect(mono.fontFamilyFallback, <String>[
        'monospace',
        'Menlo',
        'Courier',
      ]);
    });

    test('without font_family — as before', () {
      final serif = storyTextBlock(
        _block(<String, dynamic>{'font_type': 'serif'}),
        newFeed: true,
      );
      expect(serif.fontFamily, 'serif');
      expect(serif.fontFamilyFallback, <String>['Georgia', 'Times New Roman']);
      final sans = storyTextBlock(
        _block(<String, dynamic>{'font_type': 'sans-serif'}),
        newFeed: true,
      );
      expect(sans.fontFamily, isNull);
      expect(sans.fontFamilyFallback, isNull);
    });
  });

  group('drawn', () {
    Future<TextStyle> style(
      WidgetTester tester,
      Map<String, dynamic> element,
    ) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: storyTextBlock(_block(element), newFeed: true),
        ),
      );
      return tester.widget<Text>(find.text('Hello')).style!;
    }

    testWidgets('v3 clamps finite sizes and falls back for invalid sizes', (
      tester,
    ) async {
      for (final (value, expected) in <(Object, double)>[
        (-100, 8),
        (0, 8),
        ('7.99', 8),
        (8, 8),
        (8.25, 8.25),
        ('95.99', 95.99),
        (96, 96),
        ('96.01', 96),
        (1e100, 96),
      ]) {
        final json = <String, dynamic>{'font_size': value};
        expect(_block(json).fontSize, expected);
        expect((await style(tester, json)).fontSize, expected);
      }
      for (final value in <Object?>[
        null,
        '',
        'invalid',
        true,
        double.nan,
        double.infinity,
        double.negativeInfinity,
        'NaN',
        'Infinity',
        '-Infinity',
        '1e999',
      ]) {
        final json = <String, dynamic>{'font_size': value};
        expect(_block(json).fontSize, StoryTextBlockElement.defaultFontSize);
        expect(
          (await style(tester, json)).fontSize,
          PersonalizationTypography.baseDefault.fontSize,
        );
      }
      expect(
        (await style(tester, {})).fontSize,
        PersonalizationTypography.baseDefault.fontSize,
      );
    });

    test(
      'legacy preserves sizes; v3 also guards manually constructed blocks',
      () {
        for (final (value, expected) in <(double, double)>[(7, 8), (100, 96)]) {
          final legacy = _block({'font_size': value}, v3: false);
          expect(legacy.fontSize, value);
          expect(storyTextBlock(legacy).fontSize, value);
          final manual = StoryTextBlockElement(text: 'Hello', fontSize: value);
          expect(storyTextBlock(manual, newFeed: true).fontSize, expected);
        }
        expect(
          storyTextBlock(_block({'font_size': 'invalid'}, v3: false)).fontSize,
          StoryTextBlockElement.defaultFontSize,
        );
        expect(
          storyTextBlock(_block({'font_size': 'NaN'}, v3: false)).fontSize,
          isNaN,
        );
        expect(
          storyTextBlock(
            const StoryTextBlockElement(text: 'Hello', fontSize: double.nan),
            newFeed: true,
          ).fontSize,
          PersonalizationTypography.baseDefault.fontSize,
        );
      },
    );

    testWidgets('the family of the project, the theme font as the fallback', (
      tester,
    ) async {
      PersonalizationTheme.configure(
        fontFamily: const PersonalizationFontFamily(
          regular: 'Inter',
          emphasized: 'Inter SemiBold',
          package: 'brand',
        ),
      );
      final sans = await style(tester, <String, dynamic>{
        'font_family': 'Tele2 Sans',
        'font_type': 'sans-serif',
        'font_size': '17',
      });
      expect(sans.fontFamily, 'Tele2 Sans', reason: 'no package: the app font');
      expect(sans.fontFamilyFallback, <String>['packages/brand/Inter']);
      expect(sans.fontSize, 17);

      final bold = await style(tester, <String, dynamic>{
        'font_family': 'Tele2 Sans',
        'bold': true,
        'italic': true,
      });
      expect(bold.fontFamily, 'Tele2 Sans');
      expect(bold.fontWeight, FontWeight.w600);
      expect(bold.fontStyle, FontStyle.italic);
      expect(bold.fontFamilyFallback, <String>[
        'packages/brand/Inter SemiBold',
      ]);

      final serif = await style(tester, <String, dynamic>{
        'font_family': 'Tele2 Serif',
        'font_type': 'serif',
      });
      expect(serif.fontFamilyFallback, <String>[
        'serif',
        'Georgia',
        'Times New Roman',
      ]);

      // Without the project font — the theme font, as before.
      final plain = await style(tester, <String, dynamic>{
        'font_type': 'sans-serif',
      });
      expect(plain.fontFamily, 'packages/brand/Inter');
      expect(plain.fontFamilyFallback, isNull);
    });

    testWidgets('the system theme font: no fallback, the platform one', (
      tester,
    ) async {
      final sans = await style(tester, <String, dynamic>{
        'font_family': 'Tele2 Sans',
        'font_type': 'sans-serif',
      });
      expect(sans.fontFamily, 'Tele2 Sans');
      expect(sans.fontFamilyFallback, isNull);
    });
  });

  group('the log', () {
    test('a font the app does not have — one warning per name', () async {
      for (var i = 0; i < 3; i++) {
        storyTextBlock(
          _block(<String, dynamic>{'font_family': 'Missing Sans'}),
          newFeed: true,
        );
        storyTextBlock(
          _block(<String, dynamic>{'font_family': 'Tele2 Sans'}),
          newFeed: true,
        );
      }
      await pumpEventQueue();
      expect(logs, hasLength(1));
      expect(logs.single.level, LogLevel.warning);
      expect(logs.single.code, 'stories_v3');
      expect(logs.single.message, contains('"Missing Sans"'));

      storyTextBlock(
        _block(<String, dynamic>{'font_family': 'Other'}),
        newFeed: true,
      );
      await pumpEventQueue();
      expect(logs, hasLength(2), reason: 'another name');
      expect((StoriesFonts.bundle as _Fonts).reads, 1, reason: 'read once');
    });

    test('no font list — no warning', () async {
      StoriesFonts.bundle = _Fonts(null);
      storyTextBlock(
        _block(<String, dynamic>{'font_family': 'Missing Sans'}),
        newFeed: true,
      );
      await pumpEventQueue();
      expect(logs, isEmpty);
    });

    test(
      'the old feed and blocks without a project font check nothing',
      () async {
        storyTextBlock(
          _block(<String, dynamic>{'font_family': 'Missing'}, v3: false),
        );
        storyTextBlock(
          _block(<String, dynamic>{'font_type': 'serif'}),
          newFeed: true,
        );
        await pumpEventQueue();
        expect(logs, isEmpty);
        expect((StoriesFonts.bundle as _Fonts).reads, 0);
      },
    );
  });
}
