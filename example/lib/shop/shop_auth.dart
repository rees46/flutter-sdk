import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shop.dart';
import 'shop_cart_store.dart';
import 'shop_otp.dart';

/// Key of the stored signed-in customer.
const String shopCustomerKey = 'demo_shop_customer';

/// The code the demo's stub takes for a wrong one.
const String shopWrongCode = '000000';

/// The demo's note under the forms of the sign-in and the registration: the kit's
/// replaceable caption, not an API of its own.
const String shopAuthNote =
    'Demo: no SMS is sent. Any 6 digits sign you in; 000000 is a wrong code.';

/// The demo's stub of codes, with no network: a code is "sent" after [delay]; a check
/// answers after [delay] too: [shopWrongCode] is a wrong code, any other full code is
/// right. The demo's codes without the shop's secret ([ShopAuth]).
///
/// The SMS codes of REES46 are those of the loyalty program (`POST /loyalty/otp/send`,
/// `GET /loyalty/otp/check`), and both take the shop's secret, which a mobile app must
/// not hold: a real app asks its own backend here.
PersonalizationAuthSource shopAuthSource({
  Duration delay = const Duration(milliseconds: 500),
}) => PersonalizationAuthSource(
  sendCode: (phone, purpose) async {
    await Future<void>.delayed(delay);
    return PersonalizationAuthResult.ok;
  },
  checkCode: (phone, code, purpose, form) async {
    await Future<void>.delayed(delay);
    return code == shopWrongCode
        ? PersonalizationAuthResult.wrongCode
        : PersonalizationAuthResult.ok;
  },
);

/// The demo's codes for its sign-in and registration: where they come from, how many
/// digits they have, the note under the forms.
@immutable
class ShopAuth {
  const ShopAuth({required this.source, required this.codeLength, this.note});

  /// The loyalty program's codes on the server with [secret] ([shopOtpSource]): a
  /// real SMS, [shopOtpCodeLength] digits, no note.
  factory ShopAuth.server(
    ShopSecret secret, {
    ShopOtpTransport transport = shopOtpHttp,
  }) => ShopAuth(
    source: shopOtpSource(secret, transport: transport),
    codeLength: shopOtpCodeLength,
  );

  final PersonalizationAuthSource source;

  /// Digits in a code.
  final int codeLength;

  /// Under the forms; `null` — none.
  final String? note;

  /// The stub with no network ([shopAuthSource]): 6 digits and the note on it.
  static final ShopAuth stub = ShopAuth(
    source: shopAuthSource(),
    codeLength: PersonalizationLoginScreen.defaultCodeLength,
    note: shopAuthNote,
  );

  /// With the shop's secret the server, without it the stub.
  static ShopAuth of(ShopSecret? secret) =>
      secret == null ? stub : ShopAuth.server(secret);

  /// The demo's: by the local config ([ShopSecret.local]). Tests put their own.
  static ShopAuth current = of(ShopSecret.local);
}

/// A phone as the demo keeps and sends it: a plus and the digits; a Russian 8 in front
/// of 10 digits is 7 ("8 (999) 123-45-67" → "+79991234567").
String shopPhone(String phone) {
  var digits = phone.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 11 && digits.startsWith('8')) {
    digits = '7${digits.substring(1)}';
  }
  return '+$digits';
}

/// A phone to show: "+7 (999) 123-45-67" for a Russian one, else as [shopPhone] gives
/// it.
String shopPhoneText(String phone) {
  final normal = shopPhone(phone);
  final digits = normal.substring(1);
  if (digits.length != 11 || !digits.startsWith('7')) return normal;
  return '+7 (${digits.substring(1, 4)}) ${digits.substring(4, 7)}-'
      '${digits.substring(7, 9)}-${digits.substring(9)}';
}

/// The demo's check of a phone: 10 to 15 digits.
String? shopValidatePhone(String phone) {
  if (phone.isEmpty) return PersonalizationLoginScreen.defaultEmptyPhoneText;
  final digits = phone.replaceAll(RegExp(r'\D'), '').length;
  return digits < 10 || digits > 15 ? shopInvalidPhoneText : null;
}

/// What the demo says of a phone that is not of 10 to 15 digits.
const String shopInvalidPhoneText = 'Enter a valid phone number';

/// The customer the demo has signed in: the phone and, after a registration or
/// "Personal info", the first and the last name and the e-mail.
@immutable
class ShopCustomer {
  const ShopCustomer({
    required this.phone,
    this.firstName,
    this.lastName,
    this.email,
    this.verifiedPhone,
  });

  /// As [shopPhone] gives it; empty — "Personal info" took it off.
  final String phone;

