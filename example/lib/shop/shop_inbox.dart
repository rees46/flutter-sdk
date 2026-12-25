import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shop_orders_store.dart';
import 'shop_otp.dart';

// The demo's "shop backend" for the messages of the account: the mailings the shop has
// already sent to the customer. With the shop's secret of the local config (see
// shop_otp.dart) they are the server's `GET /notifications`; without it, a stub with no
// network. What is read is kept on the device in both.

/// A mailing sent to the customer, as the demo holds it.
@immutable
class ShopInboxItem {
  const ShopInboxItem({
    required this.id,
    required this.text,
    this.title,
    this.sentAt,
    this.hasTime = true,
    this.url,
    this.opened = false,
    this.channel,
    this.code,
    this.type,
  });

  /// The server's code; without one, what tells it from the others.
  final String id;
  final String text;
  final String? title;

  /// In the device's time zone; `null` — the server gave none.
  final DateTime? sentAt;

  /// [sentAt] has the time of the day, not the day only.
  final bool hasTime;

  /// Where it leads: an http(s) link; `null` — nowhere.
  final String? url;

  /// The server counts it as opened.
  final bool opened;
  final String? channel;

  /// For `track/opened`; `null` — it cannot be reported.
  final String? code;
  final String? type;
}

/// A group of mailings: what the list shows of it and its latest items, newest first.
@immutable
class ShopInboxBox {
  const ShopInboxBox({
    required this.id,
    required this.title,
    required this.details,
    required this.avatarView,
    required this.items,
  });

  final String id;
  final String title;
  final String? details;
  final PersonalizationAvatarView avatarView;
  final List<ShopInboxItem> items;
}

/// A page of a group, newest first.
typedef ShopInboxBatch = ({List<ShopInboxItem> items, bool hasMore});

/// Where the mailings of a customer come from.
abstract interface class ShopInboxBackend {
  /// The groups of the customer of [phone].
  Future<List<ShopInboxBox>> boxes(String phone);

  /// Page [page], from 1, of the group [boxId].
  Future<ShopInboxBatch> page(String phone, String boxId, int page);

  /// The customer has seen [items]. Never fails: the device has it already.
  void opened(List<ShopInboxItem> items);
}

// --- The stub ----------------------------------------------------------------

/// The demo's mailings without the shop's secret, no network: the groups of the
/// mock-up, 48 messages in Orders to have pages. Their times go back from the launch.
class ShopInboxStub implements ShopInboxBackend {
  ShopInboxStub({DateTime? now, this.delay = const Duration(milliseconds: 400)})
    : _now = now ?? DateTime.now();

  final DateTime _now;

  /// How long every answer takes.
  final Duration delay;

  static const int pageSize = 20;

  static const List<(String, String)> _statuses = [
    ('is delivered', 'Thank you for the purchase! Tell us how you like it.'),
    (
      'is on its way',
      'The courier has your order and calls an hour before the delivery.',
    ),
    ('is packed', 'Everything is in the box, we hand it over to the courier.'),
    (
      'is created',
      'We have received your order and will pack it today. You can follow it '
          'in the orders of your account.',
    ),
  ];

