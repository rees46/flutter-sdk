import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/scheduler.dart';

/// Предзагрузка картинок попапов (DEV-4875, `preload.ts` веба): попап появляется уже с
/// картинками, ждёт их не дольше [popupV3PreloadTimeout], затем показывается как есть;
/// ошибка загрузки показ не держит. Картинки грузятся в кеш картинок Flutter
/// (`NetworkImage` того же адреса — тот же ключ, что у `Image.network` элемента).

/// Дольше показ картинки не ждёт.
const Duration popupV3PreloadTimeout = Duration(seconds: 3);

/// Картинок на попап, остальные грузятся при показе.
const int popupV3PreloadLimit = 20;

/// Ключи документа с картинками: элементы, крестик, слайды карусели (`imageUrl`) и фоны
/// строк (`bgImageUrl`).
const Set<String> _imageKeys = <String>{'imageUrl', 'bgImageUrl'};

/// Картинки документа [design]: http(s) без `{{переменных}}` (их подставляют при
/// показе), без повторов, не больше [popupV3PreloadLimit].
List<String> popupV3ImageUrls(Map<String, Object?> design) {
  final urls = <String>[];
  void visit(Object? value) {
    if (urls.length >= popupV3PreloadLimit) return;
    if (value is Map) {
      for (final MapEntry(:key, :value) in value.entries) {
        if (_imageKeys.contains(key) && value is String) {
          final url = value.trim();
          final uri = Uri.tryParse(url);
          if (uri != null &&
              (uri.scheme == 'https' || uri.scheme == 'http') &&
              !url.contains('{{') &&
              !urls.contains(url) &&
              urls.length < popupV3PreloadLimit) {
            urls.add(url);
          }
        } else {
          visit(value);
        }
      }
    } else if (value is List) {
      for (final item in value) {
        visit(item);
      }
    }
  }

  visit(design);
  return urls;
}

/// Картинка адреса для кеша; тесты подменяют.
@visibleForTesting
ImageProvider<Object> Function(String url) popupV3PreloadImage =
    NetworkImage.new;

/// Загрузки, которые идут, по адресу: повторный вопрос ждёт ту же. Кончилась — адрес
/// уходит отсюда: загруженную держит кеш картинок (вытеснил — загрузим снова), а
/// незагрузившуюся спросим снова при следующем показе.
final Map<String, Future<void>> _loads = <String, Future<void>>{};

/// Загрузить картинки [urls] в кеш картинок; завершается, когда все загружены или не
/// загрузились. Не падает.
Future<void> popupV3LoadImages(List<String> urls) =>
    Future.wait(urls.map(_load)).then((_) {});

Future<void> _load(String url) {
  final known = _loads[url];
  if (known != null) return known;
  final completer = Completer<void>();
  final loading = _loads[url] = completer.future;
  ImageStream? stream;
  ImageStreamListener? listener;
  void done() {
    if (completer.isCompleted) return;
    completer.complete();
    if (identical(_loads[url], loading)) _loads.remove(url);
    // Ответ может прийти сразу, внутри addListener: тогда отписка — после него.
    if (listener != null) stream?.removeListener(listener);
  }

  try {
    final resolved = stream = popupV3PreloadImage(
      url,
    ).resolve(ImageConfiguration.empty);
    final own = ImageStreamListener(
      (_, _) => done(),
      onError: (_, _) => done(),
    );
    resolved.addListener(own);
    listener = own;
    if (completer.isCompleted) resolved.removeListener(own);
  } catch (_) {
    done();
  }
  return loading;
}

/// Загрузка заранее: после кадра, когда приложение свободно (`Priority.idle`), по одной,
/// чтобы не мешать основному контенту.
void popupV3LoadImagesAhead(List<String> urls) {
  if (urls.isEmpty) return;
  SchedulerBinding.instance.scheduleTask<void>(() {
    unawaited(() async {
      for (final url in urls) {
        await _load(url);
      }
    }());
  }, Priority.idle);
}