  /// The registration's name, or the first name of "Personal info".
  final String? firstName;
  final String? lastName;
  final String? email;

  /// The phone the sign-in confirmed by a code, once "Personal info" changed [phone];
  /// `null` — [phone] itself is the confirmed one (a sign-in, a registration, a record
  /// of before this field).
  final String? verifiedPhone;

  /// [phone] is the one confirmed by a code: changed in "Personal info" it is not,
  /// changed back it is again.
  bool get phoneVerified =>
      phone.isNotEmpty && phone == (verifiedPhone ?? phone);

  /// The phone confirmed by a code: the messages are asked for it, never for one only
  /// typed in "Personal info", which may be someone else's.
  String get confirmedPhone => verifiedPhone ?? phone;

  /// The first and the last name with a space; `null` — neither.
  String? get name {
    final name = [
      ?firstName,
      ?lastName,
    ].map((part) => part.trim()).where((part) => part.isNotEmpty).join(' ');
    return name.isEmpty ? null : name;
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'phone': phone,
    'firstName': ?firstName,
    'lastName': ?lastName,
    'email': ?email,
    'verifiedPhone': ?verifiedPhone,
  };

  /// Throws on anything that is not a customer. A record of before the last name,
  /// with one `name` of the registration, reads it as the first name.
  factory ShopCustomer.fromJson(Map<String, Object?> json) => ShopCustomer(
    phone: json['phone']! as String,
    firstName: json['firstName'] as String? ?? json['name'] as String?,
    lastName: json['lastName'] as String?,
    email: json['email'] as String?,
    verifiedPhone: json['verifiedPhone'] as String?,
  );

  @override
  bool operator ==(Object other) =>
      other is ShopCustomer &&
      other.phone == phone &&
      other.firstName == firstName &&
      other.lastName == lastName &&
      other.email == email &&
      other.verifiedPhone == verifiedPhone;

  @override
  int get hashCode =>
      Object.hash(phone, firstName, lastName, email, verifiedPhone);
}

/// Who is signed in to the demo shop, kept on the device under [shopCustomerKey]:
/// only the demo's own state. Signing out forgets it and nothing else — the favorites
/// and the orders stay, and `deleteUserCredentials` is not called.
class ShopCustomerStore extends ChangeNotifier {
  ShopCustomerStore({required Future<SharedPreferences> preferences}) {
    ready = _load(preferences);
  }

  SharedPreferences? _preferences;
  ShopCustomer? _customer;

  /// Signed in or out before the stored customer was read: the stored one is stale.
  bool _changed = false;
  int _session = 0;

  /// Grows on every sign-in and sign-out, not on [update]: what was opened or sent
  /// for one customer is not for the one of a newer session.
  int get session => _session;
  bool _read = false;

  /// Done once the stored customer is read; never fails.
  late final Future<void> ready;

  /// The signed-in customer; `null` — no one, or not known yet ([loaded]).
  ShopCustomer? get customer => _customer;

  /// Who is signed in is known: the stored customer is read (or could not be), or
  /// someone signed in or out since the launch. Until then the account shows neither
  /// "Log in" nor a profile.
  bool get loaded => _read || _changed;

  Future<void> _load(Future<SharedPreferences> preferences) async {
    try {
      await _readStored(preferences);
    } finally {
      _read = true;
      notifyListeners();
    }
  }

  Future<void> _readStored(Future<SharedPreferences> preferences) async {
    final SharedPreferences prefs;
    try {
      prefs = _preferences = await preferences;
    } catch (error) {
      debugPrint(
        'Shop: no storage, the sign-in lives for this launch — $error',
      );
      return;
    }
    if (_changed) return;
    try {
      final text = prefs.getString(shopCustomerKey);
      if (text == null) return;
      _customer = ShopCustomer.fromJson(
        jsonDecode(text) as Map<String, Object?>,
      );
    } catch (error) {
      // The kind of the error only: its text may hold the record (the phone, the
      // name, the e-mail), and debugPrint writes in a release build too.
      debugPrint(
        'Shop: the stored customer is unreadable, dropped — '
        '${error.runtimeType}',
      );
      await _forget(prefs);
    }
  }

  /// [customer] is signed in, on the device too.
  Future<void> signIn(ShopCustomer customer) {
    _session++;
    return _keep(customer);
  }

  /// The signed-in customer's own newer data ("Personal info"), on the device too: the
  /// same [session].
  Future<void> update(ShopCustomer customer) => _keep(customer);

