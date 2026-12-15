import 'package:flutter/material.dart';

import 'personalization_theme.dart';

/// Цвета дизайн-системы.
///
/// Figma Mobile SDK UI Kit (SSwS49L1fG1psWA7xbakV6), коллекция переменных Color,
/// режимы Light и Dark. Сверено 2026-11-24.
///
/// Набор цветов внутри [PersonalizationTheme]: подключается не сам по себе,
/// а полем темы, и читается через [of] или `PersonalizationTheme.of(context).colors`.
@immutable
class PersonalizationColors {
  final Color brandPrimary;

  /// Neutral 50: полупрозрачная ступень, одинаково заметна на любом фоне — заглушки картинок.
  final Color neutral50;

  /// Neutral 100: вдвое плотнее Neutral 50 — подложка таймера сторис.
  final Color neutral100;

  final Color semanticWarning;
  final Color semanticDanger;

  /// Semantic/Info: синий для информационных плашек — фон текстовых блоков сторис.
  final Color semanticInfo;

  /// Semantic/Neutral Subtle: приглушённый нейтральный — кольцо просмотренной сторис.
  final Color neutralSubtle;
  final Color backgroundGeneric;
  final Color backgroundCard;

  /// Поверхности поверх карточки. В светлой все три белые, различаются только
  /// в тёмной: Card #1A1A1A, Float #262626, Modal #333333.
  final Color backgroundFloat;
  final Color backgroundModal;
  final Color backgroundInput;
  final Color backgroundTransparent;
  final Color backgroundInputDisabled;
  final Color buttonPrimary;
  final Color buttonPrimaryFocus;
  final Color buttonSecondary;

  /// Secondary поверх тёмного (картинки-фона): белая 5%, как в тёмном режиме файла.
  final Color buttonSecondaryOnDark;
  final Color buttonSecondaryFocus;
  final Color buttonPrimaryDisabled;
  final Color buttonSecondaryDisabled;
  final Color buttonGhost;
  final Color lineBrand;
  final Color lineGeneric;
  final Color lineGenericSubtle;
  final Color lineInput;
  final Color lineInputFocus;
  final Color textPrimary;
  final Color textSecondary;
  final Color textHint;
  final Color textDarkPrimary;
  final Color textDarkSecondary;
  final Color textDarkHint;
  final Color textLightPrimary;
  final Color textLightSecondary;
  final Color textLightHint;
  final Color textInvertedPrimary;
  final Color textInvertedSecondary;
  final Color textInvertedHint;
  final Color textBrand;
  final Color textLink;
  final Color textLinkVisited;

  /// Shadow/Heavy: цвет тени вместе с её прозрачностью — 8% в светлой, 50% в тёмной.
  final Color shadowHeavy;

  // Токены, появившиеся после первой версии набора. В конструкторе они необязательны:
  // набор, собранный хостом без них, берёт значения макета для своей схемы ([_base]).
  final Color? _semanticSuccess;
  final Color? _semanticInfoHeavy;
  final Color? _semanticInfoSubtle;
  final Color? _semanticWarningHeavy;
  final Color? _semanticWarningSubtle;
  final Color? _semanticSuccessHeavy;
  final Color? _semanticSuccessSubtle;
  final Color? _semanticDangerHeavy;
  final Color? _semanticDangerSubtle;
  final Color? _semanticNeutral;
  final Color? _semanticNeutralHeavy;
  final Color? _neutral200;
  final Color? _neutral300;
  final Color? _neutral400;
  final Color? _neutral500;
  final Color? _neutral600;
  final Color? _neutral700;
  final Color? _neutral800;
  final Color? _neutral900;
  final Color? _neutral50Solid;
  final Color? _neutral100Solid;
  final Color? _neutral200Solid;
  final Color? _neutral300Solid;
  final Color? _neutral400Solid;
  final Color? _neutral500Solid;
  final Color? _neutral600Solid;
  final Color? _neutral700Solid;
  final Color? _neutral800Solid;
  final Color? _neutral900Solid;
  final Color? _brandSecondary;
  final Color? _brandSecondaryHeavy;
  final Color? _brandSecondarySubtle;
  final Color? _brandPrimaryHeavy;
  final Color? _brandPrimarySubtle;
  final Color? _brandWhite;
  final Color? _brandBlack;
  final Color? _brandBackground;
  final Color? _backgroundSurvey;

