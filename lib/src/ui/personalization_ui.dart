/// UI-кит дизайн-системы: токены, тема и все собранные на них компоненты.
///
/// Входит в `package:rees46_sdk/rees46_sdk.dart`.
library;

export 'personalization_typography.dart';
export 'personalization_spacing.dart';
export 'personalization_radius.dart';
export 'personalization_elevation.dart';
export 'personalization_opacity.dart';
export 'personalization_icons.dart';
export 'personalization_colors.dart';
export 'personalization_theme.dart';

export 'components/personalization_in_app_popup.dart';
export 'components/personalization_badge.dart';
export 'components/personalization_tag.dart';
export 'components/personalization_checkbox.dart';
export 'components/personalization_checkbox_with_label.dart';
export 'components/personalization_toggle.dart';
export 'components/personalization_radio.dart';
export 'components/personalization_radio_with_label.dart';
export 'components/personalization_radio_group.dart';
export 'components/personalization_loader.dart';
export 'components/personalization_progress_bar.dart';
export 'components/personalization_empty_state.dart';
export 'components/personalization_state.dart';
export 'components/personalization_button.dart';
export 'components/personalization_button_group.dart';
export 'components/personalization_input_field.dart';
export 'components/personalization_code_field.dart';
export 'components/personalization_field_label.dart'
    hide personalizationFieldTextStyle;
export 'components/personalization_field_message.dart';
export 'components/personalization_dropdown.dart';
export 'components/personalization_title.dart';
export 'components/personalization_page_title.dart';
export 'components/personalization_section_title.dart';
export 'components/personalization_message_date.dart';
export 'components/personalization_header.dart';
export 'components/personalization_drawer.dart';
export 'components/personalization_menu_item.dart';
export 'components/personalization_link.dart';
export 'components/personalization_accordion.dart';
export 'components/personalization_list_label.dart';
export 'components/personalization_dots.dart';
export 'components/personalization_count.dart';
export 'components/personalization_rating.dart';
export 'components/personalization_rating_full.dart';
export 'components/personalization_review_stars.dart';
export 'components/personalization_status.dart';
export 'components/personalization_avatar.dart';
export 'components/personalization_search_results_title.dart';
export 'components/personalization_product_image.dart';
export 'components/personalization_pinned_badge.dart';
export 'components/personalization_favorites_badge.dart';
export 'components/personalization_heart_badge.dart';
export 'components/personalization_product_card.dart';
export 'components/personalization_product.dart';
export 'components/personalization_products_list.dart';
export 'components/personalization_products_block.dart';
export 'components/personalization_cart_item.dart';
export 'components/personalization_cart_bar.dart';
export 'components/personalization_order_product.dart';
export 'components/personalization_order_card.dart'
    hide PersonalizationOrderStatusHeader;
export 'components/personalization_order_totals.dart';
export 'components/personalization_profile_card.dart';
export 'components/personalization_message_group.dart';
export 'components/personalization_message.dart';
export 'components/personalization_category_card.dart';
export 'components/personalization_product_gallery.dart';
export 'components/personalization_reviewed_product.dart';
export 'components/personalization_review_photos.dart';
export 'components/personalization_review_photo_viewer.dart'
    hide reviewPhotoViewerRoute;
export 'components/personalization_user_review.dart';
export 'components/personalization_product_review.dart';
export 'components/personalization_rating_summary.dart';
export 'components/personalization_rating_bars.dart';
export 'components/personalization_suggestion_row.dart';
export 'components/personalization_instant_search.dart';
export 'components/personalization_filters.dart';
export 'components/personalization_catalog.dart';
export 'components/personalization_toast.dart';
export 'components/personalization_modal_bar.dart'
    hide PersonalizationModalBarSurface;