  Future<void> _keep(ShopCustomer customer) async {
    _changed = true;
    _customer = customer;
    notifyListeners();
    await ready;
    final prefs = _preferences;
    if (prefs == null) return;
    try {
      await prefs.setString(shopCustomerKey, jsonEncode(customer.toJson()));
    } catch (error) {
      debugPrint('Shop: $shopCustomerKey not kept — $error');
    }
  }

  /// No one is signed in, on the device too.
  Future<void> signOut() async {
    _session++;
    _changed = true;
    _customer = null;
    notifyListeners();
    await ready;
    final prefs = _preferences;
    if (prefs != null) await _forget(prefs);
  }

  static Future<void> _forget(SharedPreferences prefs) async {
    try {
      await prefs.remove(shopCustomerKey);
    } catch (error) {
      debugPrint('Shop: $shopCustomerKey not removed — $error');
    }
  }
}

/// What a page of the account shows of the customer signed in when it opened (the
/// store's [ShopCustomerStore.session]). Signed out, or another customer signed in, the
/// page shows nothing and leaves the stack wherever it is, so one customer's data never
/// stay in another's session.
class ShopCustomerPage extends StatefulWidget {
  const ShopCustomerPage({
    super.key,
    required this.shopId,
    required this.builder,
  });

  final String shopId;

  /// With the customer, also their newer data ([ShopCustomerStore.update]).
  final Widget Function(BuildContext context, ShopCustomer customer) builder;

  @override
  State<ShopCustomerPage> createState() => _ShopCustomerPageState();
}

class _ShopCustomerPageState extends State<ShopCustomerPage> {
  late final ShopCustomerStore _store = ShopStores.customer(widget.shopId);
  late final int _session = _store.session;
  bool _closing = false;

  /// Not the customer it opened for: off the stack, once.
  void _close() {
    if (_closing) return;
    _closing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final route = ModalRoute.of(context);
      if (route != null && route.isActive) {
        Navigator.of(context).removeRoute(route);
      }
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _store,
    builder: (context, _) {
      final customer = _store.customer;
      if (customer == null || _store.session != _session) {
        _close();
        return const SizedBox.shrink();
      }
      return widget.builder(context, customer);
    },
  );
}

/// How the demo writes the customer to the profile; tests put their own.
@visibleForTesting
Future<void> Function(String shopId, ProfileUpdateRequest request)
shopSetProfile = _setProfile;

Future<void> _setProfile(String shopId, ProfileUpdateRequest request) =>
    REES46.getInstance(shopId).profile.set(request);

/// [customer] signed in or registered: the demo keeps them and writes to the profile
/// what it has — the phone, the e-mail, the name — as the loyalty app does. A profile
/// that cannot be written is only logged, by the kind of the error: its text may hold
/// the phone and the e-mail.
Future<void> shopSignedIn(String shopId, ShopCustomer customer) async {
  final signIn = ShopStores.customer(shopId).signIn(customer);
  try {
    await shopSetProfile(
      shopId,
      ProfileUpdateRequest(
        phone: customer.phone,
        email: customer.email,
        firstName: customer.firstName,
        lastName: customer.lastName,
      ),
    );
  } catch (error) {
    debugPrint('Shop: the profile not set — ${error.runtimeType}');
  }
  await signIn;
}

/// "Save" of "Personal info": the SDK's profile first — the first and the last name,
/// the e-mail and the phone as [shopPhone] gives it — then, once the
/// server took it and only if the same customer is still signed in (the same
/// [ShopCustomerStore.session]), the customer on the device, so the account's card
/// shows the new name. The phone confirmed by a code stays known: a changed phone is
/// not verified. Signed out or another customer signed in meanwhile: nothing is
/// written and the answer is an error. A profile the server did not take is an error
/// with the screen's own text; the log has the kind of the error only, its text may
/// hold the phone and the e-mail.
Future<PersonalizationProfileSaveResult> shopSaveProfile(
  String shopId,
  PersonalizationProfileForm form,
) async {
  final store = ShopStores.customer(shopId);
  final session = store.session;
  final before = store.customer;
  if (before == null) return const PersonalizationProfileSaveResult.error();
  final phone = form.phone.isEmpty ? '' : shopPhone(form.phone);
  // The last name always goes: an emptied one as "", which the server writes. An
  // emptied e-mail or phone does not: without the shop's secret the server does not
  // erase them, and the SDK's core answers an empty one with invalidArgument, which
  // would fail the whole save. The record on the device drops them all the same.
  try {
    await shopSetProfile(
      shopId,
      ProfileUpdateRequest(
        firstName: form.firstName,
        lastName: form.lastName,
        email: form.email.isEmpty ? null : form.email,
        phone: phone.isEmpty ? null : phone,
      ),
    );
  } catch (error) {
    debugPrint('Shop: the profile not saved — ${error.runtimeType}');
    return const PersonalizationProfileSaveResult.error();
  }
  if (store.session != session || store.customer == null) {
    debugPrint('Shop: the profile saved for a customer no longer signed in');
    return const PersonalizationProfileSaveResult.error();
  }
  await store.update(
    ShopCustomer(
      phone: phone,
      firstName: form.firstName,
      lastName: form.lastName.isEmpty ? null : form.lastName,
      email: form.email.isEmpty ? null : form.email,
      verifiedPhone: before.verifiedPhone ?? before.phone,
    ),
  );
  return PersonalizationProfileSaveResult.ok;
}

