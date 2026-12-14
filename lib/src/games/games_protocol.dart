/// Протокол игровой страницы и её контейнера (DEV-4889, `v3/src/games/protocol.ts` веба).
///
/// Игра — HTML5-страница на CDN: SDK открывает её во весь экран в WebView, страница
/// сама грузит настройки, стартует попытку и получает приз. Сообщения —
/// `{ "r46_game": 1, "type": "...", "payload": {} }`.
///
/// Игра → приложение: `ready`, `started`, `finished`, `close`, `vibrate`, `share`,
/// `open_link`, `motion_subscribe`. Приложение → игра: `init`, `motion`
/// (`window.r46GameHost.receive(<json>)`).
library;

import 'dart:convert';

/// Версия протокола (`r46_game`).
const int gameProtocol = 1;

/// Путь страницы игры на CDN кластера.
const String gamesPagePath = '/games/index.html';

/// Откуда открыта игра (`source` страницы и событий).
enum PersonalizationGameSource {
  /// Кнопка слайда сторис.
  story,

  /// Кнопка in-app попапа.
  popup,

  /// Вызов приложения (`PersonalizationGames.open`).
  sdk;

  String get wire => name;
}

/// Сообщение игры: тип и `payload` (без него — пустая карта).
typedef GameMessage = ({String type, Map<String, Object?> payload});

/// Сообщение игры из строки моста; не JSON, не тот протокол или нет `type` — `null`.
GameMessage? parseGameMessage(String raw) {
  Object? json;
  try {
    json = jsonDecode(raw);
  } on FormatException {
    return null;
  }
  if (json is! Map || json['r46_game'] != gameProtocol) return null;
  final type = json['type'];
  if (type is! String || type.isEmpty) return null;
  final payload = json['payload'];
  return (
    type: type,
    payload: payload is Map
        ? Map<String, Object?>.from(payload)
        : const <String, Object?>{},
  );
}

/// Сообщение приложения игре.
Map<String, Object?> gameMessage(
  String type, [
  Map<String, Object?>? payload,
]) => <String, Object?>{
  'r46_game': gameProtocol,
  'type': type,
  'payload': ?payload,
};

/// Скрипт, которым сообщение [message] уходит странице.
String gameReceiveScript(Map<String, Object?> message) =>
    'window.r46GameHost && window.r46GameHost.receive(${jsonEncode(message)})';

/// Адрес страницы игры: `https://{cdn}/games/index.html#shop_id=…&did=…&sid=…&code=…`
/// `&api=https://{api}&source=…[&source_id=…]&platform=…&lang=…[&testmode=1]`.
/// Параметры — в хеше: не попадают в логи CDN и не ломают кеш страницы.
Uri gamePageUrl({
  required String cdnHost,
  required String shopId,
  required String did,
  required String sid,
  required String code,
  required String apiHost,
  required PersonalizationGameSource source,
  Object? sourceId,
  required String platform,
  required String lang,
  bool testMode = false,
}) {
  final id = sourceId == null ? '' : '$sourceId';
  final query = <String, String>{
    'shop_id': shopId,
    'did': did,
    'sid': sid,
    'code': code,
    'api': 'https://$apiHost',
    'source': source.wire,
    if (id.isNotEmpty) 'source_id': id,
    'platform': platform,
    'lang': lang,
    if (testMode) 'testmode': '1',
  };
  return Uri(
    scheme: 'https',
    host: cdnHost,
    path: gamesPagePath,
    fragment: <String>[
      for (final MapEntry(:key, :value) in query.entries)
        '${Uri.encodeQueryComponent(key)}=${Uri.encodeQueryComponent(value)}',
    ].join('&'),
  );
}

/// Ссылка `open_link`/`share`: только http(s), иначе `null`.
String? gameSafeLink(Object? value) {
  if (value is! String) return null;
  final uri = Uri.tryParse(value.trim());
  if (uri == null || uri.host.isEmpty) return null;
  final scheme = uri.scheme.toLowerCase();
  return scheme == 'https' || scheme == 'http' ? uri.toString() : null;
}

