import 'package:flutter/foundation.dart';

import '../core/handle_channel.dart';
import '../core/native_events.dart';
import '../core/sdk_logs.dart';
import '../events/sdk_events.dart';
import '../models/push_models.dart';
import '../personalization_sdk.dart';
import '../pigeon/personalization_api.g.dart' as pigeon;
import '../popups/in_app_popup.dart';
import '../popups/popup_presenter.dart';
import 'instance_resolver.dart';
import 'push_event.dart';
import 'rees46_config.dart';
import 'sdk_exceptions.dart';

/// Builds and initializes a [PersonalizationSdk] handle for [config]. Injectable
/// so tests can resolve shops without touching native or Pigeon.
typedef REES46SdkFactory = PersonalizationSdk Function(REES46Config config);

/// Public entry point for the Flutter SDK — the unified, multi-instance API.
///
/// A host no longer keeps its own [PersonalizationSdk]: initialize (or register)
/// shops here and reach them by `shopId` through [getInstance]. One instance per
/// shop, each bound to a native instance with isolated storage and state.
///
/// ```dart
/// // Single shop:
/// final sdk = REES46.initialize(REES46Config(shopId: 'SHOP_ID'));
/// await sdk.ready; // optional: the outcome of the native init
/// sdk.tracking.categoryView('category-1');
///
/// // Several shops, initialized lazily on first use:
/// REES46.registerShops([REES46Config(shopId: 'shop-a'), REES46Config(shopId: 'shop-b')]);
/// REES46.getInstance('shop-a').tracking.categoryView('category-1');
/// ```
///
/// ## Why the facade holds a shop-id mirror
///
/// The Flutter SDK is a **thin bridge over the native Android/iOS SDKs**, where
/// the real registry, storage partitions, identity migration, push routing and
/// session isolation already live. This facade does **not** reimplement any of
/// that. It keeps a small Dart-side mirror of the *registered shop-ids* purely
/// to (a) resolve which shop a call targets and (b) raise the ambiguous/unknown
/// contract synchronously, identically to native. The native `SdkRegistry`
/// remains the source of truth for the instances themselves.
///
/// Every call of a handle carries its `shopId` to the native instance of that
/// shop.
class REES46 {
  REES46._();

  static final REES46 _instance = REES46._();

  /// Live (initialized) instances by shop id. The Dart-side mirror of the
  /// native registry — used for resolution only.
  final Map<String, PersonalizationSdk> _live = <String, PersonalizationSdk>{};

  /// Shops registered lazily and not yet initialized. Materialized on the first
  /// [getInstance] for the shop.
  final Map<String, REES46Config> _pending = <String, REES46Config>{};

  /// The configuration each live shop was initialized with.
  final Map<String, REES46Config> _configs = <String, REES46Config>{};

  REES46SdkFactory _factory = _defaultFactory;

  static PersonalizationSdk _defaultFactory(REES46Config config) {
    final sdk = PersonalizationSdk(shopId: config.shopId);
    // The handle goes back at once; the outcome is in [PersonalizationSdk.ready],
    // which also fails when the native start did. Listened to here, a failed init
    // is not an unhandled error when the app does not await `ready`.
    sdk.initialize(config.toSdkInitConfig()).ignore();
    sdk.ready.catchError((Object error) {
      debugPrint('REES46: init of shop ${config.shopId} failed: $error');
    });
    return sdk;
  }

  // ---------------------------------------------------------------------------
  // Public API (static — delegates to the process-global instance)
  // ---------------------------------------------------------------------------

  /// Initializes an SDK instance for [config] immediately and returns it. The
  /// instance is registered, so it is also reachable via [getInstance] until it is
  /// [PersonalizationSdk.release]d. Any pending registration for the same shop is
  /// cleared. A shop that is initialized already keeps its instance: the call
  /// returns that handle, as the native SDKs do, and a [config] that differs from
  /// the one it was made with is logged (`already_initialized`) and not applied. The native init goes on after the handle is back; its outcome is
  /// [PersonalizationSdk.ready].
  static PersonalizationSdk initialize(REES46Config config) =>
      _instance._initialize(config);

  /// Registers [configs] without initializing them. Initialization happens
  /// lazily on the first [getInstance] for a shop — the region case, where only
  /// the current region is needed. Pass [eagerInit] = true to initialize every
  /// shop up front — the super-shop case, where instances must stay consistent.
  static void registerShops(
    List<REES46Config> configs, {
    bool eagerInit = false,
  }) => _instance._registerShops(configs, eagerInit: eagerInit);

