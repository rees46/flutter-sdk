import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

void main() {
  for (final (brightness, colors) in kitSchemes) {
    testWidgets('recent searches have a cross of the hint colour, rows have '
        'images of 40 rounded by Button LG, ${brightness.name}', (
      tester,
    ) async {
      final picture = await kitPicture(tester);
      await tester.pumpWidget(
        kitHost(
          SingleChildScrollView(
            child: SizedBox(
              width: 370,
              child: PersonalizationInstantSearch(
                placeholder: 'want to buy...',
                cancelText: 'Cancel',
                recentLabel: 'Recent searches',
                clearText: 'Clear',
                recentSearches: const ['mens winter boots', 'bag'],
                moreText: 'more',
                categoriesLabel: 'Popular category',
                categories: [
                  PersonalizationSuggestion(
                    id: 'c1',
                    title: 'Category',
                    subtitle: 'Parent category',
                    image: picture,
                  ),
                ],
                productsLabel: 'Frequently searched',
                products: [
                  PersonalizationSuggestion(
                    id: 'p1',
                    title: 'Product',
                    subtitle: r'$875',
                    image: picture,
                  ),
                ],
                showImages: true,
                iconBuilder: kitIcon,
              ),
            ),
          ),
          brightness: brightness,
        ),
      );
      final crosses = tester.widgetList<KitIcon>(
        kitIconFinder(PersonalizationIcons.cross),
      );
      expect(crosses, hasLength(2));
      for (final cross in crosses) {
        expect(cross.color, colors.textHint);
      }
      final clips = tester.widgetList<ClipRRect>(
        find.descendant(
          of: find.byType(PersonalizationSuggestionRow),
          matching: find.byType(ClipRRect),
        ),
      );
      expect(clips, hasLength(2));
      for (final clip in clips) {
        expect(clip.borderRadius, BorderRadius.circular(12));
      }
      for (final image
          in find
              .descendant(
                of: find.byType(PersonalizationSuggestionRow),
                matching: find.byType(ClipRRect),
              )
              .evaluate()) {
        expect(tester.getSize(find.byWidget(image.widget)), const Size(40, 40));
      }
    });
  }
}
