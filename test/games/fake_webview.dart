// A WebView without a platform for the tests of the games container: what the page was
// given (URL, channels, scripts) and a way to talk as the page.

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

class FakeWebViewPlatform extends WebViewPlatform {
  final List<FakeWebController> controllers = <FakeWebController>[];

  FakeWebController get last => controllers.last;

  @override
  PlatformWebViewController createPlatformWebViewController(
    PlatformWebViewControllerCreationParams params,
  ) {
    final controller = FakeWebController(params);
    controllers.add(controller);
    return controller;
  }

  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(
    PlatformNavigationDelegateCreationParams params,
  ) => FakeNavigationDelegate(params);

  @override
  PlatformWebViewWidget createPlatformWebViewWidget(
    PlatformWebViewWidgetCreationParams params,
  ) => _FakeWebWidget(params);
}

class FakeWebController extends PlatformWebViewController {
  FakeWebController(super.params) : super.implementation();

  Uri? request;
  JavaScriptMode? javaScriptMode;
  FakeNavigationDelegate? delegate;
  final Map<String, JavaScriptChannelParams> channels =
      <String, JavaScriptChannelParams>{};
  final List<String> scripts = <String>[];

  /// The page posts [json] to the channel [name].
  void post(String json, {String name = 'R46GameAndroid'}) =>
      channels[name]!.onMessageReceived(JavaScriptMessage(message: json));

  /// What the page decides about a navigation to [url].
  FutureOr<NavigationDecision> navigate(String url) =>
      delegate!.onNavigationRequest!(
        NavigationRequest(url: url, isMainFrame: true),
      );

  @override
  Future<void> loadRequest(LoadRequestParams params) async =>
      request = params.uri;

  @override
  Future<void> setJavaScriptMode(JavaScriptMode javaScriptMode) async =>
      this.javaScriptMode = javaScriptMode;

  @override
  Future<void> setBackgroundColor(Color color) async {}

  @override
  Future<void> addJavaScriptChannel(JavaScriptChannelParams params) async =>
      channels[params.name] = params;

  @override
  Future<void> setPlatformNavigationDelegate(
    PlatformNavigationDelegate handler,
  ) async => delegate = handler as FakeNavigationDelegate;

  @override
  Future<void> runJavaScript(String javaScript) async =>
      scripts.add(javaScript);
}

class FakeNavigationDelegate extends PlatformNavigationDelegate {
  FakeNavigationDelegate(super.params) : super.implementation();

  NavigationRequestCallback? onNavigationRequest;

  @override
  Future<void> setOnNavigationRequest(
    NavigationRequestCallback onNavigationRequest,
  ) async => this.onNavigationRequest = onNavigationRequest;
}

class _FakeWebWidget extends PlatformWebViewWidget {
  _FakeWebWidget(super.params) : super.implementation();

  @override
  Widget build(BuildContext context) =>
      const SizedBox.expand(key: ValueKey<String>('fake-web-view'));
}
