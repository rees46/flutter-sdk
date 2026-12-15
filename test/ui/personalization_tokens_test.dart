import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

/// The tokens added with the Figma update of 2026-11: light, dark.
final Map<String, (Color Function(PersonalizationColors), int, int)> _added = {
  'semanticSuccess': ((c) => c.semanticSuccess, 0xFF16AE13, 0xFF16AE13),
  'semanticInfoHeavy': ((c) => c.semanticInfoHeavy, 0xFF0068B2, 0xFF32B9FF),
  'semanticInfoSubtle': ((c) => c.semanticInfoSubtle, 0xFF32B9FF, 0xFF0068B2),
  'semanticWarningHeavy': (
    (c) => c.semanticWarningHeavy,
    0xFFAF4A09,
    0xFFFFAE5C,
  ),
  'semanticWarningSubtle': (
    (c) => c.semanticWarningSubtle,
    0xFFFFAE5C,
    0xFFAF4A09,
  ),
  'semanticSuccessHeavy': (
    (c) => c.semanticSuccessHeavy,
    0xFF0A770A,
    0xFF71FF6A,
  ),
  'semanticSuccessSubtle': (
    (c) => c.semanticSuccessSubtle,
    0xFF71FF6A,
    0xFF0A770A,
  ),
  'semanticDangerHeavy': ((c) => c.semanticDangerHeavy, 0xFF9A0000, 0xFFFF8C8C),
  'semanticDangerSubtle': (
    (c) => c.semanticDangerSubtle,
    0xFFFF8C8C,
    0xFF9A0000,
  ),
  'semanticNeutral': ((c) => c.semanticNeutral, 0xFF737373, 0xFF737373),
  'semanticNeutralHeavy': (
    (c) => c.semanticNeutralHeavy,
    0xFF262626,
    0xFFCCCCCC,
  ),
  'neutral200': ((c) => c.neutral200, 0x33000000, 0x33FFFFFF),
  'neutral300': ((c) => c.neutral300, 0x4D000000, 0x4DFFFFFF),
  'neutral400': ((c) => c.neutral400, 0x66000000, 0x66FFFFFF),
  'neutral500': ((c) => c.neutral500, 0x80000000, 0x80FFFFFF),
  'neutral600': ((c) => c.neutral600, 0x99000000, 0x99FFFFFF),
  'neutral700': ((c) => c.neutral700, 0xB2000000, 0xB2FFFFFF),
  'neutral800': ((c) => c.neutral800, 0xCC000000, 0xCCFFFFFF),
  'neutral900': ((c) => c.neutral900, 0xE6000000, 0xE6FFFFFF),
  'neutral50Solid': ((c) => c.neutral50Solid, 0xFFF2F2F2, 0xFF0D0D0D),
  'neutral100Solid': ((c) => c.neutral100Solid, 0xFFE5E5E5, 0xFF1A1A1A),
  'neutral200Solid': ((c) => c.neutral200Solid, 0xFFCCCCCC, 0xFF262626),
  'neutral300Solid': ((c) => c.neutral300Solid, 0xFFB2B2B2, 0xFF333333),
  'neutral400Solid': ((c) => c.neutral400Solid, 0xFF8C8C8C, 0xFF4D4D4D),
  'neutral500Solid': ((c) => c.neutral500Solid, 0xFF737373, 0xFF737373),
  'neutral600Solid': ((c) => c.neutral600Solid, 0xFF4D4D4D, 0xFF8C8C8C),
  'neutral700Solid': ((c) => c.neutral700Solid, 0xFF333333, 0xFFB2B2B2),
  'neutral800Solid': ((c) => c.neutral800Solid, 0xFF262626, 0xFFCCCCCC),
  'neutral900Solid': ((c) => c.neutral900Solid, 0xFF0D0D0D, 0xFFF2F2F2),
  'brandSecondary': ((c) => c.brandSecondary, 0xFF737373, 0xFF737373),
  'brandSecondaryHeavy': ((c) => c.brandSecondaryHeavy, 0xFF262626, 0xFFCCCCCC),
  'brandSecondarySubtle': (
    (c) => c.brandSecondarySubtle,
    0xA6737373,
    0xA6737373,
  ),
  'brandPrimaryHeavy': ((c) => c.brandPrimaryHeavy, 0xFF004BC0, 0xFF32AFFF),
  'brandPrimarySubtle': ((c) => c.brandPrimarySubtle, 0xA6007DF2, 0xA6007DF2),
  'brandWhite': ((c) => c.brandWhite, 0xFFFFFFFF, 0xFFFFFFFF),
  'brandBlack': ((c) => c.brandBlack, 0xFF000000, 0xFF000000),
  'brandBackground': ((c) => c.brandBackground, 0xFFF2F2F2, 0xFF0D0D0D),
  'backgroundSurvey': ((c) => c.backgroundSurvey, 0x80FFFFFF, 0x80000000),
};

