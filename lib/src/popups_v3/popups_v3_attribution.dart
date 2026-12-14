import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Атрибуция заказов попапам (DEV-4945): источник `recommended_by=popup`,
/// `recommended_code=<id попапа>`, как у прочих витринных инструментов.
///
/// Тап по ссылке попапа запоминает источник магазина на 48 ч, как `tracking.setSource`:
/// его берут следующие `view` / `cart` товара без своего источника, пока он не истёк и
/// не заменён другим `setSource`. Нативные SDK тип `popup` не знают, поэтому источник
/// хранит Dart (SharedPreferences магазина), а события с ним идут сырой записью нативной
/// очереди. В адрес, который получает приложение, добавляются те же метки.
abstract final class PopupsV3Attribution {
  /// `recommended_by` попапов.
  static const String recommender = 'popup';

  /// Сколько живёт источник.
  static const Duration window = Duration(hours: 48);

  /// Часы; тесты подменяют.
  static DateTime Function() now = DateTime.now;

  static final Map<String, ({String code, DateTime expires})?> _sources =
      <String, ({String code, DateTime expires})?>{};
  static final Map<String, Future<void>> _loads = <String, Future<void>>{};

  static String _key(String shop) =>
      'personalization.popupsV3.${shop.isEmpty ? 'default' : shop}.source';

  /// Прочитать сохранённый источник магазина [shop] (один раз).
  static Future<void> load(String shop) =>
      _loads[shop] ??= _read(shop).catchError((Object _) {});

  static Future<void> _read(String shop) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString(_key(shop));
      if (raw == null || _sources.containsKey(shop)) return;
      final json = jsonDecode(raw);
      if (json is! Map) return;
      final code = json['code'];
      final expires = json['expires'];
      if (code is String && code.isNotEmpty && expires is int) {
        _sources[shop] = (
          code: code,
          expires: DateTime.fromMillisecondsSinceEpoch(expires),
        );
      }
    } catch (_) {
      // Нет хранилища (тесты, редкий сбой платформы) — источник живёт в памяти.
    } finally {
      _sources.putIfAbsent(shop, () => null);
    }
  }

  /// Источник прочитан: код попапа или `null`; ещё не прочитан — [loaded] `false`.
  static ({bool loaded, String? code}) known(String shop) {
    if (!_sources.containsKey(shop)) return (loaded: false, code: null);
    final source = _sources[shop];
    if (source == null || !now().isBefore(source.expires)) {
      return (loaded: true, code: null);
    }
    return (loaded: true, code: source.code);
  }

  /// Код попапа текущего источника магазина [shop]; нет или истёк — `null`.
  static Future<String?> current(String shop) async {
    if (!_sources.containsKey(shop)) await load(shop);
    return known(shop).code;
  }

  /// Запомнить попап [code] источником магазина [shop] на [window].
  static void remember(String shop, String code) {
    final expires = now().add(window);
    _sources[shop] = (code: code, expires: expires);
    _write(shop, <String, Object>{
      'code': code,
      'expires': expires.millisecondsSinceEpoch,
    });
  }

  /// Забыть источник попапа: приложение поставило свой ([setSource]).
  static void forget(String shop) {
    if (_sources.containsKey(shop) && _sources[shop] == null) return;
    _sources[shop] = null;
    _write(shop, null);
  }

  static void _write(String shop, Map<String, Object>? value) {
    () async {
      try {
        final preferences = await SharedPreferences.getInstance();
        if (value == null) {
          await preferences.remove(_key(shop));
        } else {
          await preferences.setString(_key(shop), jsonEncode(value));
        }
      } catch (_) {
        // Нет хранилища — источник живёт в памяти.
      }
    }();
  }

  /// Схемы без страницы с параметрами: письмо, звонок, SMS.
  static const Set<String> _unmarked = <String>{
    'mailto',
    'tel',
    'sms',
    'facetime',
    'facetime-audio',
    'javascript',
    'data',
  };

  /// Адрес [url] с метками попапа [popupId]: `recommended_by=popup&recommended_code=<id>`
  /// в конце запроса, хеш остаётся последним. Без схемы, письмо, звонок, адрес с
  /// `{{переменной}}` и адрес со своим `recommended_by` — как есть.
  static String mark(String url, int popupId) {
    if (url.contains('{{')) return url;
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) return url;
    if (_unmarked.contains(uri.scheme.toLowerCase())) return url;
    if (uri.queryParametersAll.containsKey('recommended_by')) return url;
    final hash = url.indexOf('#');
    final head = hash < 0 ? url : url.substring(0, hash);
    final tail = hash < 0 ? '' : url.substring(hash);
    final separator = !head.contains('?')
        ? '?'
        : (head.endsWith('?') || head.endsWith('&') ? '' : '&');
    return '$head${separator}recommended_by=$recommender'
        '&recommended_code=$popupId$tail';
  }

  /// Тестам: забыть источники.
  @visibleForTesting
  static void reset() {
    _sources.clear();
    _loads.clear();
    now = DateTime.now;
  }
}