export 'components/personalization_alert_bar.dart';
// Кодировщик Code 128 (personalization_code128.dart) не экспортируется — это
// внутренность штрихкода.
export 'components/personalization_barcode.dart';
export 'components/personalization_loyalty_card.dart';
// Сторис V2. Заглушка-переливание (personalization_story_shimmer.dart) не
// экспортируется — это внутренность обложки и превью.
export 'components/personalization_story_cover.dart';
export 'components/personalization_story_preview.dart';
export 'components/personalization_stories_bar.dart';
export 'components/personalization_story_saved_folder.dart';
export 'components/personalization_story_progress.dart';
export 'components/personalization_story_navigation.dart';
export 'components/personalization_story_sound_button.dart';
export 'components/personalization_story_price.dart';
export 'components/personalization_story_timer.dart';
export 'components/personalization_story_text_block.dart';
export 'components/personalization_story_used_products.dart';

// Виджеты с данными SDK: сами резолвят инстанс по shopId, ходят в API и держат состояние.
export 'widgets/search_support.dart' show PersonalizationSearchCategory;
export 'widgets/personalization_instant_search_field.dart';
export 'widgets/personalization_search_results_screen.dart';
export 'widgets/personalization_category_screen.dart';
export 'widgets/personalization_recommender_block.dart';
// Избранное на устройстве и его экран.
export 'widgets/personalization_favorites.dart'
    hide forgetFavoritesOf, favoritesWipesOf, mergeFavoritesUnlessWiped;
export 'widgets/personalization_favorites_screen.dart';
// Экран подписок кабинета.
export 'widgets/personalization_subscriptions_screen.dart';
// Главная кабинета.
export 'widgets/personalization_account_screen.dart';
// Заказы кабинета: модель, список и детали.
export 'widgets/personalization_order.dart'
    hide
        orderQuantityText,
        defaultOrderQuantityText,
        orderItemImage,
        orderCardProducts,
        OrderScreenReporter;
export 'widgets/personalization_orders_screen.dart';
export 'widgets/personalization_order_screen.dart';
// Сообщения кабинета: модели, список групп и лента группы.
export 'widgets/personalization_inbox.dart'
    show
        PersonalizationInboxGroup,
        PersonalizationInboxMessage,
        PersonalizationInboxPage;
export 'widgets/personalization_messages_screen.dart';
export 'widgets/personalization_message_group_screen.dart';
// Отзывы кабинета: модели, список оставленных и форма нового.
export 'widgets/personalization_review.dart'
    show
        PersonalizationReviewItem,
        PersonalizationReviewRecord,
        PersonalizationReviewsPage,
        PersonalizationReviewForm,
        PersonalizationReviewSubmitResult,
        PersonalizationReviewSubmitOk,
        PersonalizationReviewSubmitError;
export 'widgets/personalization_reviews_screen.dart';
export 'widgets/personalization_new_review_screen.dart';
// Вход и регистрация по коду из SMS: источник хоста, модели и экраны. Из общего шага
// кода (personalization_auth_steps.dart) — только контроллер экрана.
export 'widgets/personalization_auth.dart';
export 'widgets/personalization_auth_steps.dart'
    show PersonalizationAuthController;
export 'widgets/personalization_login_screen.dart';
export 'widgets/personalization_registration_screen.dart';
// Персональные данные кабинета: правка профиля, его модель и ответ хоста на сохранение.
export 'widgets/personalization_profile_edit_screen.dart';
// Модели блока сторис живут рядом с остальными ответами SDK. Списком, а не целиком: модели
// опросов и «Поделиться» в той же библиотеке экспортирует `src/v3/personalization_v3.dart`.
export '../stories/stories_response.dart'
    show
        StoriesBlock,
        Story,
        StorySlideType,
        StorySlide,
        StoryElement,
        StoryButtonElement,
        StoryProductElement,
        StoryProductsElement,
        StoryTextBlockElement,
        StoryProduct;
export 'widgets/stories_support.dart' show PersonalizationStoryImageProvider;
// Списком: внутренности просмотра и режим v3 живут в тех же библиотеках.
export 'widgets/personalization_story_viewer.dart'
    show PersonalizationStoryViewer;
export 'widgets/personalization_stories.dart'
    show PersonalizationStories, PersonalizationStoriesController;

// Попапы нового конструктора, сторис на API v3 («Поделиться», ссылки, опросы) —
// `src/v3/personalization_v3.dart`, его экспортирует `rees46_sdk.dart`.
