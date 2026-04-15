// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#if os(iOS)
  import Flutter
#elseif os(macOS)
  import FlutterMacOS
#else
  #error("Unsupported platform.")
#endif
import Network
import WebKit

public class WebViewFlutterPlugin: NSObject, FlutterPlugin {
  private static let webViewProxyChannel = "plugins.flutter.io/webview_flutter_wkwebview/proxy"

  private var webViewProxyMethodChannel: FlutterMethodChannel?
  var proxyApiRegistrar: ProxyAPIRegistrar?

  init(binaryMessenger: FlutterBinaryMessenger) {
    proxyApiRegistrar = ProxyAPIRegistrar(
      binaryMessenger: binaryMessenger)
    proxyApiRegistrar?.setUp()
    webViewProxyMethodChannel = FlutterMethodChannel(
      name: Self.webViewProxyChannel,
      binaryMessenger: binaryMessenger)
    super.init()
    webViewProxyMethodChannel?.setMethodCallHandler { [weak self] call, result in
      self?.handleProxyMethodCall(call: call, result: result)
    }
  }

  public static func register(with registrar: FlutterPluginRegistrar) {
    #if os(iOS)
      let binaryMessenger = registrar.messenger()
    #else
      let binaryMessenger = registrar.messenger
    #endif
    let plugin = WebViewFlutterPlugin(binaryMessenger: binaryMessenger)

    let viewFactory = FlutterViewFactory(instanceManager: plugin.proxyApiRegistrar!.instanceManager)
    registrar.register(viewFactory, withId: "plugins.flutter.io/webview")
    registrar.publish(plugin)
  }

  public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
    webViewProxyMethodChannel?.setMethodCallHandler(nil)
    webViewProxyMethodChannel = nil
    proxyApiRegistrar!.ignoreCallsToDart = true
    proxyApiRegistrar!.tearDown()
    proxyApiRegistrar = nil
  }

  private func handleProxyMethodCall(call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "setProxy":
      guard let arguments = call.arguments as? [String: Any] else {
        result(
          FlutterError(
            code: "WEBVIEW_PROXY_INVALID_ARGUMENTS",
            message: "Expected map arguments for setProxy.",
            details: nil))
        return
      }
      handleSetProxy(arguments: arguments, result: result)
    case "clearProxy":
      guard let arguments = call.arguments as? [String: Any] else {
        result(
          FlutterError(
            code: "WEBVIEW_PROXY_INVALID_ARGUMENTS",
            message: "Expected map arguments for clearProxy.",
            details: nil))
        return
      }
      handleClearProxy(arguments: arguments, result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func webView(forIdentifier identifier: Int64) -> WKWebView? {
    return proxyApiRegistrar?.instanceManager.instance(forIdentifier: identifier)
  }

  private func handleSetProxy(arguments: [String: Any], result: @escaping FlutterResult) {
    guard let webViewIdentifierNumber = arguments["webViewIdentifier"] as? NSNumber,
      let host = arguments["host"] as? String,
      let port = arguments["port"] as? Int,
      !host.isEmpty,
      port > 0
    else {
      result(
        FlutterError(
          code: "WEBVIEW_PROXY_INVALID_ARGUMENTS",
          message: "webViewIdentifier, host, and port are required.",
          details: nil))
      return
    }
    let webViewIdentifier = webViewIdentifierNumber.int64Value

    guard let webView = webView(forIdentifier: webViewIdentifier) else {
      result(
        FlutterError(
          code: "WEBVIEW_PROXY_NOT_FOUND",
          message: "No WKWebView found for identifier \(webViewIdentifier).",
          details: nil))
      return
    }

    if #available(iOS 17.0, macOS 14.0, *) {
      guard let endpointPort = NWEndpoint.Port(rawValue: UInt16(port)) else {
        result(
          FlutterError(
            code: "WEBVIEW_PROXY_INVALID_ARGUMENTS",
            message: "Port value is invalid.",
            details: nil))
        return
      }

      let endpoint = NWEndpoint.hostPort(host: NWEndpoint.Host(host), port: endpointPort)
      webView.configuration.websiteDataStore.proxyConfigurations = [
        ProxyConfiguration(httpCONNECTProxy: endpoint)
      ]
      result(nil)
    } else {
      result(
        FlutterError(
          code: "WEBVIEW_PROXY_UNSUPPORTED",
          message: "WKWebView proxy configuration requires iOS 17+ or macOS 14+.",
          details: nil))
    }
  }

  private func handleClearProxy(arguments: [String: Any], result: @escaping FlutterResult) {
    guard let webViewIdentifierNumber = arguments["webViewIdentifier"] as? NSNumber else {
      result(
        FlutterError(
          code: "WEBVIEW_PROXY_INVALID_ARGUMENTS",
          message: "webViewIdentifier is required.",
          details: nil))
      return
    }
    let webViewIdentifier = webViewIdentifierNumber.int64Value

    guard let webView = webView(forIdentifier: webViewIdentifier) else {
      result(
        FlutterError(
          code: "WEBVIEW_PROXY_NOT_FOUND",
          message: "No WKWebView found for identifier \(webViewIdentifier).",
          details: nil))
      return
    }

    if #available(iOS 17.0, macOS 14.0, *) {
      webView.configuration.websiteDataStore.proxyConfigurations = []
      result(nil)
    } else {
      result(nil)
    }
  }
}