/// Back to the account the sign-in was opened from ([returnTo]); without it, to the
/// first page.
void _returnTo(BuildContext context, Route<Object?>? returnTo) => Navigator.of(
  context,
).popUntil((route) => route == returnTo || route.isFirst);

/// The sign-in of the demo shop: the kit's login screen as it is, under the Header,
/// with the demo's codes ([ShopAuth]: the loyalty program's with the shop's secret in
/// the local config, else the stub and its note). "Create an account" opens the
/// registration. Signed in, the demo keeps the customer, writes the profile
/// ([shopSignedIn]) and returns to the account. The kit's screen reports `login` to
/// popups v3 itself.
class ShopLoginScreen extends StatelessWidget {
  const ShopLoginScreen({
    super.key,
    required this.shopId,
    this.returnTo,
    this.auth,
  });

  final String shopId;

  /// The page to return to once signed in; `null` — the first one.
  final Route<Object?>? returnTo;

  /// The codes; `null` — the demo's ([ShopAuth.current]).
  final ShopAuth? auth;

  /// Opens the sign-in over [context]'s page, which it returns to once signed in.
  /// Unnamed: the kit's screen reports its code itself.
  static void open(BuildContext context, String shopId) {
    final returnTo = ModalRoute.of(context);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ShopLoginScreen(shopId: shopId, returnTo: returnTo),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = this.auth ?? ShopAuth.current;
    return ShopScaffold(
      header: ShopHeader(shopId: shopId, onAccount: () {}),
      // No safe area around: the kit's screen keeps its end above the home indicator.
      body: PersonalizationLoginScreen(
        shopId: shopId,
        source: auth.source,
        codeLength: auth.codeLength,
        onSignedIn: (phone) {
          unawaited(
            shopSignedIn(shopId, ShopCustomer(phone: shopPhone(phone))),
          );
          _returnTo(context, returnTo);
        },
        onRegister: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ShopRegistrationScreen(
              shopId: shopId,
              returnTo: returnTo,
              auth: auth,
            ),
          ),
        ),
        onBack: () => Navigator.of(context).maybePop(),
        onError: (error) => debugPrint('Shop: sign-in — $error'),
        validatePhone: shopValidatePhone,
        formatPhone: shopPhoneText,
        noteText: auth.note,
        iconBuilder: shopIcon,
      ),
    );
  }
}

/// The registration of the demo shop: the kit's registration screen as it is, under
/// the Header, with the demo's codes ([ShopAuth]). "Continue" of the success keeps the
/// customer with the name and the e-mail, writes the profile and returns to the
/// account. The kit's screen reports `registration` to popups v3 itself.
class ShopRegistrationScreen extends StatelessWidget {
  const ShopRegistrationScreen({
    super.key,
    required this.shopId,
    this.returnTo,
    this.auth,
  });

  final String shopId;

  /// The page to return to once registered; `null` — the first one.
  final Route<Object?>? returnTo;

  /// The codes; `null` — the demo's ([ShopAuth.current]).
  final ShopAuth? auth;

  @override
  Widget build(BuildContext context) {
    final auth = this.auth ?? ShopAuth.current;
    return ShopScaffold(
      header: ShopHeader(shopId: shopId, onAccount: () {}),
      body: PersonalizationRegistrationScreen(
        shopId: shopId,
        source: auth.source,
        codeLength: auth.codeLength,
        onRegistered: (form) {
          unawaited(
            shopSignedIn(
              shopId,
              ShopCustomer(
                phone: shopPhone(form.phone),
                firstName: form.name,
                email: form.email,
              ),
            ),
          );
          _returnTo(context, returnTo);
        },
        onBack: () => Navigator.of(context).maybePop(),
        onError: (error) => debugPrint('Shop: registration — $error'),
        validatePhone: shopValidatePhone,
        formatPhone: shopPhoneText,
        noteText: auth.note,
        iconBuilder: shopIcon,
      ),
    );
  }
}
