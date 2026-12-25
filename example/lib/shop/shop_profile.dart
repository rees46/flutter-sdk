import 'package:flutter/material.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import 'shop.dart';
import 'shop_auth.dart';

/// "Personal info" of the demo shop: the kit's profile screen as it is, under the
/// Header, opened by the pencil of the account's profile card.
///
/// It belongs to the customer signed in when it opened (the store's session): the
/// fields are theirs and follow their newer data ([ShopCustomerStore.update], also
/// that of its own save). Signed out, or another customer signed in, it closes
/// ([ShopCustomerPage]). The phone is
/// verified only while it is the one confirmed by a code
/// ([ShopCustomer.phoneVerified]); the e-mail is not. The REES46 API has no
/// confirmation of an e-mail, so the demo gives no `onConfirmEmail`. "Save" writes the
/// SDK's profile and the customer on the device ([shopSaveProfile]). The phone is
/// checked and shown as at the sign-in. The kit's screen reports `profile` to popups v3
/// itself.
class ShopProfileScreen extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return ShopScaffold(
      header: ShopHeader(shopId: shopId, onAccount: () {}),
      // No safe area around: the kit's panel keeps "Save" above the home indicator.
      body: ShopCustomerPage(
        shopId: shopId,
        builder: (context, customer) => PersonalizationProfileEditScreen(
          shopId: shopId,
          profile: formOf(customer),
          phoneVerified: customer.phoneVerified,
          save: (form) => shopSaveProfile(shopId, form),
          onBack: () => Navigator.of(context).maybePop(),
          validatePhone: shopValidatePhone,
          formatPhone: shopPhoneText,
          iconBuilder: shopIcon,
        ),
      ),
    );
  }
}
