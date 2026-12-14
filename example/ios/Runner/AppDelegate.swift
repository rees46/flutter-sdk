import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "DemoLinks") {
      DemoLinks.register(with: registrar)
    }
  }
}

/// Links in the demo scheme, any host and path: stories "Share" links,
/// `rees46flutter://<site>/?r46_stories=<code>&r46_story=<id>[&r46_slide=<id>]`, and the
/// game's, `rees46flutter://game`; and Universal Links of the site,
/// `https://<site>/?r46_stories=…`, that carry a stories campaign. Dart tells them apart
/// and hands stories links to `PersonalizationStories.handleLink`.
///
/// Universal Links need the app's associated domain (`applinks:<site>` in the entitlements)
/// and the site's `apple-app-site-association`; the demo has no site of its own, so it
/// sets neither, but the code is the one an app needs.
///
/// Gets them from the scene (Flutter's deep linking is off in Info.plist: it would push them
/// to the Navigator as routes) and hands them to Dart over `rees46_sdk_example/links`: the
/// link the app was started with on request (`getInitialLink`), later ones as `onLink`.
final class DemoLinks: NSObject, FlutterPlugin, FlutterSceneLifeCycleDelegate {
  private static let shared = DemoLinks()

  private var channel: FlutterMethodChannel?

  /// The link of the cold start, until Dart takes it.
  private var initialLink: String?

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "rees46_sdk_example/links",
      binaryMessenger: registrar.messenger()
    )
    shared.channel = channel
    channel.setMethodCallHandler { call, result in
      guard call.method == "getInitialLink" else {
        result(FlutterMethodNotImplemented)
        return
      }
      result(shared.initialLink)
      shared.initialLink = nil
    }
    registrar.addSceneDelegate(shared)
  }

  func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions?
  ) -> Bool {
    if let url = connectionOptions?.urlContexts.map(\.url).first(where: Self.isDemoLink) {
      initialLink = url.absoluteString
    } else if let url = connectionOptions?.userActivities.compactMap(Self.universalLink).first {
      // A cold start by a Universal Link.
      initialLink = url.absoluteString
    }
    return false
  }

  /// A Universal Link while the app runs.
  func scene(_ scene: UIScene, continue userActivity: NSUserActivity) -> Bool {
    guard let url = Self.universalLink(userActivity) else { return false }
    channel?.invokeMethod("onLink", arguments: url.absoluteString)
    return true
  }

  /// The `https` link of a Universal Link activity, if it carries a stories campaign.
  private static func universalLink(_ activity: NSUserActivity) -> URL? {
    guard activity.activityType == NSUserActivityTypeBrowsingWeb,
      let url = activity.webpageURL,
      url.scheme?.lowercased() == "https",
      let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
      items.contains(where: { $0.name == "r46_stories" })
    else { return nil }
    return url
  }

  func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) -> Bool {
    guard let url = URLContexts.map(\.url).first(where: Self.isDemoLink) else { return false }
    channel?.invokeMethod("onLink", arguments: url.absoluteString)
    return true
  }

  /// A link of the demo scheme, whatever its host and path.
  private static func isDemoLink(_ url: URL) -> Bool {
    url.scheme?.lowercased() == "rees46flutter"
  }
}
