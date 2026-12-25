import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../components/personalization_status.dart';
import '../components/personalization_user_review.dart';

/// Товар, который ждёт отзыва: одна страница формы [PersonalizationNewReviewScreen].
@immutable
class PersonalizationReviewItem {
  const PersonalizationReviewItem({
    required this.id,
    required this.name,
    this.brand,
    this.imageUrl,
    this.image,
  });

  /// Id для хоста и черновиков формы. Хост составляет его сам: один товар в двух заказах
  /// — два отзыва, поэтому, например, «заказ + товар».
  final String id;

  final String name;

  /// Бренд; `null` — без него.
  final String? brand;

  /// Картинка товара по адресу; `null` или пустая строка — заглушка.
  final String? imageUrl;

  /// Своя картинка вместо [imageUrl]: ассет, файл, картинка из кэша хоста.
  final ImageProvider? image;
}

/// Оставленный отзыв в списке [PersonalizationReviewsScreen]. Все строки — от хоста, уже
/// отформатированные.
@immutable
class PersonalizationReviewRecord {
  const PersonalizationReviewRecord({
    required this.id,
    required this.name,
    this.brand,
    this.imageUrl,
    this.image,
    required this.rating,
    this.date,
    this.time,
    this.recommendation,
    this.sections = const <PersonalizationReviewSection>[],
    this.photos = const <ImageProvider>[],
    this.statusText,
    this.status = PersonalizationStatusView.info,
  });

  /// Id отзыва: по нему список убирает повторы и сличает страницу 1.
  final String id;

  /// Товар: название, бренд, картинка по адресу или своя ([image] вместо [imageUrl]).
  final String name;
  final String? brand;
  final String? imageUrl;
  final ImageProvider? image;

  /// Оценка 0…5.
  final double rating;

  /// Когда оставлен: «19 September 2025» и «10:35»; `null` — без них.
  final String? date;
  final String? time;

  /// «I recommend this product»; `null` — без строки.
  final String? recommendation;

  /// Достоинства, недостатки, комментарий.
  final List<PersonalizationReviewSection> sections;

  final List<ImageProvider> photos;

  /// Статус модерации («On moderation») и цвет его точки; `null` — без статуса.
  final String? statusText;
  final PersonalizationStatusView status;
}

/// Страница списка отзывов.
@immutable
class PersonalizationReviewsPage {
  const PersonalizationReviewsPage({
    required this.reviews,
    this.hasMore = false,
    this.total,
    this.waitingCount = 0,
  });

  /// Отзывы в порядке списка, обычно новые первыми.
  final List<PersonalizationReviewRecord> reviews;

  /// Есть следующая страница.
  final bool hasMore;

  /// Сколько отзывов всего — для «Showed 10 from 55»; `null` — без этой строки.
  final int? total;

  /// Сколько товаров ждут отзыва. Экран берёт его со страницы 1.
  final int waitingCount;
}

/// Заполненная форма [PersonalizationNewReviewScreen] — то, что уходит хосту.
@immutable
class PersonalizationReviewForm {
  const PersonalizationReviewForm({
    required this.rating,
    this.recommended,
    this.advantages = '',
    this.disadvantages = '',
    this.comment = '',
    this.photos = const <ImageProvider>[],
  });

  /// Оценка 1…5.
  final int rating;

  /// Рекомендует ли товар; `null` — не выбрано.
  final bool? recommended;

  /// Тексты без пробелов по краям; пустая строка — поле пустое.
  final String advantages;
  final String disadvantages;
  final String comment;

  /// Фото из [PersonalizationNewReviewScreen.onAddPhotos], те же объекты, что отдал хост.
  final List<ImageProvider> photos;

  @override
  bool operator ==(Object other) =>
      other is PersonalizationReviewForm &&
      other.rating == rating &&
      other.recommended == recommended &&
      other.advantages == advantages &&
      other.disadvantages == disadvantages &&
      other.comment == comment &&
      listEquals(other.photos, photos);

  @override
  int get hashCode => Object.hash(
    rating,
    recommended,
    advantages,
    disadvantages,
    comment,
    Object.hashAll(photos),
  );
}

/// Ответ хоста на отправку отзыва ([PersonalizationNewReviewScreen.submit]): [ok] или
/// [PersonalizationReviewSubmitResult.error].
///
/// ```dart
/// switch (result) {
///   PersonalizationReviewSubmitOk() => …,
///   PersonalizationReviewSubmitError(:final message) => …,
/// }
/// ```
sealed class PersonalizationReviewSubmitResult {
  const PersonalizationReviewSubmitResult();

  /// Отправлен.
  static const PersonalizationReviewSubmitResult ok =
      PersonalizationReviewSubmitOk();

  /// Не вышло; [message] — что сказать покупателю, `null` — текст экрана по умолчанию.
  const factory PersonalizationReviewSubmitResult.error([String? message]) =
      PersonalizationReviewSubmitError;
}

/// [PersonalizationReviewSubmitResult.ok].
final class PersonalizationReviewSubmitOk
    extends PersonalizationReviewSubmitResult {
  const PersonalizationReviewSubmitOk();

  @override
  String toString() => 'PersonalizationReviewSubmitResult.ok';
}

/// [PersonalizationReviewSubmitResult.error].
final class PersonalizationReviewSubmitError
    extends PersonalizationReviewSubmitResult
    implements Exception {
  const PersonalizationReviewSubmitError([this.message]);

  /// Что сказать покупателю; `null` — текст экрана по умолчанию.
  final String? message;

  @override
  bool operator ==(Object other) =>
      other is PersonalizationReviewSubmitError && other.message == message;

  @override
  int get hashCode => Object.hash(PersonalizationReviewSubmitError, message);

  @override
  String toString() => message == null
      ? 'PersonalizationReviewSubmitResult.error'
      : 'PersonalizationReviewSubmitResult.error($message)';
}

/// Картинка товара: своя, иначе по адресу; нет ни той, ни другой — `null`.
ImageProvider? reviewImage(ImageProvider? image, String? imageUrl) {
  if (image != null) return image;
  final url = imageUrl ?? '';
  return url.isEmpty ? null : NetworkImage(url);
}

/// Отзывы [a] и [b] — те же и в том же порядке: и id, и всё содержимое.
bool sameReviews(
  List<PersonalizationReviewRecord> a,
  List<PersonalizationReviewRecord> b,
) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (!_sameReview(a[i], b[i])) return false;
  }
  return true;
}

bool _sameReview(PersonalizationReviewRecord a, PersonalizationReviewRecord b) {
  if (identical(a, b)) return true;
  if (a.id != b.id ||
      a.name != b.name ||
      a.brand != b.brand ||
      a.imageUrl != b.imageUrl ||
      a.image != b.image ||
      a.rating != b.rating ||
      a.date != b.date ||
      a.time != b.time ||
      a.recommendation != b.recommendation ||
      a.statusText != b.statusText ||
      a.status != b.status ||
      a.sections.length != b.sections.length) {
    return false;
  }
  for (var i = 0; i < a.sections.length; i++) {
    if (a.sections[i].title != b.sections[i].title ||
        a.sections[i].text != b.sections[i].text) {
      return false;
    }
  }
  return listEquals(a.photos, b.photos);
}