/// A colour set a host builds from scratch, without the added tokens — as written
/// before they existed.
PersonalizationColors _oldSet({
  required Color text,
  required Color background,
}) {
  const grey = Color(0xFF808080);
  return PersonalizationColors(
    brandPrimary: grey,
    neutral50: grey,
    neutral100: grey,
    semanticWarning: grey,
    semanticDanger: grey,
    semanticInfo: grey,
    neutralSubtle: grey,
    backgroundGeneric: background,
    backgroundCard: grey,
    backgroundFloat: grey,
    backgroundModal: grey,
    backgroundInput: grey,
    backgroundTransparent: grey,
    backgroundInputDisabled: grey,
    buttonPrimary: grey,
    buttonPrimaryFocus: grey,
    buttonSecondary: grey,
    buttonSecondaryOnDark: grey,
    buttonSecondaryFocus: grey,
    buttonPrimaryDisabled: grey,
    buttonSecondaryDisabled: grey,
    buttonGhost: grey,
    lineBrand: grey,
    lineGeneric: grey,
    lineGenericSubtle: grey,
    lineInput: grey,
    lineInputFocus: grey,
    textPrimary: text,
    textSecondary: grey,
    textHint: grey,
    textDarkPrimary: grey,
    textDarkSecondary: grey,
    textDarkHint: grey,
    textLightPrimary: grey,
    textLightSecondary: grey,
    textLightHint: grey,
    textInvertedPrimary: grey,
    textInvertedSecondary: grey,
    textInvertedHint: grey,
    textBrand: grey,
    textLink: grey,
    textLinkVisited: grey,
    shadowHeavy: grey,
  );
}

void main() {
  test('the added tokens have the values of the design file', () {
    for (final MapEntry(key: name, value: (read, light, dark))
        in _added.entries) {
      expect(read(PersonalizationColors.light), Color(light), reason: name);
      expect(read(PersonalizationColors.dark), Color(dark), reason: name);
    }
  });

  test('two existing tokens follow the design file', () {
    expect(
      PersonalizationColors.light.backgroundInput,
      const Color(0xFFFFFFFF),
    );
    expect(PersonalizationColors.dark.backgroundInput, const Color(0xFF0D0D0D));
    expect(PersonalizationColors.light.neutralSubtle, const Color(0xFFCCCCCC));
    expect(PersonalizationColors.dark.neutralSubtle, const Color(0xFF333333));
  });

  test('the opacity of a disabled control', () {
    expect(PersonalizationOpacity.disabled, 0.55);
  });

  test('a set built without the added tokens takes the ones of its scheme', () {
    final light = _oldSet(text: Colors.black, background: Colors.white);
    final dark = _oldSet(text: Colors.white, background: Colors.black);
    for (final MapEntry(key: name, value: (read, lightValue, darkValue))
        in _added.entries) {
      expect(read(light), Color(lightValue), reason: name);
      expect(read(dark), Color(darkValue), reason: name);
    }
    // A copy stays as it was built: nothing is frozen into it.
    expect(
      dark.copyWith(brandPrimary: Colors.red).semanticInfoHeavy,
      PersonalizationColors.dark.semanticInfoHeavy,
    );
  });

  test('copyWith replaces an added token and keeps the others', () {
    const success = Color(0xFF123456);
    final colors = PersonalizationColors.dark.copyWith(
      semanticSuccess: success,
    );
    expect(colors.semanticSuccess, success);
    expect(
      colors.semanticWarningSubtle,
      PersonalizationColors.dark.semanticWarningSubtle,
    );
    final recoloured = PersonalizationColors.light.copyWith(
      neutral900Solid: success,
    );
    expect(recoloured.neutral900Solid, success);
    expect(recoloured.semanticSuccess, const Color(0xFF16AE13));
  });

  testWidgets('without dark colours the dark scheme takes the subtle brand', (
    tester,
  ) async {
    addTearDown(PersonalizationTheme.configure);
    const subtle = Color(0xA67C3AED);
    PersonalizationTheme.configure(
      lightColors: PersonalizationColors.light.copyWith(
        brandPrimary: const Color(0xFF7C3AED),
        brandPrimarySubtle: subtle,
      ),
    );
    late PersonalizationColors colors;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Builder(
          builder: (context) {
            colors = PersonalizationColors.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(colors.brandPrimarySubtle, subtle);
    expect(
      colors.semanticWarningSubtle,
      PersonalizationColors.dark.semanticWarningSubtle,
    );
  });
}