  late final List<ShopInboxBox> _boxes = [
    ShopInboxBox(
      id: 'orders',
      title: 'Orders',
      details: 'Order and return status updates',
      avatarView: PersonalizationAvatarView.info,
      items: [
        for (var i = 0; i < 48; i++)
          _item(
            'orders',
            48 - i,
            // 2 and 25 minutes ago, then every 3 hours: 6 days.
            i == 0
                ? const Duration(minutes: 2)
                : i == 1
                ? const Duration(minutes: 25)
                : Duration(hours: 3 * (i - 1), minutes: 7 * i % 60),
            'Order #${345 - i ~/ 4} ${_statuses[i % 4].$1}',
            _statuses[i % 4].$2,
            unread: i < 5,
          ),
      ],
    ),
    ShopInboxBox(
      id: 'promotions',
      title: 'Promotions',
      details: 'New deals, arrivals and special offers',
      avatarView: PersonalizationAvatarView.danger,
      items: [
        for (final (i, (title, text, age)) in const [
          (
            'Weekend sale',
            'Up to 40% off outerwear until Sunday. Open the offer to see it.',
            Duration(minutes: 40),
          ),
          (
            'New arrivals',
            'The winter collection is in the shop. Be the first to try it on.',
            Duration(days: 1, hours: 2),
          ),
          (
            'Free delivery',
            'This week we deliver every order for free.',
            Duration(days: 2, hours: 5),
          ),
          (
            'Just for you',
            'The products you looked at are cheaper now.',
            Duration(days: 4),
          ),
          (
            'Gifts',
            'A gift card is a good idea when there is no time to choose.',
            Duration(days: 7),
          ),
        ].indexed)
          _item(
            'promotions',
            5 - i,
            age,
            title,
            text,
            unread: i < 2,
            url: 'https://rees46.ru',
          ),
      ],
    ),
    ShopInboxBox(
      id: 'bonuses',
      title: 'Bonuses',
      details: 'Bonus accruals and write-offs',
      avatarView: PersonalizationAvatarView.warning,
      items: [
        for (final (i, (title, text, age)) in const [
          (
            '120 bonuses added',
            'For the order #345. You can pay with them in 14 days.',
            Duration(hours: 5),
          ),
          (
            '300 bonuses spent',
            'On the order #343. 50 bonuses are left.',
            Duration(days: 2),
          ),
          (
            '50 bonuses expire soon',
            'Spend them before the end of the month.',
            Duration(days: 5),
          ),
        ].indexed)
          _item('bonuses', 3 - i, age, title, text, unread: i < 1),
      ],
    ),
  ];

  ShopInboxItem _item(
    String box,
    int number,
    Duration age,
    String title,
    String text, {
    required bool unread,
    String? url,
  }) => ShopInboxItem(
    id: 'demo-$box-$number',
    title: title,
    text: text,
    sentAt: _now.subtract(age),
    url: url,
    opened: !unread,
  );

  @override
  Future<List<ShopInboxBox>> boxes(String phone) async {
    await Future<void>.delayed(delay);
    return _boxes;
  }

  @override
  Future<ShopInboxBatch> page(String phone, String boxId, int page) async {
    await Future<void>.delayed(delay);
    final items = _boxes.firstWhere((box) => box.id == boxId).items;
    final start = (page - 1) * pageSize;
    return (
      items: items.skip(start).take(pageSize).toList(),
      hasMore: items.length > start + pageSize,
    );
  }

  @override
  void opened(List<ShopInboxItem> items) {}
}

// --- The server --------------------------------------------------------------

/// A call for the mailings that did not work out. Its text has no link, so neither the
/// secret nor the phone.
class ShopInboxException implements Exception {
  const ShopInboxException(this.reason);

  /// The HTTP status or the kind of the error.
  final String reason;

  @override
  String toString() => 'ShopInboxException($reason)';
}

/// The groups of the server's mailings: one per channel, both pushes together.
const List<
  ({
    String id,
    String title,
    String channels,
    PersonalizationAvatarView avatarView,
  })
>
_channelBoxes = [
  (
    id: 'push',
    title: 'Push notifications',
    channels: 'mobile_push,web_push',
    avatarView: PersonalizationAvatarView.info,
  ),
  (
    id: 'email',
    title: 'Email',
    channels: 'email',
    avatarView: PersonalizationAvatarView.danger,
  ),
  (
    id: 'sms',
    title: 'SMS',
    channels: 'sms',
    avatarView: PersonalizationAvatarView.warning,
  ),
  (
    id: 'telegram',
    title: 'Telegram',
    channels: 'telegram',
    avatarView: PersonalizationAvatarView.info,
  ),
  (
    id: 'whatsapp',
    title: 'WhatsApp',
    channels: 'whatsapp',
    avatarView: PersonalizationAvatarView.success,
  ),
  (
    id: 'max',
    title: 'MAX',
    channels: 'max',
    avatarView: PersonalizationAvatarView.info,
  ),
  (
    id: 'wallet',
    title: 'Wallet',
    channels: 'wallet',
    avatarView: PersonalizationAvatarView.neutral,
  ),
];

/// Every channel the demo asks for.
const String shopInboxChannels =
    'mobile_push,web_push,email,sms,telegram,whatsapp,max,wallet';

/// The one group when the server does not say the channel.
const String shopInboxAllId = 'all';

