import 'dart:async';

import 'package:flutter/material.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import 'shop.dart';
import 'shop_auth.dart';
import 'shop_cart_store.dart';

/// Messages of the demo shop: the kit's messages screen as it is, under the Header —
/// the mailings the shop has sent to the signed-in customer (`ShopInbox`), asked again
/// on every showing. A card opens the group, the button in the title marks everything
/// as read. It leaves the stack with its customer ([ShopCustomerPage]). The kit's
/// screen reports `messages` to popups v3 itself.
class ShopMessagesScreen extends StatelessWidget {
  const ShopMessagesScreen({super.key, required this.shopId});

  final String shopId;

  /// Opens the messages of the signed-in customer over [context]'s page. Unnamed: the
  /// kit's screen reports its code itself.
  static void open(BuildContext context, String shopId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ShopMessagesScreen(shopId: shopId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ShopScaffold(
      header: ShopHeader(shopId: shopId, onAccount: () {}),
      // No safe area around: the kit's screen keeps its list above the home indicator.
      body: ShopCustomerPage(
        shopId: shopId,
        builder: (context, _) {
          final inbox = ShopStores.inbox(shopId)!;
          return PersonalizationMessagesScreen(
            shopId: shopId,
            loader: inbox.groups,
            onGroupClick: (group) =>
                ShopMessageGroupScreen.open(context, shopId, group),
            onReadAll: inbox.readAll,
            onBack: () => Navigator.of(context).maybePop(),
            iconBuilder: shopIcon,
          );
        },
      ),
    );
  }
}

/// A group of messages of the demo shop: the kit's feed as it is, under the Header.
/// What it shows is read, on the device and for the server. A message with a link opens
/// it in the system browser; the others are not buttons. It leaves the stack with its
/// customer. The kit's screen reports `message_group` to popups v3 itself.
class ShopMessageGroupScreen extends StatelessWidget {
  const ShopMessageGroupScreen({
    super.key,
    required this.shopId,
    required this.group,
  });

  final String shopId;
  final PersonalizationInboxGroup group;

  /// Opens [group] over [context]'s page, unnamed as the messages.
  static void open(
    BuildContext context,
    String shopId,
    PersonalizationInboxGroup group,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ShopMessageGroupScreen(shopId: shopId, group: group),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ShopScaffold(
      header: ShopHeader(shopId: shopId, onAccount: () {}),
      // No safe area around: the kit's screen keeps its feed above the home indicator.
      body: ShopCustomerPage(
        shopId: shopId,
        builder: (context, _) {
          final inbox = ShopStores.inbox(shopId)!;
          return PersonalizationMessageGroupScreen(
            group: group,
            shopId: shopId,
            loader: (page) => inbox.page(group.id, page),
            onRead: (messages) => unawaited(
              inbox.markRead([for (final message in messages) message.id]),
            ),
            onMessageClick: (message) =>
                unawaited(_open(inbox.urlOf(message.id))),
            onBack: () => Navigator.of(context).maybePop(),
            iconBuilder: shopIcon,
          );
        },
      ),
    );
  }

  Future<void> _open(String? url) async {
    if (url == null) return;
    try {
      await REES46.getInstance(shopId).openUrl(url);
    } catch (error) {
      debugPrint('Shop: a message\'s link not opened — ${error.runtimeType}');
    }
  }
}