  /// Semantic/Success: зелёный успеха — бейдж, статус, состояние «готово».
  Color get semanticSuccess => _semanticSuccess ?? _base._semanticSuccess!;

  /// Semantic/Info Heavy и Info Subtle: плотная и приглушённая ступени Semantic/Info.
  Color get semanticInfoHeavy =>
      _semanticInfoHeavy ?? _base._semanticInfoHeavy!;
  Color get semanticInfoSubtle =>
      _semanticInfoSubtle ?? _base._semanticInfoSubtle!;

  /// Semantic/Warning Heavy и Warning Subtle. Subtle — звёзды рейтинга.
  Color get semanticWarningHeavy =>
      _semanticWarningHeavy ?? _base._semanticWarningHeavy!;
  Color get semanticWarningSubtle =>
      _semanticWarningSubtle ?? _base._semanticWarningSubtle!;

  /// Semantic/Success Heavy и Success Subtle.
  Color get semanticSuccessHeavy =>
      _semanticSuccessHeavy ?? _base._semanticSuccessHeavy!;
  Color get semanticSuccessSubtle =>
      _semanticSuccessSubtle ?? _base._semanticSuccessSubtle!;

  /// Semantic/Danger Heavy и Danger Subtle.
  Color get semanticDangerHeavy =>
      _semanticDangerHeavy ?? _base._semanticDangerHeavy!;
  Color get semanticDangerSubtle =>
      _semanticDangerSubtle ?? _base._semanticDangerSubtle!;

  /// Semantic/Neutral и Neutral Heavy. Neutral Subtle — [neutralSubtle].
  Color get semanticNeutral => _semanticNeutral ?? _base._semanticNeutral!;
  Color get semanticNeutralHeavy =>
      _semanticNeutralHeavy ?? _base._semanticNeutralHeavy!;

  /// Neutral 200 … 900: полупрозрачные ступени, продолжение [neutral50] и [neutral100].
  Color get neutral200 => _neutral200 ?? _base._neutral200!;
  Color get neutral300 => _neutral300 ?? _base._neutral300!;
  Color get neutral400 => _neutral400 ?? _base._neutral400!;
  Color get neutral500 => _neutral500 ?? _base._neutral500!;
  Color get neutral600 => _neutral600 ?? _base._neutral600!;
  Color get neutral700 => _neutral700 ?? _base._neutral700!;
  Color get neutral800 => _neutral800 ?? _base._neutral800!;
  Color get neutral900 => _neutral900 ?? _base._neutral900!;

  /// Neutral 50 Solid … 900 Solid: непрозрачный ряд тех же ступеней.
  Color get neutral50Solid => _neutral50Solid ?? _base._neutral50Solid!;
  Color get neutral100Solid => _neutral100Solid ?? _base._neutral100Solid!;
  Color get neutral200Solid => _neutral200Solid ?? _base._neutral200Solid!;
  Color get neutral300Solid => _neutral300Solid ?? _base._neutral300Solid!;
  Color get neutral400Solid => _neutral400Solid ?? _base._neutral400Solid!;
  Color get neutral500Solid => _neutral500Solid ?? _base._neutral500Solid!;
  Color get neutral600Solid => _neutral600Solid ?? _base._neutral600Solid!;
  Color get neutral700Solid => _neutral700Solid ?? _base._neutral700Solid!;
  Color get neutral800Solid => _neutral800Solid ?? _base._neutral800Solid!;
  Color get neutral900Solid => _neutral900Solid ?? _base._neutral900Solid!;

  /// Brand/Secondary с плотной и приглушённой (65%) ступенями.
  Color get brandSecondary => _brandSecondary ?? _base._brandSecondary!;
  Color get brandSecondaryHeavy =>
      _brandSecondaryHeavy ?? _base._brandSecondaryHeavy!;
  Color get brandSecondarySubtle =>
      _brandSecondarySubtle ?? _base._brandSecondarySubtle!;