/// How far back the demo asks: the server wants `date_from` and its documentation
/// advises no more than two weeks.
const Duration shopInboxPeriod = Duration(days: 14);

/// The mailings the server keeps (`GET /notifications`), with the shop's [secret]. As
/// the codes of the sign-in: a real app asks its own backend. The log has the HTTP
/// status or the kind of the error only.
class ShopInboxServer implements ShopInboxBackend {
  ShopInboxServer(
    this.secret, {
    this.transport = shopOtpHttp,
    this.timeout = shopOtpTimeout,
    this.now = DateTime.now,
  });

  final ShopSecret secret;
  final ShopOtpTransport transport;
  final Duration timeout;
  final DateTime Function() now;

  static const int boxesLimit = 50;
  static const int pageLimit = 20;

  /// Calls of `track/opened` at a time.
  static const int openedAtOnce = 4;

  /// Pages in a row with nothing to show that one answer skips.
  static const int _maxSkipped = 3;

  /// The feed of every group since its page 1: how many of the server's pages its pages
  /// have skipped, so the next one goes on after the last one read.
  final Map<String, _Skipped> _skipped = <String, _Skipped>{};

  final List<ShopInboxItem> _openedQueue = <ShopInboxItem>[];
  int _openedRunning = 0;

  /// The request of a page of [channels].
  ShopOtpRequest request(
    String phone, {
    required String channels,
    required int page,
    required int limit,
  }) => ShopOtpRequest(
    'GET',
    Uri.https(shopOtpHost, '/notifications', <String, String>{
      'shop_id': secret.shopId,
      'shop_secret': secret.secret,
      'phone': shopOtpIdentifier(phone),
      'type': 'bulk,chain,transactional',
      'channel': channels,
      'page': '$page',
      'limit': '$limit',
      'date_from': _day(now().subtract(shopInboxPeriod)),
    }),
  );

  static String _day(DateTime date) =>
      '${date.year}-${'${date.month}'.padLeft(2, '0')}-'
      '${'${date.day}'.padLeft(2, '0')}';

  @override
  Future<List<ShopInboxBox>> boxes(String phone) async {
    final (:items, count: _) = await _ask(
      phone,
      channels: shopInboxChannels,
      page: 1,
      limit: boxesLimit,
    );
    if (items.isEmpty) return const <ShopInboxBox>[];
    if (items.any((item) => item.channel == null)) {
      return [
        _box(
          shopInboxAllId,
          'Messages',
          PersonalizationAvatarView.neutral,
          items,
        ),
      ];
    }
    final byBox = <String, List<ShopInboxItem>>{};
    for (final item in items) {
      byBox.putIfAbsent(_boxOf(item.channel!), () => []).add(item);
    }
    final boxes = [
      for (final MapEntry(key: id, value: items) in byBox.entries)
        if (_channelBoxes.where((box) => box.id == id).firstOrNull
            case final box?)
          _box(id, box.title, box.avatarView, items)
        else
          _box(id, id, PersonalizationAvatarView.neutral, items),
    ];
    // By the newest message; what has no time goes last, in the server's order.
    final order = {for (final (i, box) in boxes.indexed) box.id: i};
    return boxes..sort((a, b) {
      final newer = _newest(b).compareTo(_newest(a));
      return newer != 0 ? newer : order[a.id]! - order[b.id]!;
    });
  }

  static String _boxOf(String channel) => _channelBoxes
      .firstWhere(
        (box) => box.channels.split(',').contains(channel),
        orElse: () => (
          id: channel,
          title: channel,
          channels: channel,
          avatarView: PersonalizationAvatarView.neutral,
        ),
      )
      .id;

  static ShopInboxBox _box(
    String id,
    String title,
    PersonalizationAvatarView avatarView,
    List<ShopInboxItem> items,
  ) => ShopInboxBox(
    id: id,
    title: title,
    details: _short(items.first.title ?? items.first.text),
    avatarView: avatarView,
    items: items,
  );

  static int _newest(ShopInboxBox box) =>
      box.items.first.sentAt?.millisecondsSinceEpoch ?? 0;

  /// One line of a message for the card of its group.
  static String _short(String text) {
    final line = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    final chars = line.runes;
    return chars.length <= 120
        ? line
        : '${String.fromCharCodes(chars.take(119)).trimRight()}…';
  }

