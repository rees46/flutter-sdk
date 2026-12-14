import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/sdk_logs.dart';

/// Откуда событие SDK ([SdkEvent.source]).
enum SdkEventSource {
  /// Сторис: плеер, лента, опросы слайдов.
  stories('stories'),

  /// Попапы (инапы) нового конструктора.
  popup('popup'),

  /// Игры: `game_open`, `game_start`, `game_finish`, `game_close`.
  game('game');

  const SdkEventSource(this.wire);

  /// Значение поля `source`.
  final String wire;
}

/// Событие сторис, попапа или игры для внешней аналитики (например, AppMetrica) — тот же
/// формат и те же имена типов, что у веб-SDK и остальных мобильных SDK:
///
/// ```json
/// {"source": "stories", "type": "slide_view", "block_id": "a1b2c3",
///  "campaign_id": 5, "slide_id": 101, "params": {}}
/// ```
///
/// Неизменяемо: [params] и массивы в них только для чтения, [toJson] отдаёт новую копию.
@immutable
class SdkEvent {
  const SdkEvent._({
    required this.source,
    required this.type,
    required this.blockId,
    required this.campaignId,
    required this.slideId,
    required this.params,
  });

  /// Откуда событие.
  final SdkEventSource source;

  /// Тип: у сторис — `campaign_open`, `slide_view`, `slide_time`, `campaign_complete`,
  /// `close`, `click`, `like`, `dislike`, `unlike`, `favorite`, `unfavorite`, `share`,
  /// `shared_open`, `link_open`, `widget_answer`; у попапов — `show`, `click`, `close`,
  /// `submit`, `subscribe`, `prize`; у игр — `game_open`, `game_start`, `game_finish`,
  /// `game_close`.
  final String type;

  /// Код блока сторис; у попапов и игр — `null`.
  final String? blockId;

  /// Кампания сторис, id попапа или код игры: число, если id числовой, иначе строка.
  final Object? campaignId;

  /// Слайд кампании: число, если id числовой, иначе строка (`39_0` у товарных
  /// кампаний и кампаний-ссылок); у попапов и игр — `null`.
  final Object? slideId;

  /// Параметры события, без пустых значений.
  ///
  /// Сторис: `slide_time` — `duration` (мс) и `progress` (процент просмотра слайда,
  /// 0–100); `click` — `url` и `product_id`; `link_open` (тап на кампанию-ссылку) —
  /// `url`. `widget_answer` — двух видов:
  /// - опросы слайда (`mini_poll`, `nps`, `csat`, `ces`): `widget_type`, `widget_code`,
  ///   `option_ids` / `text` / `rate` / `comment`;
  /// - интерактивные виджеты слайда API v3 (`vote`, …): `widget_type`, `widget_id`,
  ///   `option_ids` / `value` / `text`, `score`.
  ///
  /// `text` и `comment` — свободный ввод посетителя, в нём могут быть персональные данные.
  ///
  /// Попапы: `subscribe` — `channel`.
  ///
  /// Игры: у всех — `source` (`story`, `popup`, `sdk`) и `source_id` (кампания сторис
  /// или id попапа); `game_start` — `session_id`; `game_finish` — `session_id`, `won`,
  /// `outcome`, `value`, `score`.
  final Map<String, Object> params;

  /// Событие картой с ключами JSON: `source`, `type`, `block_id`, `campaign_id`,
  /// `slide_id`, `params`. Каждый вызов — новая изменяемая копия.
  Map<String, Object?> toJson() => <String, Object?>{
    'source': source.wire,
    'type': type,
    'block_id': blockId,
    'campaign_id': campaignId,
    'slide_id': slideId,
    'params': <String, Object?>{
      for (final MapEntry(:key, :value) in params.entries)
        key: _mutableCopy(value),
    },
  };

  @override
  String toString() => 'SdkEvent(${toJson()})';
}

/// Слушатель событий SDK.
typedef SdkEventListener = void Function(SdkEvent event);

/// Подписки на события SDK: `REES46.addEventListener` и `REES46.events`.
///
/// Глобальны для процесса: подписаться можно до инициализации SDK, и события приходят
/// без неё и без согласия, если плеер сторис или попап уже показываются. Слушатель
/// вызывается синхронно, в главном изоляте; его исключение уходит в лог SDK и не мешает
/// ни SDK, ни остальным слушателям.
abstract final class SdkEvents {
  static final List<({SdkEventListener listener, SdkEventSource? source})>
  _listeners = <({SdkEventListener listener, SdkEventSource? source})>[];

