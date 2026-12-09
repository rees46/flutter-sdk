import 'popup_v3_values.dart';

/// Обратный отсчёт попапов v3 (элемент `countdown`, DEV-4954; контракт «Обратный
/// отсчет»). Формат и шаблон — как у скрипта сайта (`design_compiler/runtime.rb`).
///
/// Конец отсчёта — только `style.countdownEndsAt` (ISO 8601 UTC от API v3,
/// пересчитывается на каждый ответ); сырое `countdownEndAt` редактора не разбирается.
/// Время — по часам устройства, как на сайте.

/// Форматы: первый — по умолчанию.
const List<String> popupV3CountdownFormats = <String>[
  'dhms',
  'dhm',
  'hms',
  'ms',
];

/// Без конца отсчёта.
const String popupV3CountdownNone = '--:--:--';

final RegExp _placeholder = RegExp(r'\{\{\s*campaign_end\s*\}\}');

/// Настройки отсчёта из `style` элемента.
class PopupV3CountdownConfig {
  const PopupV3CountdownConfig({
    this.endsAt,
    this.format = 'dhms',
    this.showLabels = false,
    this.labels = const <String, String>{},
    this.closeOnEnd = true,
    this.template = '',
  });

  /// Из `style`: формат (неизвестный — `dhms`), подписи, `countdownCloseOnEnd`
  /// (по умолчанию да), шаблон `message`.
  factory PopupV3CountdownConfig.parse(Map<Object?, Object?> style) {
    final raw = cssPresent(style['countdownEndsAt'])?.trim();
    final format = style['countdownFormat'];
    return PopupV3CountdownConfig(
      endsAt: raw == null ? null : DateTime.tryParse(raw),
      format: popupV3CountdownFormats.contains(format)
          ? format as String
          : 'dhms',
      showLabels: cssBool(style['countdownShowLabels']) == true,
      labels: <String, String>{
        'day': cssString(style['countdownLabelDay']),
        'hour': cssString(style['countdownLabelHour']),
        'minute': cssString(style['countdownLabelMinute']),
        'second': cssString(style['countdownLabelSecond']),
      },
      closeOnEnd: cssBool(style['countdownCloseOnEnd']) != false,
      template: cssString(style['message']),
    );
  }

  /// Конец отсчёта; `null` — отсчёта нет.
  final DateTime? endsAt;
  final String format;
  final bool showLabels;

  /// Подписи `day`, `hour`, `minute`, `second`; пустая — только число.
  final Map<String, String> labels;
  final bool closeOnEnd;

  /// Шаблон `message` как есть.
  final String template;

  /// Сколько осталось в [now]; прошедшее — ноль, без конца — `null`.
  Duration? left(DateTime now) {
    final end = endsAt;
    if (end == null) return null;
    final left = end.difference(now);
    return left.isNegative ? Duration.zero : left;
  }

  /// Закрывает ли отсчёт попап в [now]: закрытие по окончании и конец наступил.
  bool closes(DateTime now) {
    final end = endsAt;
    return closeOnEnd && end != null && !now.isBefore(end);
  }
}

String _pad(int value) => value < 10 ? '0$value' : '$value';

/// Оставшееся время [left] по формату [config]: без подписей — части с ведущим нулём
/// через `:` (`02:05:09:03`); с подписями — без нулей, каждая со своей подписью через
/// пробел (`2 дн 5 ч 9 мин 3 с`). Часы в `hms` и минуты в `ms` — в остатке от
/// старшей единицы, как на сайте.
String formatPopupV3Countdown(Duration left, PopupV3CountdownConfig config) {
  final total = left.isNegative ? 0 : left.inSeconds;
  final days = total ~/ 86400;
  final hours = (total % 86400) ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  final seconds = total % 60;
  final parts = switch (config.format) {
    'ms' => <(int, String)>[(minutes, 'minute'), (seconds, 'second')],
    'hms' => <(int, String)>[
      (hours, 'hour'),
      (minutes, 'minute'),
      (seconds, 'second'),
    ],
    'dhm' => <(int, String)>[
      (days, 'day'),
      (hours, 'hour'),
      (minutes, 'minute'),
    ],
    _ => <(int, String)>[
      (days, 'day'),
      (hours, 'hour'),
      (minutes, 'minute'),
      (seconds, 'second'),
    ],
  };
  if (!config.showLabels) {
    return parts.map((part) => _pad(part.$1)).join(':');
  }
  return parts
      .map((part) {
        final label = config.labels[part.$2] ?? '';
        return label.isEmpty ? '${part.$1}' : '${part.$1} $label';
      })
      .join(' ');
}

/// Текст элемента в [now]: шаблон, где `{{campaign_end}}` — оставшееся время (без
/// конца — `--:--:--`), остальные переменные — [applyVariables]. Нет плейсхолдера —
/// время через пробел в конце (если конец есть); пустой шаблон — только время. Шаблон
/// всегда текст.
String popupV3CountdownText(
  PopupV3CountdownConfig config,
  DateTime now,
  String Function(String text) applyVariables,
) {
  final left = config.left(now);
  final remaining = left == null
      ? popupV3CountdownNone
      : formatPopupV3Countdown(left, config);
  final template = config.template.trim().isEmpty
      ? '{{campaign_end}}'
      : config.template;
  final marked = template.replaceAll(_placeholder, '\u0000');
  var text = applyVariables(marked).split('\u0000').join(remaining);
  if (marked == template && left != null) text += ' $remaining';
  return text;
}

/// Отсчёт закончился до показа: в дизайне [design] есть `countdown` с закрытием по
/// окончании, и конец наступил. Такой попап не показывается и `show` не шлёт.
bool popupV3CountdownExpired(Map<String, Object?> design, DateTime now) {
  final elements = design['elements'];
  if (elements is! List) return false;
  for (final element in elements) {
    if (element is! Map || element['type'] != 'countdown') continue;
    final style = element['style'];
    if (style is Map && PopupV3CountdownConfig.parse(style).closes(now)) {
      return true;
    }
  }
  return false;
}