  @override
  Future<ShopInboxBatch> page(String phone, String boxId, int page) async {
    final channels = boxId == shopInboxAllId
        ? shopInboxChannels
        : _channelBoxes.where((box) => box.id == boxId).firstOrNull?.channels ??
              boxId;
    final key = '$boxId|$phone';
    final feed = page == 1
        ? _skipped[key] = _Skipped()
        : _skipped.putIfAbsent(key, _Skipped.new);
    final before = feed.pages;
    for (var skipped = 0; ; skipped++) {
      final (:items, :count) = await _ask(
        phone,
        channels: channels,
        page: page + before + skipped,
        limit: pageLimit,
      );
      final hasMore = count >= pageLimit;
      // An empty page would end the feed: a full one with nothing to show is skipped.
      if (items.isEmpty && hasMore && skipped < _maxSkipped) continue;
      feed.pages = before + skipped;
      return (items: items, hasMore: hasMore);
    }
  }

  /// The mailings of a page to show, and how many the server gave.
  Future<({List<ShopInboxItem> items, int count})> _ask(
    String phone, {
    required String channels,
    required int page,
    required int limit,
  }) async {
    // A customer with no phone has nothing the server could find.
    if (shopOtpIdentifier(phone).isEmpty) {
      return (items: const <ShopInboxItem>[], count: 0);
    }
    final ShopOtpResponse response;
    try {
      response = await transport(
        request(phone, channels: channels, page: page, limit: limit),
      ).timeout(timeout);
    } catch (error) {
      // The kind only: the text of an HttpException holds the link, the secret in it.
      debugPrint('Shop: messages failed — ${error.runtimeType}');
      throw ShopInboxException('${error.runtimeType}');
    }
    // "User is not found": nothing was ever sent to this phone.
    if (response.status == HttpStatus.notFound) {
      return (items: const <ShopInboxItem>[], count: 0);
    }
    final messages = response.status == HttpStatus.ok
        ? shopInboxMessages(response.body)
        : null;
    if (messages == null) {
      debugPrint('Shop: messages — HTTP ${response.status}');
      throw ShopInboxException('HTTP ${response.status}');
    }
    return (
      items: [for (final message in messages) ?shopInboxItem(message)],
      count: messages.length,
    );
  }

  @override
  void opened(List<ShopInboxItem> items) {
    _openedQueue.addAll(
      items.where((item) => item.code != null && item.type != null),
    );
    while (_openedRunning < openedAtOnce && _openedQueue.isNotEmpty) {
      _openedRunning++;
      unawaited(_sendOpened());
    }
  }

  Future<void> _sendOpened() async {
    try {
      while (_openedQueue.isNotEmpty) {
        final item = _openedQueue.removeAt(0);
        try {
          final response = await transport(
            ShopOtpRequest(
              'POST',
              Uri.https(shopOtpHost, '/track/opened'),
              jsonEncode(<String, String>{
                'shop_id': secret.shopId,
                'code': item.code!,
                // The history has the triggers as "trigger", here they are chains.
                'type': item.type == 'trigger' ? 'chain' : item.type!,
              }),
            ),
          ).timeout(timeout);
          if (response.status ~/ 100 != 2) {
            debugPrint('Shop: message opened — HTTP ${response.status}');
          }
        } catch (error) {
          debugPrint('Shop: message opened failed — ${error.runtimeType}');
        }
      }
    } finally {
      _openedRunning--;
    }
  }
}

/// See [ShopInboxServer._skipped].
class _Skipped {
  int pages = 0;
}

/// `payload.messages` of an answer of `GET /notifications`; `null` — it is not one.
List<Object?>? shopInboxMessages(String body) {
  try {
    final json = jsonDecode(body);
    if (json case {
      'status': 'success',
      'payload': {'messages': final List<Object?> messages},
    }) {
      return messages;
    }
    return null;
  } on FormatException {
    return null;
  }
}

final RegExp _html = RegExp(
  r'<(!doctype|/?[a-z][a-z0-9]*)(\s[^>]*)?/?>',
  caseSensitive: false,
);

