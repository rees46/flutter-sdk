/// Пути к иконкам дизайн-системы внутри пакета.
///
/// Источник: Figma Mobile SDK UI Kit (SSwS49L1fG1psWA7xbakV6),
/// страница Icons, секция 157:5185.
///
/// Ассеты в формате SVG: Flutter не рисует его без сторонней библиотеки,
/// поэтому пакет отдаёт только пути, а отрисовка остаётся за потребителем
/// (например flutter_svg). Зависимостей это не добавляет.
abstract final class PersonalizationIcons {
  /// Кнопки плеера сторис «Сохранить» и папка «Сохранённые»: закладка контуром /
  /// залитая (сохранено) — значки веба (viewBox 24).
  static const String bookmark =
      'packages/rees46_sdk/assets/icons/bookmark.svg';
  static const String bookmarkFill =
      'packages/rees46_sdk/assets/icons/bookmark-fill.svg';

  /// Кнопка плеера сторис «Нравится»: сердце контуром / залитое (стоит лайк).
  static const String heart = 'packages/rees46_sdk/assets/icons/heart.svg';
  static const String heartFill =
      'packages/rees46_sdk/assets/icons/heart-fill.svg';

  /// Кнопка плеера сторис «Не нравится»: палец вниз контуром / залитый.
  static const String thumbDown =
      'packages/rees46_sdk/assets/icons/thumb-down.svg';
  static const String thumbDownFill =
      'packages/rees46_sdk/assets/icons/thumb-down-fill.svg';
  static const String angleDown =
      'packages/rees46_sdk/assets/icons/angle-down.svg';
  static const String angleLargeRight =
      'packages/rees46_sdk/assets/icons/angle-large-right.svg';
  static const String angleUp = 'packages/rees46_sdk/assets/icons/angle-up.svg';
  static const String arrowLeft =
      'packages/rees46_sdk/assets/icons/arrow-left.svg';
  static const String arrowRotateCw =
      'packages/rees46_sdk/assets/icons/arrow-rotate-cw.svg';
  static const String arrowsUpDown =
      'packages/rees46_sdk/assets/icons/arrows-up-down.svg';
  static const String checkRosetteFill =
      'packages/rees46_sdk/assets/icons/check-rosette-fill.svg';
  static const String copy = 'packages/rees46_sdk/assets/icons/copy.svg';
  static const String crossLarge =
      'packages/rees46_sdk/assets/icons/cross-large.svg';
  static const String cross = 'packages/rees46_sdk/assets/icons/cross.svg';
  static const String equalizerHorizontal =
      'packages/rees46_sdk/assets/icons/equalizer-horizontal.svg';
  static const String grid2x2Fill =
      'packages/rees46_sdk/assets/icons/grid-2x2-fill.svg';
  static const String grid2x2 = 'packages/rees46_sdk/assets/icons/grid-2x2.svg';
  static const String listFill =
      'packages/rees46_sdk/assets/icons/list-fill.svg';
  static const String list = 'packages/rees46_sdk/assets/icons/list.svg';
  static const String magnifier =
      'packages/rees46_sdk/assets/icons/magnifier.svg';
  static const String rosette = 'packages/rees46_sdk/assets/icons/rosette.svg';

  /// «Поделиться» в шапке просмотра сторис — значок из веба (viewBox 24), вписан в 32
  /// так же, как глиф крестика: 18 по ширине.
  static const String share = 'packages/rees46_sdk/assets/icons/share.svg';
  static const String spacingMd =
      'packages/rees46_sdk/assets/icons/spacing-md.svg';

  /// Звук видео-слайда сторис: включён / выключен. Страница Stories (1:32).
  static const String speaker = 'packages/rees46_sdk/assets/icons/speaker.svg';
  static const String speakerOff =
      'packages/rees46_sdk/assets/icons/speaker-off.svg';
  static const String starFill =
      'packages/rees46_sdk/assets/icons/star-fill.svg';

  static const List<String> all = <String>[
    angleDown,
    angleLargeRight,
    angleUp,
    arrowLeft,
    arrowRotateCw,
    arrowsUpDown,
    bookmark,
    bookmarkFill,
    checkRosetteFill,
    copy,
    crossLarge,
    cross,
    equalizerHorizontal,
    grid2x2Fill,
    grid2x2,
    heart,
    heartFill,
    listFill,
    list,
    magnifier,
    rosette,
    share,
    spacingMd,
    speaker,
    speakerOff,
    starFill,
    thumbDown,
    thumbDownFill,
  ];
}