  /// Returns the SDK instance for [shopId], initializing a pending registration
  /// on first use. With no [shopId], returns the single instance when exactly
  /// one shop is registered.
  ///
  /// Throws a [Rees46Exception] (contract `Rees46Error`): an
  /// [AmbiguousShopException] (`ambiguousShop`) when [shopId] is null and more
  /// than one shop is registered; an [UnknownShopIdException] (`unknownShop`)
  /// when the shop is unknown.
  static PersonalizationSdk getInstance([String? shopId]) =>
      _instance._getInstance(shopId);

  /// True when an instance is available for [shopId] — or, with no [shopId],
  /// when exactly one shop is initialized so the default is unambiguous. A
  /// pending (registered-but-not-initialized) shop is not counted as initialized.
  static bool isInitialized([String? shopId]) =>
      _instance._isInitialized(shopId);

  /// Routes a push to the shop it belongs to (the payload's `shop_id`) and tracks
  /// [event] for it via the native `REES46.handlePush`, then fires that shop's
  /// registered push callbacks. Call this from a host that owns its messaging
  /// service.
  ///
  /// Resolution mirrors [getInstance] (live wins over pending; a single
  /// registered shop resolves with no `shop_id`) but **drops** instead of
  /// throwing: an unknown shop, or an absent `shop_id` while several shops are
  /// registered, is not delivered to the wrong one. A pending shop is
  /// materialized so it has a live instance to track on.
  ///
  /// Returns the shop id the push routed to, or `null` if it was dropped.
  static Future<String?> handlePush(
    Map<String, String> payload,
    PushEvent event,
  ) => _instance._handlePush(payload, event);

  /// Takes the server popups of every shop instead of the SDK showing them — one
  /// handler for an app with several shops. A shop's own
  /// [PersonalizationSdk.onPopup] wins over it; otherwise it works the same.
  ///
  /// [InAppPopup.shopId] tells the shop a popup came for. Show or report it through
  /// that shop's handle, so it counts for the right shop:
  /// `REES46.getInstance(popup.shopId).presentPopup(popup)`.
  static void Function(InAppPopup popup)? get onPopup =>
      PopupPresenter.sharedOnPopup;

  static set onPopup(void Function(InAppPopup popup)? handler) =>
      PopupPresenter.sharedOnPopup = handler;

  /// The app's callbacks on the pushes of every shop: [PushPayload.shopId] tells the
  /// shop. A shop's own callback of an event (`notifications.setCallbacks`) wins
  /// over the one here. Replaces the callbacks set before; null clears them.
  static void setPushCallbacks(PushCallbacks? callbacks) =>
      NativeEvents.instance.sharedPushCallbacks = callbacks;

  /// The app's receiver of the SDK's log messages, of every shop: each message
  /// that passes its shop's `logLevel` — the native SDKs' and those of the SDK's
  /// own Dart code, under the code of their area — for example to forward it to
  /// the app's crash reporter. Messages carry no personal data. An exception the
  /// handler throws is caught. Replaces the handler set before; null removes it.
  static void setLogHandler(void Function(SdkLogMessage message)? handler) {
    SdkLogs.handler = handler;
    pigeon.PersonalizationHostApi()
        .setLogForwarding(handler != null)
        .catchError((Object error) {
          debugPrint('REES46: setLogHandler — $error');
        });
  }

  /// Listens to the SDK's events of stories, popups and games — to forward them to the
  /// app's analytics, AppMetrica for example ([SdkEvent] lists the types and their
  /// params). [source] picks one source (`null` — all of them). The same listener of
  /// the same source is added once. The listener is called on the main isolate, as
  /// the event happens; an exception it throws goes to the SDK's log and breaks
  /// nothing. Listening may start before the init: the events come whenever a story,
  /// a popup or a game is shown. Returns the unsubscribe.
  ///
  /// ```dart
  /// REES46.addEventListener(
  ///   (event) => AppMetrica.reportEventWithMap(
  ///     '${event.source.wire}_${event.type}',
  ///     event.toJson(),
  ///   ),
  ///   source: SdkEventSource.stories,
  /// );
  /// ```
  static VoidCallback addEventListener(
    SdkEventListener listener, {
    SdkEventSource? source,
  }) => SdkEvents.add(listener, source: source);

  /// Stops [listener] listening to [source] (`null` — the listening to all sources).
  static void removeEventListener(
    SdkEventListener listener, {
    SdkEventSource? source,
  }) => SdkEvents.remove(listener, source: source);

  /// The SDK's events of [source] (`null` — all sources) as a broadcast stream, as
  /// [addEventListener] gets them; they come asynchronously. Cancel the subscription
  /// to stop.
  static Stream<SdkEvent> events([SdkEventSource? source]) =>
      SdkEvents.stream(source);

  /// Shops that are live (initialized), sorted.
  static List<String> get liveShopIds => _instance._live.keys.toList()..sort();

  /// Shops registered lazily and not yet initialized, sorted.
  static List<String> get pendingShopIds =>
      _instance._pending.keys.toList()..sort();