/// A mailing of the server; `null` — nothing to show of it. Without a body, or with one
/// of HTML (an e-mail), its subject is the text.
ShopInboxItem? shopInboxItem(Object? message) {
  if (message is! Map<String, Object?>) return null;
  String? text(String key) {
    final value = message[key];
    if (value is! String && value is! num) return null;
    final string = '$value'.trim();
    return string.isEmpty ? null : string;
  }

  final subject = text('subject');
  var body = text('body');
  if (body != null && _html.hasMatch(body)) body = null;
  final shown = body ?? subject;
  if (shown == null) return null;
  final code = text('code');
  final type = text('type');
  final sentAt = DateTime.tryParse(text('sent_at') ?? '');
  final day = sentAt ?? DateTime.tryParse(text('date') ?? '');
  final uri = Uri.tryParse(text('url') ?? '');
  final statistics = message['statistics'];
  return ShopInboxItem(
    id:
        code ??
        [type, text('campaign_id'), text('sent_at') ?? text('date')].join('-'),
    title: body == null ? null : subject,
    text: shown,
    sentAt: day?.toLocal(),
    hasTime: sentAt != null,
    url:
        uri != null &&
            (uri.isScheme('http') || uri.isScheme('https')) &&
            uri.host.isNotEmpty
        ? '$uri'
        : null,
    opened: statistics is Map && statistics['opened'] == true,
    channel: text('channel'),
    code: code,
    type: type,
  );
}

// --- What is read ------------------------------------------------------------

/// A hash of the customer of [phone] in the shop [shopId] for the keys of what the
/// device keeps for them: the phone is not in the key.
String shopCustomerHash(String shopId, String phone) {
  // FNV-1a, 64 bits.
  var hash = 0xcbf29ce484222325;
  for (final byte in utf8.encode('$shopId|${shopOtpIdentifier(phone)}')) {
    hash = (hash ^ byte) * 0x100000001b3;
  }
  return hash.toUnsigned(64).toRadixString(16);
}

/// What a customer has read, kept on the device: the ids of the messages, the last
/// [limit] of them.
class ShopInboxReads {
  /// For the customer of [phone] in the shop [shopId]. The key has a hash of the two,
  /// not the phone.
  ShopInboxReads({
    required String shopId,
    required String phone,
    required Future<SharedPreferences> preferences,
  }) : _key = keyOf(shopId, phone) {
    ready = _load(preferences);
  }

  /// For the launch only.
  ShopInboxReads.memory() : _key = '', ready = Future<void>.value();

  static const int limit = 500;

  final String _key;
  SharedPreferences? _preferences;

  /// In the order they were read.
  final Set<String> _ids = <String>{};

  /// Done once the stored ids are read; never fails: when they cannot be read, what is
  /// read since lives for this launch and what is stored stays as it is.
  late final Future<void> ready;

  bool contains(String id) => _ids.contains(id);

  static String keyOf(String shopId, String phone) =>
      'demo_shop_inbox_read_${shopCustomerHash(shopId, phone)}';

  Future<void> _load(Future<SharedPreferences> preferences) async {
    try {
      final prefs = await preferences;
      final stored = prefs.getStringList(_key) ?? const <String>[];
      // Only now: what could not be read is not to be written over.
      _preferences = prefs;
      final added = _ids.toList();
      _ids
        ..clear()
        ..addAll(stored)
        ..addAll(added);
      if (added.isNotEmpty) await _keep();
    } catch (error) {
      debugPrint('Shop: read messages not known — ${error.runtimeType}');
    }
  }

  Future<void> add(Iterable<String> ids) {
    for (final id in ids) {
      _ids
        ..remove(id)
        ..add(id);
    }
    if (_ids.length > limit) {
      _ids.removeAll(_ids.take(_ids.length - limit).toList());
    }
    return _keep();
  }

  Future<void> _keep() async {
    try {
      await _preferences?.setStringList(_key, _ids.toList());
    } catch (error) {
      debugPrint('Shop: read messages not kept — ${error.runtimeType}');
    }
  }
}

// --- For the kit's screens ---------------------------------------------------

/// The messages of one customer for the kit's screens: the groups, the pages, what is
/// unread. Another customer has another one (`ShopStores.inbox`), so a late answer
/// never gets to them.
class ShopInbox extends ChangeNotifier {
  ShopInbox({
    required this.backend,
    required this.phone,
    required this.reads,
    this.now = DateTime.now,
  });

