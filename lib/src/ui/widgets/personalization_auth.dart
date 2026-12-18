import 'package:flutter/foundation.dart';

/// Зачем хосту отправить или проверить код: вход ([login]) или регистрация
/// ([registration]).
enum PersonalizationAuthPurpose { login, registration }

/// Ответ источника хоста ([PersonalizationAuthSource]) экранам входа и регистрации:
/// [ok], [wrongCode] (только у проверки кода) или [PersonalizationAuthResult.error].
///
/// ```dart
/// switch (result) {
///   PersonalizationAuthOk() => …,
///   PersonalizationAuthWrongCode() => …,
///   PersonalizationAuthError(:final message) => …,
/// }
/// ```
sealed class PersonalizationAuthResult {
  const PersonalizationAuthResult();

  /// Код отправлен или код верный.
  static const PersonalizationAuthResult ok = PersonalizationAuthOk();

  /// Код неверный: экран показывает ошибку поля кода. В ответ на отправку кода —
  /// ошибка без сообщения.
  static const PersonalizationAuthResult wrongCode =
      PersonalizationAuthWrongCode();

  /// Не вышло; [message] — что сказать покупателю, `null` — текст экрана по умолчанию.
  const factory PersonalizationAuthResult.error([String? message]) =
      PersonalizationAuthError;
}

/// [PersonalizationAuthResult.ok].
final class PersonalizationAuthOk extends PersonalizationAuthResult {
  const PersonalizationAuthOk();

  @override
  String toString() => 'PersonalizationAuthResult.ok';
}

/// [PersonalizationAuthResult.wrongCode].
final class PersonalizationAuthWrongCode extends PersonalizationAuthResult {
  const PersonalizationAuthWrongCode();

  @override
  String toString() => 'PersonalizationAuthResult.wrongCode';
}

/// [PersonalizationAuthResult.error]. Его же экран отдаёт в `onError`, когда хост
/// ответил ошибкой, а не бросил исключение.
final class PersonalizationAuthError extends PersonalizationAuthResult
    implements Exception {
  const PersonalizationAuthError([this.message]);

  /// Что сказать покупателю; `null` — текст экрана по умолчанию.
  final String? message;

  @override
  bool operator ==(Object other) =>
      other is PersonalizationAuthError && other.message == message;

  @override
  int get hashCode => Object.hash(PersonalizationAuthError, message);

  @override
  String toString() => message == null
      ? 'PersonalizationAuthResult.error'
      : 'PersonalizationAuthResult.error($message)';
}

/// Анкета регистрации ([PersonalizationRegistrationScreen]): что ввёл покупатель.
@immutable
class PersonalizationRegistrationForm {
  const PersonalizationRegistrationForm({
    required this.name,
    required this.phone,
    this.email,
    this.newsletter = false,
  });

  /// Имя, без пробелов по краям.
  final String name;

  /// Телефон, как его ввёл покупатель, без пробелов по краям: на него ушёл код.
  final String phone;

  /// Почта без пробелов по краям; `null` — не введена.
  final String? email;

  /// Покупатель согласился получать новости и предложения.
  final bool newsletter;

  @override
  bool operator ==(Object other) =>
      other is PersonalizationRegistrationForm &&
      other.name == name &&
      other.phone == phone &&
      other.email == email &&
      other.newsletter == newsletter;

  @override
  int get hashCode => Object.hash(name, phone, email, newsletter);

  @override
  String toString() =>
      'PersonalizationRegistrationForm(name: $name, phone: $phone, '
      'email: $email, newsletter: $newsletter)';
}

/// Источник кодов входа и регистрации — хост. Общий для
/// [PersonalizationLoginScreen] и [PersonalizationRegistrationScreen].
///
/// Коды по SMS у REES46 есть только в программе лояльности (`POST /loyalty/otp/send`,
/// `GET /loyalty/otp/check`), и оба метода требуют секрет магазина, а кит секрета не
/// держит и сам в REES46 не ходит. Поэтому коды шлёт и проверяет хост — своим
/// бэкендом, — а экраны только собирают телефон, анкету и код.
///
/// Обе функции асинхронные. Исключение или неудачный `Future` — как
/// [PersonalizationAuthResult.error] без сообщения; само исключение экран отдаёт в свой
/// `onError`. Ответ, пришедший после ухода с экрана или с шага, экран не показывает.
@immutable
class PersonalizationAuthSource {
  const PersonalizationAuthSource({
    required this.sendCode,
    required this.checkCode,
  });

  /// Отправить код на [phone] (как его ввёл покупатель, без пробелов по краям):
  /// [PersonalizationAuthResult.ok] — отправлен, [PersonalizationAuthResult.error] —
  /// нет. Зовётся и повтором отправки.
  final Future<PersonalizationAuthResult> Function(
    String phone,
    PersonalizationAuthPurpose purpose,
  )
  sendCode;

  /// Проверить [code], отправленный на [phone]: [PersonalizationAuthResult.ok],
  /// [PersonalizationAuthResult.wrongCode] или [PersonalizationAuthResult.error].
  /// У регистрации [form] — анкета покупателя: хост может завести его по ней сразу,
  /// вместе с проверкой; у входа — `null`.
  final Future<PersonalizationAuthResult> Function(
    String phone,
    String code,
    PersonalizationAuthPurpose purpose,
    PersonalizationRegistrationForm? form,
  )
  checkCode;
}