  // ---------------------------------------------------------------------------
  // Instance implementation
  // ---------------------------------------------------------------------------

  PersonalizationSdk _initialize(REES46Config config) {
    final shopId = config.shopId;
    _pending.remove(shopId);
    // One instance per shop, as natively: a second handle would share the native
    // instance, and releasing either would stop it under the other.
    final live = _live[shopId];
    if (live != null) {
      if (!_sameConfig(_configs[shopId], config)) {
        debugPrint(
          'REES46: invalid_config (already_initialized): shop $shopId is '
          'initialized already with another configuration; the instance is kept',
        );
      }
      return live;
    }
    final sdk = _factory(config);
    _live[shopId] = sdk;
    _configs[shopId] = config;
    // A released handle leaves the registry; the shop can be initialized again.
    HandleReleases.listen(sdk, () {
      if (identical(_live[shopId], sdk)) {
        _live.remove(shopId);
        _configs.remove(shopId);
      }
    });
    return sdk;
  }

  static bool _sameConfig(REES46Config? a, REES46Config b) =>
      a != null &&
      a.apiDomain == b.apiDomain &&
      a.appDomain == b.appDomain &&
      a.stream == b.stream &&
      a.deviceId == b.deviceId &&
      // ignore: deprecated_member_use_from_same_package
      a.enableLogs == b.enableLogs &&
      a.logLevel == b.logLevel &&
      a.autoSendPushToken == b.autoSendPushToken &&
      a.sendAdvertisingId == b.sendAdvertisingId &&
      a.enableAutoPopupPresentation == b.enableAutoPopupPresentation &&
      a.needReInitialization == b.needReInitialization &&
      a.storageKey == b.storageKey;

  void _registerShops(List<REES46Config> configs, {required bool eagerInit}) {
    for (final config in configs) {
      if (eagerInit) {
        _initialize(config);
      } else {
        _pending[config.shopId] = config;
      }
    }
  }

  PersonalizationSdk _getInstance(String? shopId) {
    final resolution = InstanceResolver.resolve(
      requestedShopId: shopId,
      liveShopIds: _live.keys.toSet(),
      pendingShopIds: _pending.keys.toSet(),
    );
    return switch (resolution) {
      ExistingResolution(:final shopId) =>
        _live[shopId] ?? (throw UnknownShopIdException(shopId)),
      PendingResolution(:final shopId) => _materialize(shopId),
      NotRegisteredResolution() => throw UnknownShopIdException(shopId),
      AmbiguousResolution() => throw AmbiguousShopException(
        _registeredShopIds(),
      ),
    };
  }

  bool _isInitialized(String? shopId) =>
      shopId != null ? _live.containsKey(shopId) : _live.length == 1;

  static const String _shopIdKey = 'shop_id';

  Future<String?> _handlePush(
    Map<String, String> payload,
    PushEvent event,
  ) async {
    final resolution = InstanceResolver.resolve(
      requestedShopId: payload[_shopIdKey],
      liveShopIds: _live.keys.toSet(),
      pendingShopIds: _pending.keys.toSet(),
    );
    final PersonalizationSdk sdk;
    switch (resolution) {
      case ExistingResolution(:final shopId):
        sdk = _live[shopId]!;
      case PendingResolution(:final shopId):
        // Materialize so native has a live instance to track on.
        sdk = _materialize(shopId);
      case NotRegisteredResolution():
      case AmbiguousResolution():
        return null; // drop — unknown shop, or ambiguous (no shop_id, several live)
    }
    await sdk.handlePush(payload, event);
    sdk.dispatchInboundPush(event, payload);
    return sdk.shopId;
  }

  /// Initializes a pending registration for [shopId]. If the registration is
  /// gone (materialized by a concurrent caller), falls back to the live map.
  PersonalizationSdk _materialize(String shopId) {
    final config = _pending.remove(shopId);
    if (config != null) {
      return _initialize(config);
    }
    return _live[shopId] ?? (throw UnknownShopIdException(shopId));
  }

  List<String> _registeredShopIds() =>
      <String>{..._live.keys, ..._pending.keys}.toList()..sort();

  // ---------------------------------------------------------------------------
  // Test hooks
  // ---------------------------------------------------------------------------

  /// Test-only: overrides the factory that builds/initializes instances so shop
  /// resolution can be exercised without touching native or Pigeon.
  @visibleForTesting
  static set debugFactory(REES46SdkFactory factory) =>
      _instance._factory = factory;

  /// Test-only: drops all live and pending registrations and the popup handler,
  /// and restores the default factory.
  @visibleForTesting
  static void reset() {
    _instance._live.clear();
    _instance._pending.clear();
    _instance._configs.clear();
    _instance._factory = _defaultFactory;
    PopupPresenter.sharedOnPopup = null;
    NativeEvents.instance.reset();
  }
}