  /// Brand/Primary Heavy и Brand/Primary Subtle (65%).
  Color get brandPrimaryHeavy =>
      _brandPrimaryHeavy ?? _base._brandPrimaryHeavy!;
  Color get brandPrimarySubtle =>
      _brandPrimarySubtle ?? _base._brandPrimarySubtle!;

  /// Brand/White и Brand/Black: одинаковы в обеих темах.
  Color get brandWhite => _brandWhite ?? _base._brandWhite!;
  Color get brandBlack => _brandBlack ?? _base._brandBlack!;

  /// Brand/Background: фон бренда.
  Color get brandBackground => _brandBackground ?? _base._brandBackground!;

  /// Background/Survey: подложка опроса.
  Color get backgroundSurvey => _backgroundSurvey ?? _base._backgroundSurvey!;

  /// Набор из макета, из которого берутся незаданные необязательные токены: светлый или
  /// тёмный — по тому, светлее ли основной текст этого набора его же фона.
  PersonalizationColors get _base =>
      textPrimary.computeLuminance() > backgroundGeneric.computeLuminance()
      ? dark
      : light;

  const PersonalizationColors({
    required this.brandPrimary,
    required this.neutral50,
    required this.neutral100,
    required this.semanticWarning,
    required this.semanticDanger,
    required this.semanticInfo,
    required this.neutralSubtle,
    required this.backgroundGeneric,
    required this.backgroundCard,
    required this.backgroundFloat,
    required this.backgroundModal,
    required this.backgroundInput,
    required this.backgroundTransparent,
    required this.backgroundInputDisabled,
    required this.buttonPrimary,
    required this.buttonPrimaryFocus,
    required this.buttonSecondary,
    required this.buttonSecondaryOnDark,
    required this.buttonSecondaryFocus,
    required this.buttonPrimaryDisabled,
    required this.buttonSecondaryDisabled,
    required this.buttonGhost,
    required this.lineBrand,
    required this.lineGeneric,
    required this.lineGenericSubtle,
    required this.lineInput,
    required this.lineInputFocus,
    required this.textPrimary,
    required this.textSecondary,
    required this.textHint,
    required this.textDarkPrimary,
    required this.textDarkSecondary,
    required this.textDarkHint,
    required this.textLightPrimary,
    required this.textLightSecondary,
    required this.textLightHint,
    required this.textInvertedPrimary,
    required this.textInvertedSecondary,
    required this.textInvertedHint,
    required this.textBrand,
    required this.textLink,
    required this.textLinkVisited,
    required this.shadowHeavy,
    Color? semanticSuccess,
    Color? semanticInfoHeavy,
    Color? semanticInfoSubtle,
    Color? semanticWarningHeavy,
    Color? semanticWarningSubtle,
    Color? semanticSuccessHeavy,
    Color? semanticSuccessSubtle,
    Color? semanticDangerHeavy,
    Color? semanticDangerSubtle,
    Color? semanticNeutral,
    Color? semanticNeutralHeavy,
    Color? neutral200,
    Color? neutral300,
    Color? neutral400,
    Color? neutral500,
    Color? neutral600,
    Color? neutral700,
    Color? neutral800,
    Color? neutral900,
    Color? neutral50Solid,
    Color? neutral100Solid,
    Color? neutral200Solid,
    Color? neutral300Solid,
    Color? neutral400Solid,
    Color? neutral500Solid,
    Color? neutral600Solid,
    Color? neutral700Solid,
    Color? neutral800Solid,
    Color? neutral900Solid,
    Color? brandSecondary,
    Color? brandSecondaryHeavy,
    Color? brandSecondarySubtle,
    Color? brandPrimaryHeavy,
    Color? brandPrimarySubtle,
    Color? brandWhite,
    Color? brandBlack,
    Color? brandBackground,
    Color? backgroundSurvey,
  }) : _semanticSuccess = semanticSuccess,
       _semanticInfoHeavy = semanticInfoHeavy,
       _semanticInfoSubtle = semanticInfoSubtle,
       _semanticWarningHeavy = semanticWarningHeavy,
       _semanticWarningSubtle = semanticWarningSubtle,
       _semanticSuccessHeavy = semanticSuccessHeavy,
       _semanticSuccessSubtle = semanticSuccessSubtle,
       _semanticDangerHeavy = semanticDangerHeavy,
       _semanticDangerSubtle = semanticDangerSubtle,
       _semanticNeutral = semanticNeutral,
       _semanticNeutralHeavy = semanticNeutralHeavy,
       _neutral200 = neutral200,
       _neutral300 = neutral300,
       _neutral400 = neutral400,
       _neutral500 = neutral500,
       _neutral600 = neutral600,
       _neutral700 = neutral700,
       _neutral800 = neutral800,
       _neutral900 = neutral900,
       _neutral50Solid = neutral50Solid,
       _neutral100Solid = neutral100Solid,
       _neutral200Solid = neutral200Solid,
       _neutral300Solid = neutral300Solid,
       _neutral400Solid = neutral400Solid,
       _neutral500Solid = neutral500Solid,
       _neutral600Solid = neutral600Solid,
       _neutral700Solid = neutral700Solid,
       _neutral800Solid = neutral800Solid,
       _neutral900Solid = neutral900Solid,
       _brandSecondary = brandSecondary,
       _brandSecondaryHeavy = brandSecondaryHeavy,
       _brandSecondarySubtle = brandSecondarySubtle,
       _brandPrimaryHeavy = brandPrimaryHeavy,
       _brandPrimarySubtle = brandPrimarySubtle,
       _brandWhite = brandWhite,
       _brandBlack = brandBlack,
       _brandBackground = brandBackground,
       _backgroundSurvey = backgroundSurvey;

