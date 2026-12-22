import 'package:flutter/material.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import 'shop.dart';
import 'shop_auth.dart';

/// "Personal info" of the demo shop: the kit's profile screen as it is, under the
/// Header, opened by the pencil of the account's profile card.
///
/// The fields are those of the signed-in customer as the account had them when the
/// screen opened ([formOf]): the phone is verified — the sign-in by a code (or the
/// stub) checked it — and the e-mail is not. The REES46 API has no confirmation of an
/// e-mail, so the demo gives no `onConfirmEmail` and there is no "Confirm e-mail".
/// "Save" writes the SDK's profile and the customer on the device ([shopSaveProfile]);
/// the account's card then shows the new name. The phone is checked and shown as at
/// the sign-in. The kit's screen reports `profile` to popups v3 itself.
class ShopProfileScreen extends StatelessWidget {
  const ShopProfileScreen({
    super.key,
    required this.shopId,
    required this.customer,
  });

  final String shopId;

  /// Whose profile: the fields start with it.
  final ShopCustomer customer;

  /// Opens [customer]'s "Personal info" over [context]'s page. Unnamed: the kit's
  /// screen reports its code itself.
  static void open(BuildContext context, String shopId, ShopCustomer customer) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ShopProfileScreen(shopId: shopId, customer: customer),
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
      body: PersonalizationProfileEditScreen(
        shopId: shopId,
        profile: formOf(customer),
        phoneVerified: true,
        save: (form) => shopSaveProfile(shopId, form),
        onBack: () => Navigator.of(context).maybePop(),
        validatePhone: shopValidatePhone,
        formatPhone: shopPhoneText,
        iconBuilder: shopIcon,
      ),
    );
  }
}
