import 'package:flutter/material.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import 'shop.dart';

/// Links of the demo shop's subscriptions; all go to the site for now.
const List<PersonalizationSubscriptionLink> shopSubscriptionLinks = [
  PersonalizationSubscriptionLink(
    title: 'Mailing rules',
    url: 'https://rees46.ru',
  ),
  PersonalizationSubscriptionLink(
    title: 'Privacy policy',
    url: 'https://rees46.ru',
  ),
  PersonalizationSubscriptionLink(
    title: 'Advertising consent',
    url: 'https://rees46.ru',
  ),
];

/// The support address under the subscriptions, as in the layout.
const String shopSupportContact = 'support@demostore.ru';

/// Subscriptions of the demo shop: the kit's subscriptions screen as it is, under the
/// Header. It asks the SDK for the device's subscriptions and saves the changes with
/// its button; this changes the subscriptions of the demo's device only. The links
/// open in the system browser, the contact in the mail app. The kit's screen reports
/// `subscriptions` to popups v3 itself.
class ShopSubscriptionsScreen extends StatelessWidget {
  const ShopSubscriptionsScreen({super.key, required this.shopId});

  final String shopId;

  /// Opens the subscriptions on top of the current screen. The route has no name: the
  /// kit's screen reports its code itself, and the shop's navigator observer would
  /// report a named route a second time.
  static void open(BuildContext context, String shopId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ShopSubscriptionsScreen(shopId: shopId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ShopScaffold(
      // The account button of the subscriptions' own Header does nothing.
      header: ShopHeader(shopId: shopId, onAccount: () {}),
      // No safe area around: the kit's screen keeps its list above the home indicator
      // and puts its alert right at the bottom edge.
      body: PersonalizationSubscriptionsScreen(
        shopId: shopId,
        links: shopSubscriptionLinks,
        contacts: shopSupportContact,
        onContactClick: () => _mail(shopId),
        onBack: () => Navigator.of(context).maybePop(),
        iconBuilder: shopIcon,
      ),
    );
  }

  static Future<void> _mail(String shopId) async {
    try {
      await REES46.getInstance(shopId).openUrl('mailto:$shopSupportContact');
    } catch (error) {
      debugPrint('Shop: cannot write to $shopSupportContact — $error');
    }
  }
}