/// Что контейнер умеет для игры. Механика без возможности показывает запасной вариант
/// (кнопку вместо встряхивания).
typedef GameCapabilities = ({
  bool vibrate,
  bool share,
  bool openLink,
  bool motion,
});

/// Что мост делает с устройством — контейнер подставляет своё, тесты — запись.
abstract interface class GameDevice {
  void vibrate(int ms);

  void share(String text, String? url);

  void openLink(String url);

  /// Начать слать ускорение `motion {x, y, z}` (~30 Гц) через [onMotion].
  void subscribeMotion(void Function(double x, double y, double z) onMotion);
}

/// Мост одной открытой игры: разбирает сообщения страницы, отвечает ей через [send],
/// зовёт устройство и отдаёт события игры в [emit].
class GameBridge {
  GameBridge({
    required this.platform,
    required this.locale,
    required this.capabilities,
    required this.device,
    required this.send,
    required this.emit,
    required this.onClose,
    this.onReady,
  });

  /// `ios` или `android`.
  final String platform;

  /// Язык страницы (`ru` / `en`).
  final String locale;
  final GameCapabilities capabilities;
  final GameDevice device;

  /// Отправить странице сообщение.
  final void Function(Map<String, Object?> message) send;

  /// Событие игры слушателям SDK: тип и параметры сверх `source`/`source_id`.
  final void Function(String type, Map<String, Object?> params) emit;

  /// Игра попросила закрыться.
  final void Function() onClose;

  /// Страница ответила `ready`: своя кнопка закрытия больше не нужна.
  final void Function()? onReady;

  /// Дольше вибрация не длится.
  static const int vibrateMaxMs = 1000;

  bool _motion = false;

  /// Сообщение [raw] из канала страницы.
  void receive(String raw) {
    final message = parseGameMessage(raw);
    if (message == null) return;
    final payload = message.payload;
    switch (message.type) {
      case 'ready':
        onReady?.call();
        send(
          gameMessage('init', <String, Object?>{
            'platform': platform,
            'capabilities': <String, Object?>{
              'vibrate': capabilities.vibrate,
              'share': capabilities.share,
              'open_link': capabilities.openLink,
              'motion': capabilities.motion,
            },
            'locale': locale,
          }),
        );
      case 'started':
        emit('game_start', <String, Object?>{
          'session_id': payload['session_id'],
        });
      case 'finished':
        emit('game_finish', <String, Object?>{
          'session_id': payload['session_id'],
          'won': payload['won'],
          'outcome': payload['outcome'],
          'value': payload['value'],
          'score': payload['score'],
        });
      case 'close':
        onClose();
      case 'vibrate':
        if (!capabilities.vibrate) return;
        final raw = payload['ms'];
        final value = raw is num ? raw : num.tryParse('${raw ?? ''}') ?? 0;
        // Как `Number(ms) || 0` у веба: NaN — 0, бесконечность — предел.
        final ms = value.isNaN ? 0 : value.clamp(0, vibrateMaxMs).round();
        if (ms > 0) device.vibrate(ms);
      case 'share':
        if (!capabilities.share) return;
        final text = payload['text'] is String ? payload['text'] as String : '';
        final url = gameSafeLink(payload['url']);
        if (text.trim().isEmpty && url == null) return;
        device.share(text, url);
      case 'open_link':
        final url = gameSafeLink(payload['url']);
        if (url != null) device.openLink(url);
      case 'motion_subscribe':
        if (!capabilities.motion || _motion) return;
        _motion = true;
        device.subscribeMotion(
          (x, y, z) => send(
            gameMessage('motion', <String, Object?>{'x': x, 'y': y, 'z': z}),
          ),
        );
    }
  }
}
