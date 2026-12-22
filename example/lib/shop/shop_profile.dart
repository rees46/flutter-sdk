import 'package:flutter/material.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import 'shop.dart';
import 'shop_auth.dart';
import 'shop_cart_store.dart';

/// "Personal info" of the demo shop: the kit's profile screen as it is, under the
/// Header, opened by the pencil of the account's profile card.
///
/// It belongs to the customer signed in when it opened (the store's session): the
/// fields are theirs and follow their newer data ([ShopCustomerStore.update], also
/// that of its own save). Signed out, or another customer signed in, it closes and
/// never shows the first customer's data in the other's session. The phone is
/// verified only while it is the one confirmed by a code
/// ([ShopCustomer.phoneVerified]); the e-mail is not. The REES46 API has no
/// confirmation of an e-mail, so the demo gives no `onConfirmEmail`. "Save" writes the
/// SDK's profile and the customer on the device ([shopSaveProfile]). The phone is
/// checked and shown as at the sign-in. The kit's screen reports `profile` to popups v3
/// itself.
class ShopProfileScreen extends StatefulWidget {
  const ShopProfileScreen({super.key, required this.shopId});

  final String shopId;

  /// Opens "Personal info" of the signed-in customer over [context]'s page.
  /// Unnamed: the kit's screen reports its code itself.
  static void open(BuildContext context, String shopId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ShopProfileScreen(shopId: shopId),
      ),
    );
  }

  /// The kit's form of [customer]: an absent part is an empty field.
  static PersonalizationProfileForm formOf(ShopCustomer customer) =>
      PersonalizationProfileForm(
        firstName: customer.firstName ?? '',
        lastName: customer.lastName ?? '',
        phone: customer.phone,
        email: customer.email ?? '',
      );

  @override
  State<ShopProfileScreen> createState() => _ShopProfileScreenState();
}

class _ShopProfileScreenState extends State<ShopProfileScreen> {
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
  Widget build(BuildContext context) {
    return ShopScaffold(
      header: ShopHeader(shopId: widget.shopId, onAccount: () {}),
      // No safe area around: the kit's panel keeps "Save" above the home indicator.
      body: ListenableBuilder(
        listenable: _store,
        builder: (context, _) {
          final customer = _store.customer;
          if (customer == null || _store.session != _session) {
            _close();
            return const SizedBox.shrink();
          }
          return PersonalizationProfileEditScreen(
            shopId: widget.shopId,
            profile: ShopProfileScreen.formOf(customer),
            phoneVerified: customer.phoneVerified,
            save: (form) => shopSaveProfile(widget.shopId, form),
            onBack: () => Navigator.of(context).maybePop(),
            validatePhone: shopValidatePhone,
            formatPhone: shopPhoneText,
            iconBuilder: shopIcon,
          );
        },
      ),
    );
  }
}