  final ShopInboxBackend backend;
  final String phone;
  final ShopInboxReads reads;
  final DateTime Function() now;

  List<ShopInboxBox> _boxes = const <ShopInboxBox>[];
  int _loads = 0;

  /// Every message seen, by its id.
  final Map<String, ShopInboxItem> _items = <String, ShopInboxItem>{};

  bool _isUnread(ShopInboxItem item) =>
      !item.opened && !reads.contains(item.id);

  /// The unread of every group, of the last [groups].
  int get unread => _boxes.fold(0, (sum, box) => sum + _unreadOf(box));

  int _unreadOf(ShopInboxBox box) => box.items.where(_isUnread).length;

  /// The groups for the kit's list.
  Future<List<PersonalizationInboxGroup>> groups() async {
    final load = ++_loads;
    await reads.ready;
    final boxes = await backend.boxes(phone);
    for (final box in boxes) {
      _keep(box.items);
    }
    if (load == _loads) {
      _boxes = boxes;
      notifyListeners();
    }
    final at = now();
    return [
      for (final box in boxes)
        PersonalizationInboxGroup(
          id: box.id,
          title: box.title,
          details: box.details,
          time: box.items.isEmpty
              ? null
              : shopInboxTime(box.items.first, at, orDay: true),
          unreadCount: _unreadOf(box),
          avatarView: box.avatarView,
        ),
    ];
  }

  /// A page of the group [groupId] for the kit's feed.
  Future<PersonalizationInboxPage> page(String groupId, int page) async {
    await reads.ready;
    final batch = await backend.page(phone, groupId, page);
    _keep(batch.items);
    final at = now();
    return PersonalizationInboxPage(
      messages: [
        for (final item in batch.items)
          PersonalizationInboxMessage(
            id: item.id,
            title: item.title,
            text: item.text,
            time: shopInboxTime(item, at),
            date: shopInboxDay(item, at),
            unread: _isUnread(item),
            clickable: item.url != null,
          ),
      ],
      hasMore: batch.hasMore,
    );
  }

  void _keep(List<ShopInboxItem> items) {
    for (final item in items) {
      _items[item.id] = item;
    }
  }

  /// The customer has seen the messages [ids]: on the device, then for the server.
  Future<void> markRead(Iterable<String> ids) async {
    await reads.ready;
    final items = [
      for (final id in ids)
        if (_items[id] case final item? when _isUnread(item)) item,
    ];
    if (items.isEmpty) return;
    final kept = reads.add([for (final item in items) item.id]);
    notifyListeners();
    backend.opened(items);
    await kept;
  }

  /// Everything unread of the last [groups] is read.
  Future<void> readAll() => markRead([
    for (final box in _boxes)
      for (final item in box.items) item.id,
  ]);

  /// Where the message [id] leads; `null` — nowhere.
  String? urlOf(String id) => _items[id]?.url;
}

DateTime _dayOf(DateTime date) => DateTime(date.year, date.month, date.day);

/// When [item] was sent: "Now", "5 min ago", "9:05" of the day. Of another day than
/// today with [orDay], the day ([shopInboxDay]). `null` — not known.
String? shopInboxTime(ShopInboxItem item, DateTime now, {bool orDay = false}) {
  final sentAt = item.sentAt;
  if (sentAt == null) return null;
  if (item.hasTime) {
    final age = now.difference(sentAt);
    if (age.inMinutes < 1) return 'Now';
    if (age.inMinutes < 60) return '${age.inMinutes} min ago';
  }
  if (orDay && (!item.hasTime || _dayOf(sentAt) != _dayOf(now))) {
    return shopInboxDay(item, now);
  }
  if (!item.hasTime) return null;
  return '${'${sentAt.hour}'.padLeft(2, '0')}:'
      '${'${sentAt.minute}'.padLeft(2, '0')}';
}

/// The day [item] was sent: "Today", "Yesterday", "20 December 2026"; empty — not
/// known.
String shopInboxDay(ShopInboxItem item, DateTime now) {
  final sentAt = item.sentAt;
  if (sentAt == null) return '';
  final day = _dayOf(sentAt);
  if (!day.isBefore(_dayOf(now))) return 'Today';
  if (day == DateTime(now.year, now.month, now.day - 1)) return 'Yesterday';
  return shopDateText(sentAt);
}
