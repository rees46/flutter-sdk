/// Разбор значений документа попапа v3: числа, флаги и строки приходят как попало —
/// числом, строкой, `null`. Правила — как у компилятора дизайна на сервере
/// (`Context#num`, `presence`), чтобы приложение и сайт рисовали одно и то же.
library;

import '../json_number.dart';

final RegExp _leadingNumber = RegExp(r'^[+-]?(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?');

/// Число [value] или [fallback]: число, строка с числом в начале (`"12"`, `" 7 "`,
/// `"12px"` → 12, как `parseFloat`). Пусто, `null`, булево, бесконечность (`"1e400"`) и
/// прочее — [fallback]: из числа дальше делают целые и сроки.
double cssNum(Object? value, double fallback) {
  if (value is num) return value.isFinite ? value.toDouble() : fallback;
  if (value is String) {
    final match = _leadingNumber.firstMatch(value.trim());
    if (match == null) return fallback;
    final number = double.tryParse(match.group(0)!);
    return number != null && number.isFinite ? number : fallback;
  }
  return fallback;
}

/// Срок из ленты или документа не длиннее: огромное число секунд (`1e300`) в [Duration]
/// переполнилось бы в отрицательный срок.
const Duration popupV3LongestTime = Duration(days: 36500);

/// [seconds] секунд сроком с точностью до миллисекунды: не больше нуля — ноль, больше
/// [popupV3LongestTime] — он.
Duration cssSeconds(double seconds) {
  if (!(seconds > 0)) return Duration.zero;
  final longest = popupV3LongestTime.inMilliseconds / 1000;
  return Duration(
    milliseconds: ((seconds < longest ? seconds : longest) * 1000).round(),
  );
}

/// Флаг: `true`/`"true"`/`1` и `false`/`"false"`/`0`; иначе `null`.
bool? cssBool(Object? value) => toBoolOrNull(value);

/// Строка с содержимым (не пустая и не из одних пробелов) — как `presence` в Ruby;
/// число — строкой. Иначе `null`.
String? cssPresent(Object? value) {
  final text = value is String
      ? value
      : value is num
      ? (value == value.roundToDouble() ? '${value.toInt()}' : '$value')
      : null;
  if (text == null || text.trim().isEmpty) return null;
  return text;
}

/// Строка как есть (`to_s`): строка, число строкой, иначе пустая.
String cssString(Object? value) =>
    value is String ? value : (cssPresent(value) ?? '');

/// Одно из [allowed] или `null`.
String? cssEnum(Object? value, List<String> allowed) =>
    value is String && allowed.contains(value) ? value : null;