  static const PersonalizationColors light = PersonalizationColors(
    brandPrimary: Color(0xFF007DF2),
    neutral50: Color(0x0D000000),
    neutral100: Color(0x1A000000),
    semanticWarning: Color(0xFFF37A17),
    semanticDanger: Color(0xFFE51919),
    semanticInfo: Color(0xFF0087E8),
    neutralSubtle: Color(0xFFCCCCCC),
    backgroundGeneric: Color(0xFFF2F2F2),
    backgroundCard: Color(0xFFFFFFFF),
    backgroundFloat: Color(0xFFFFFFFF),
    backgroundModal: Color(0xFFFFFFFF),
    backgroundInput: Color(0xFFFFFFFF),
    backgroundTransparent: Color(0x00FFFFFF),
    backgroundInputDisabled: Color(0x0D000000),
    buttonPrimary: Color(0xFF007DF2),
    buttonPrimaryFocus: Color(0xFF004BC0),
    buttonSecondary: Color(0x0D000000),
    buttonSecondaryOnDark: Color(0x0DFFFFFF),
    buttonSecondaryFocus: Color(0x1A000000),
    // Brand/Primary с прозрачностью 65%.
    buttonPrimaryDisabled: Color(0xA6007DF2),
    buttonSecondaryDisabled: Color(0x0D000000),
    buttonGhost: Color(0x00FFFFFF),
    lineBrand: Color(0xFF007DF2),
    lineGeneric: Color(0x33000000),
    lineGenericSubtle: Color(0x0D000000),
    lineInput: Color(0x33000000),
    lineInputFocus: Color(0xFF007DF2),
    textPrimary: Color(0xFF000000),
    textSecondary: Color(0xB2000000),
    textHint: Color(0x66000000),
    textDarkPrimary: Color(0xFF000000),
    textDarkSecondary: Color(0xB2000000),
    textDarkHint: Color(0x66000000),
    textLightPrimary: Color(0xFFFFFFFF),
    textLightSecondary: Color(0xCCFFFFFF),
    textLightHint: Color(0x80FFFFFF),
    textInvertedPrimary: Color(0xFFFFFFFF),
    textInvertedSecondary: Color(0xCCFFFFFF),
    textInvertedHint: Color(0x80FFFFFF),
    textBrand: Color(0xFF007DF2),
    textLink: Color(0xFF007DF2),
    textLinkVisited: Color(0xFF4D00F2),
    shadowHeavy: Color(0x14000000),
    semanticSuccess: Color(0xFF16AE13),
    semanticInfoHeavy: Color(0xFF0068B2),
    semanticInfoSubtle: Color(0xFF32B9FF),
    semanticWarningHeavy: Color(0xFFAF4A09),
    semanticWarningSubtle: Color(0xFFFFAE5C),
    semanticSuccessHeavy: Color(0xFF0A770A),
    semanticSuccessSubtle: Color(0xFF71FF6A),
    semanticDangerHeavy: Color(0xFF9A0000),
    semanticDangerSubtle: Color(0xFFFF8C8C),
    semanticNeutral: Color(0xFF737373),
    semanticNeutralHeavy: Color(0xFF262626),
    neutral200: Color(0x33000000),
    neutral300: Color(0x4D000000),
    neutral400: Color(0x66000000),
    neutral500: Color(0x80000000),
    neutral600: Color(0x99000000),
    neutral700: Color(0xB2000000),
    neutral800: Color(0xCC000000),
    neutral900: Color(0xE6000000),
    neutral50Solid: Color(0xFFF2F2F2),
    neutral100Solid: Color(0xFFE5E5E5),
    neutral200Solid: Color(0xFFCCCCCC),
    neutral300Solid: Color(0xFFB2B2B2),
    neutral400Solid: Color(0xFF8C8C8C),
    neutral500Solid: Color(0xFF737373),
    neutral600Solid: Color(0xFF4D4D4D),
    neutral700Solid: Color(0xFF333333),
    neutral800Solid: Color(0xFF262626),
    neutral900Solid: Color(0xFF0D0D0D),
    brandSecondary: Color(0xFF737373),
    brandSecondaryHeavy: Color(0xFF262626),
    brandSecondarySubtle: Color(0xA6737373),
    brandPrimaryHeavy: Color(0xFF004BC0),
    brandPrimarySubtle: Color(0xA6007DF2),
    brandWhite: Color(0xFFFFFFFF),
    brandBlack: Color(0xFF000000),
    brandBackground: Color(0xFFF2F2F2),
    backgroundSurvey: Color(0x80FFFFFF),
  );