  static final StreamController<SdkEvent> _stream =
      StreamController<SdkEvent>.broadcast();

  /// Подписать [listener] на события источника [source] (`null` — всех). Тот же
  /// слушатель на тот же источник второй раз не добавляется. Возвращает отписку.
  static VoidCallback add(SdkEventListener listener, {SdkEventSource? source}) {
    final exists = _listeners.any(
      (entry) => entry.listener == listener && entry.source == source,
    );
    if (!exists) _listeners.add((listener: listener, source: source));
    return () => remove(listener, source: source);
  }

  /// Отписать [listener] от источника [source] (`null` — подписку на все источники).
  static void remove(SdkEventListener listener, {SdkEventSource? source}) =>
      _listeners.removeWhere(
        (entry) => entry.listener == listener && entry.source == source,
      );

  /// Поток событий источника [source] (`null` — всех): broadcast, события приходят
  /// асинхронно; отписка — `cancel` подписки.
  static Stream<SdkEvent> stream([SdkEventSource? source]) => source == null
      ? _stream.stream
      : _stream.stream.where((event) => event.source == source);

  /// Отдать событие слушателям и потоку.
  static void emit(SdkEvent event) {
    for (final entry in List.of(_listeners)) {
      if (entry.source != null && entry.source != event.source) continue;
      try {
        entry.listener(event);
      } catch (error, stack) {
        debugPrint('REES46: SDK event listener failed — $error\n$stack');
        SdkLogs.log(
          LogLevel.error,
          'sdk_events',
          'listener of ${event.source.wire}/${event.type} failed: $error',
        );
      }
    }
    if (_stream.hasListener) _stream.add(event);
  }

  /// Снять все подписки-колбэки (тесты).
  @visibleForTesting
  static void debugReset() => _listeners.clear();
}

/// Событие SDK по правилам веба (`emitSdkEvent`): пустые `block_id` и id — `null`,
/// числовые id — числом, из [params] выпадают `null` и пустые строки, массивы и карты
/// копируются только для чтения.
SdkEvent sdkEvent({
  required SdkEventSource source,
  required String type,
  String? blockId,
  Object? campaignId,
  Object? slideId,
  Map<String, Object?> params = const <String, Object?>{},
}) => SdkEvent._(
  source: source,
  type: type,
  blockId: blockId == null || blockId.isEmpty ? null : blockId,
  campaignId: sdkEventId(campaignId),
  slideId: sdkEventId(slideId),
  params: Map<String, Object>.unmodifiable(<String, Object>{
    for (final MapEntry(:key, :value) in params.entries)
      if (value != null && value != '') key: _frozen(value),
  }),
);

/// Создать событие ([sdkEvent]) и отдать его подписчикам.
void emitSdkEvent({
  required SdkEventSource source,
  required String type,
  String? blockId,
  Object? campaignId,
  Object? slideId,
  Map<String, Object?> params = const <String, Object?>{},
}) => SdkEvents.emit(
  sdkEvent(
    source: source,
    type: type,
    blockId: blockId,
    campaignId: campaignId,
    slideId: slideId,
    params: params,
  ),
);

/// Публичные типы внутренних событий сторис, остальные — под своими именами.
const Map<String, String> _storiesTypes = <String, String>{
  'preview_click': 'campaign_open',
  'view': 'slide_view',
  'view_time': 'slide_time',
  'complete': 'campaign_complete',
};

/// Публичный тип события сторис по внутреннему событию API ([event] — `view`,
/// `preview_click`, `like`…).
String storiesEventType(String event) => _storiesTypes[event] ?? event;

/// Id события: пусто — `null`, строка из цифр — число, остальное как есть.
Object? sdkEventId(Object? value) {
  if (value == null || value == '') return null;
  if (value is String && RegExp(r'^\d+$').hasMatch(value)) {
    return int.tryParse(value) ?? value;
  }
  return value;
}

Object _frozen(Object value) => switch (value) {
  final List<Object?> list => List<Object?>.unmodifiable(
    list.map((item) => item == null ? null : _frozen(item)),
  ),
  final Map<Object?, Object?> map => Map<Object?, Object?>.unmodifiable(
    map.map((key, item) => MapEntry(key, item == null ? null : _frozen(item))),
  ),
  _ => value,
};

Object? _mutableCopy(Object? value) => switch (value) {
  final List<Object?> list => list.map(_mutableCopy).toList(),
  final Map<Object?, Object?> map => <Object?, Object?>{
    for (final MapEntry(:key, :value) in map.entries) key: _mutableCopy(value),
  },
  _ => value,
};
