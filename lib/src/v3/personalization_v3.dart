/// v3: попапы нового конструктора и сторис на API v3 — публичный API, его экспортирует
/// `package:rees46_sdk/rees46_sdk.dart`.
///
/// Прямой импорт этого файла (`package:rees46_sdk/src/v3/personalization_v3.dart`) из
/// прежних версий работает и дальше, но не нужен: всё то же есть в основном импорте.
///
/// v3 спит, пока хост его не включил: движок попапов выключен, пока его не включат через
/// `sdk.popups`, а сторис ходят в старый API, пока не задан хост API v3 —
/// `PersonalizationStories.apiV3Domain` (глобально) или `apiV3Domain` у
/// `PersonalizationStoriesV3` над блоком.
library;

// Попапы нового конструктора (документ design): `sdk.popups` — включение, экраны,
// ручной показ, — и наблюдатель экранов навигатора. Движок и рендер — внутренности.
export '../popups_v3/popups_v3.dart';
export '../ui/popups_v3/personalization_screen_observer.dart';
export '../ui/popups_v3/personalization_banner_group.dart';

// Сторис V2 на API v3: хост (свой и глобальный), «Поделиться», ссылки и опросы.
export '../ui/widgets/personalization_stories.dart'
    show PersonalizationStoriesV3;
export '../stories/stories_response.dart'
    show
        StoryShareV3,
        StorySlideShareV3,
        StoryPollType,
        StoryMiniPollKind,
        StoryPollOption,
        StoryPollBand,
        StoryPollAnswer,
        StoryPollResults,
        StoryPollLabels,
        StoryPollElement,
        StoryHeaderElement,
        StoryTextBlockV3,
        StoryReaction,
        StoryCampaignType,
        StoriesSettings,
        StoriesCloseSwipe,
        StoriesSlowNetworkVideo,
        StoriesViewedOrder,
        StoryElementAnimation,
        StoryAnimationType,
        StorySlideOverlay,
        StoryButtonBorder,
        StoryButtonAction,
        StoryCanvas,
        StoryElementFrame,
        StoryImageElement,
        StoryImageFit,
        StoryWidgetElement,
        StoryWidgetOption,
        StoryWidgetAnswer,
        StoryWidgetResults,
        StoryWidgetReply;
// Игры (DEV-4968): страница игры во весь экран — `PersonalizationGames.open(code)`,
// кнопки «Игра» сторис и попапов. Имена — как у нативных SDK.
export '../games/games.dart'
    show PersonalizationGames, PersonalizationGameSource;
// Опросы слайдов: шов транспорта ответов (тесты, офлайн-демо). Карточка и её логика —
// внутренности просмотра.
export '../ui/widgets/stories_polls_api.dart'
    show StoryPollsTransport, StoryPollReply;