  static const PersonalizationColors dark = PersonalizationColors(
    brandPrimary: Color(0xFF007DF2),
    neutral50: Color(0x0DFFFFFF),
    neutral100: Color(0x1AFFFFFF),
    semanticWarning: Color(0xFFF37A17),
    semanticDanger: Color(0xFFE51919),
    semanticInfo: Color(0xFF0087E8),
    neutralSubtle: Color(0xFF333333),
    backgroundGeneric: Color(0xFF0D0D0D),
    backgroundCard: Color(0xFF1A1A1A),
    backgroundFloat: Color(0xFF262626),
    backgroundModal: Color(0xFF333333),
    backgroundInput: Color(0xFF0D0D0D),
    backgroundTransparent: Color(0x00FFFFFF),
    backgroundInputDisabled: Color(0x0DFFFFFF),
    buttonPrimary: Color(0xFF007DF2),
    buttonPrimaryFocus: Color(0xFF32AFFF),
    buttonSecondary: Color(0x0DFFFFFF),
    buttonSecondaryOnDark: Color(0x0DFFFFFF),
    buttonSecondaryFocus: Color(0x1AFFFFFF),
    // Brand/Primary с прозрачностью 65%.
    buttonPrimaryDisabled: Color(0xA6007DF2),
    buttonSecondaryDisabled: Color(0x0DFFFFFF),
    buttonGhost: Color(0x00FFFFFF),
    lineBrand: Color(0xFF007DF2),
    lineGeneric: Color(0x33FFFFFF),
    lineGenericSubtle: Color(0x0DFFFFFF),
    lineInput: Color(0x33FFFFFF),
    lineInputFocus: Color(0xFF007DF2),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xCCFFFFFF),
    textHint: Color(0x80FFFFFF),
    textDarkPrimary: Color(0xFF000000),
    textDarkSecondary: Color(0xB2000000),
    textDarkHint: Color(0x66000000),
    textLightPrimary: Color(0xFFFFFFFF),
    textLightSecondary: Color(0xCCFFFFFF),
    textLightHint: Color(0x80FFFFFF),
    textInvertedPrimary: Color(0xFF000000),
    textInvertedSecondary: Color(0xB2000000),
    textInvertedHint: Color(0x66000000),
    textBrand: Color(0xFF007DF2),
    textLink: Color(0xFF007DF2),
    textLinkVisited: Color(0xFF4D00F2),
    shadowHeavy: Color(0x80000000),
    semanticSuccess: Color(0xFF16AE13),
    semanticInfoHeavy: Color(0xFF32B9FF),
    semanticInfoSubtle: Color(0xFF0068B2),
    semanticWarningHeavy: Color(0xFFFFAE5C),
    semanticWarningSubtle: Color(0xFFAF4A09),
    semanticSuccessHeavy: Color(0xFF71FF6A),
    semanticSuccessSubtle: Color(0xFF0A770A),
    semanticDangerHeavy: Color(0xFFFF8C8C),
    semanticDangerSubtle: Color(0xFF9A0000),
    semanticNeutral: Color(0xFF737373),
    semanticNeutralHeavy: Color(0xFFCCCCCC),
    neutral200: Color(0x33FFFFFF),
    neutral300: Color(0x4DFFFFFF),
    neutral400: Color(0x66FFFFFF),
    neutral500: Color(0x80FFFFFF),
    neutral600: Color(0x99FFFFFF),
    neutral700: Color(0xB2FFFFFF),
    neutral800: Color(0xCCFFFFFF),
    neutral900: Color(0xE6FFFFFF),
    neutral50Solid: Color(0xFF0D0D0D),
    neutral100Solid: Color(0xFF1A1A1A),
    neutral200Solid: Color(0xFF262626),
    neutral300Solid: Color(0xFF333333),
    neutral400Solid: Color(0xFF4D4D4D),
    neutral500Solid: Color(0xFF737373),
    neutral600Solid: Color(0xFF8C8C8C),
    neutral700Solid: Color(0xFFB2B2B2),
    neutral800Solid: Color(0xFFCCCCCC),
    neutral900Solid: Color(0xFFF2F2F2),
    brandSecondary: Color(0xFF737373),
    brandSecondaryHeavy: Color(0xFFCCCCCC),
    brandSecondarySubtle: Color(0xA6737373),
    brandPrimaryHeavy: Color(0xFF32AFFF),
    brandPrimarySubtle: Color(0xA6007DF2),
    brandWhite: Color(0xFFFFFFFF),
    brandBlack: Color(0xFF000000),
    brandBackground: Color(0xFF0D0D0D),
    backgroundSurvey: Color(0x80000000),
  );

  /// Цвета действующей темы. Расширение не подключено — берётся светлый набор,
  /// чтобы компоненты не падали на голой теме.
  static PersonalizationColors of(BuildContext context) =>
      PersonalizationTheme.of(context).colors;

  PersonalizationColors copyWith({
    Color? brandPrimary,
    Color? neutral50,
    Color? neutral100,
    Color? semanticWarning,
    Color? semanticDanger,
    Color? semanticInfo,
    Color? neutralSubtle,
    Color? backgroundGeneric,
    Color? backgroundCard,
    Color? backgroundFloat,
    Color? backgroundModal,
    Color? backgroundInput,
    Color? backgroundTransparent,
    Color? backgroundInputDisabled,
    Color? buttonPrimary,
    Color? buttonPrimaryFocus,
    Color? buttonSecondary,
    Color? buttonSecondaryOnDark,
    Color? buttonSecondaryFocus,
    Color? buttonPrimaryDisabled,
    Color? buttonSecondaryDisabled,
    Color? buttonGhost,
    Color? lineBrand,
    Color? lineGeneric,
    Color? lineGenericSubtle,
    Color? lineInput,
    Color? lineInputFocus,
    Color? textPrimary,
    Color? textSecondary,
    Color? textHint,
    Color? textDarkPrimary,
    Color? textDarkSecondary,
    Color? textDarkHint,
    Color? textLightPrimary,
    Color? textLightSecondary,
    Color? textLightHint,
    Color? textInvertedPrimary,
    Color? textInvertedSecondary,
    Color? textInvertedHint,
    Color? textBrand,
    Color? textLink,
    Color? textLinkVisited,
    Color? shadowHeavy,
    Color? semanticSuccess,
    Color? semanticInfoHeavy,
    Color? semanticInfoSubtle,
    Color? semanticWarningHeavy,
    Color? semanticWarningSubtle,
    Color? semanticSuccessHeavy,
    Color? semanticSuccessSubtle,
    Color? semanticDangerHeavy,
    Color? semanticDangerSubtle,
    Color? semanticNeutral,
    Color? semanticNeutralHeavy,
    Color? neutral200,
    Color? neutral300,
    Color? neutral400,
    Color? neutral500,
    Color? neutral600,
    Color? neutral700,
    Color? neutral800,
    Color? neutral900,
    Color? neutral50Solid,
    Color? neutral100Solid,
    Color? neutral200Solid,
    Color? neutral300Solid,
    Color? neutral400Solid,
    Color? neutral500Solid,
    Color? neutral600Solid,
    Color? neutral700Solid,
    Color? neutral800Solid,
    Color? neutral900Solid,
    Color? brandSecondary,
    Color? brandSecondaryHeavy,
    Color? brandSecondarySubtle,
    Color? brandPrimaryHeavy,
    Color? brandPrimarySubtle,
    Color? brandWhite,
    Color? brandBlack,
    Color? brandBackground,
    Color? backgroundSurvey,
  }) {
    return PersonalizationColors(
      brandPrimary: brandPrimary ?? this.brandPrimary,
      neutral50: neutral50 ?? this.neutral50,
      neutral100: neutral100 ?? this.neutral100,
      semanticWarning: semanticWarning ?? this.semanticWarning,
      semanticDanger: semanticDanger ?? this.semanticDanger,
      semanticInfo: semanticInfo ?? this.semanticInfo,
      neutralSubtle: neutralSubtle ?? this.neutralSubtle,
      backgroundGeneric: backgroundGeneric ?? this.backgroundGeneric,
      backgroundCard: backgroundCard ?? this.backgroundCard,
      backgroundFloat: backgroundFloat ?? this.backgroundFloat,
      backgroundModal: backgroundModal ?? this.backgroundModal,
      backgroundInput: backgroundInput ?? this.backgroundInput,
      backgroundTransparent:
          backgroundTransparent ?? this.backgroundTransparent,
      backgroundInputDisabled:
          backgroundInputDisabled ?? this.backgroundInputDisabled,
      buttonPrimary: buttonPrimary ?? this.buttonPrimary,
      buttonPrimaryFocus: buttonPrimaryFocus ?? this.buttonPrimaryFocus,
      buttonSecondary: buttonSecondary ?? this.buttonSecondary,
      buttonSecondaryOnDark:
          buttonSecondaryOnDark ?? this.buttonSecondaryOnDark,
      buttonSecondaryFocus: buttonSecondaryFocus ?? this.buttonSecondaryFocus,
      buttonPrimaryDisabled:
          buttonPrimaryDisabled ?? this.buttonPrimaryDisabled,
      buttonSecondaryDisabled:
          buttonSecondaryDisabled ?? this.buttonSecondaryDisabled,
      buttonGhost: buttonGhost ?? this.buttonGhost,
      lineBrand: lineBrand ?? this.lineBrand,
      lineGeneric: lineGeneric ?? this.lineGeneric,
      lineGenericSubtle: lineGenericSubtle ?? this.lineGenericSubtle,
      lineInput: lineInput ?? this.lineInput,
      lineInputFocus: lineInputFocus ?? this.lineInputFocus,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textHint: textHint ?? this.textHint,
      textDarkPrimary: textDarkPrimary ?? this.textDarkPrimary,
      textDarkSecondary: textDarkSecondary ?? this.textDarkSecondary,
      textDarkHint: textDarkHint ?? this.textDarkHint,
      textLightPrimary: textLightPrimary ?? this.textLightPrimary,
      textLightSecondary: textLightSecondary ?? this.textLightSecondary,
      textLightHint: textLightHint ?? this.textLightHint,
      textInvertedPrimary: textInvertedPrimary ?? this.textInvertedPrimary,
      textInvertedSecondary:
          textInvertedSecondary ?? this.textInvertedSecondary,
      textInvertedHint: textInvertedHint ?? this.textInvertedHint,
      textBrand: textBrand ?? this.textBrand,
      textLink: textLink ?? this.textLink,
      textLinkVisited: textLinkVisited ?? this.textLinkVisited,
      shadowHeavy: shadowHeavy ?? this.shadowHeavy,
      semanticSuccess: semanticSuccess ?? _semanticSuccess,
      semanticInfoHeavy: semanticInfoHeavy ?? _semanticInfoHeavy,
      semanticInfoSubtle: semanticInfoSubtle ?? _semanticInfoSubtle,
      semanticWarningHeavy: semanticWarningHeavy ?? _semanticWarningHeavy,
      semanticWarningSubtle: semanticWarningSubtle ?? _semanticWarningSubtle,
      semanticSuccessHeavy: semanticSuccessHeavy ?? _semanticSuccessHeavy,
      semanticSuccessSubtle: semanticSuccessSubtle ?? _semanticSuccessSubtle,
      semanticDangerHeavy: semanticDangerHeavy ?? _semanticDangerHeavy,
      semanticDangerSubtle: semanticDangerSubtle ?? _semanticDangerSubtle,
      semanticNeutral: semanticNeutral ?? _semanticNeutral,
      semanticNeutralHeavy: semanticNeutralHeavy ?? _semanticNeutralHeavy,
      neutral200: neutral200 ?? _neutral200,
      neutral300: neutral300 ?? _neutral300,
      neutral400: neutral400 ?? _neutral400,
      neutral500: neutral500 ?? _neutral500,
      neutral600: neutral600 ?? _neutral600,
      neutral700: neutral700 ?? _neutral700,
      neutral800: neutral800 ?? _neutral800,
      neutral900: neutral900 ?? _neutral900,
      neutral50Solid: neutral50Solid ?? _neutral50Solid,
      neutral100Solid: neutral100Solid ?? _neutral100Solid,
      neutral200Solid: neutral200Solid ?? _neutral200Solid,
      neutral300Solid: neutral300Solid ?? _neutral300Solid,
      neutral400Solid: neutral400Solid ?? _neutral400Solid,
      neutral500Solid: neutral500Solid ?? _neutral500Solid,
      neutral600Solid: neutral600Solid ?? _neutral600Solid,
      neutral700Solid: neutral700Solid ?? _neutral700Solid,
      neutral800Solid: neutral800Solid ?? _neutral800Solid,
      neutral900Solid: neutral900Solid ?? _neutral900Solid,
      brandSecondary: brandSecondary ?? _brandSecondary,
      brandSecondaryHeavy: brandSecondaryHeavy ?? _brandSecondaryHeavy,
      brandSecondarySubtle: brandSecondarySubtle ?? _brandSecondarySubtle,
      brandPrimaryHeavy: brandPrimaryHeavy ?? _brandPrimaryHeavy,
      brandPrimarySubtle: brandPrimarySubtle ?? _brandPrimarySubtle,
      brandWhite: brandWhite ?? _brandWhite,
      brandBlack: brandBlack ?? _brandBlack,
      brandBackground: brandBackground ?? _brandBackground,
      backgroundSurvey: backgroundSurvey ?? _backgroundSurvey,
    );
  }
}
