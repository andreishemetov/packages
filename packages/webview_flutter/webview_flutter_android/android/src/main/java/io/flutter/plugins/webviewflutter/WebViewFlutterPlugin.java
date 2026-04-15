// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package io.flutter.plugins.webviewflutter;

import androidx.webkit.ProxyConfig;
import androidx.webkit.ProxyController;
import androidx.webkit.WebViewFeature;
import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.embedding.engine.plugins.activity.ActivityAware;
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import java.util.List;

/**
 * Java platform implementation of the webview_flutter plugin.
 *
 * <p>Register this in an add to app scenario to gracefully handle activity and context changes.
 */
public class WebViewFlutterPlugin
    implements FlutterPlugin, ActivityAware, MethodChannel.MethodCallHandler {
  private static final String WEBVIEW_PROXY_CHANNEL =
      "plugins.flutter.io/webview_flutter_android/proxy";
  private FlutterPluginBinding pluginBinding;
  private ProxyApiRegistrar proxyApiRegistrar;
  private MethodChannel webViewProxyMethodChannel;

  /**
   * Add an instance of this to {@link io.flutter.embedding.engine.plugins.PluginRegistry} to
   * register it.
   *
   * <p>Registration should eventually be handled automatically by v2 of the
   * GeneratedPluginRegistrant. https://github.com/flutter/flutter/issues/42694
   */
  public WebViewFlutterPlugin() {}

  @Override
  public void onAttachedToEngine(@NonNull FlutterPluginBinding binding) {
    pluginBinding = binding;

    proxyApiRegistrar =
        new ProxyApiRegistrar(
            binding.getBinaryMessenger(),
            binding.getApplicationContext(),
            new FlutterAssetManager.PluginBindingFlutterAssetManager(
                binding.getApplicationContext().getAssets(), binding.getFlutterAssets()));

    binding
        .getPlatformViewRegistry()
        .registerViewFactory(
            "plugins.flutter.io/webview",
            new FlutterViewFactory(proxyApiRegistrar.getInstanceManager()));

    webViewProxyMethodChannel = new MethodChannel(binding.getBinaryMessenger(), WEBVIEW_PROXY_CHANNEL);
    webViewProxyMethodChannel.setMethodCallHandler(this);

    proxyApiRegistrar.setUp();
  }

  @Override
  public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
    if (webViewProxyMethodChannel != null) {
      webViewProxyMethodChannel.setMethodCallHandler(null);
      webViewProxyMethodChannel = null;
    }

    if (proxyApiRegistrar != null) {
      proxyApiRegistrar.tearDown();
      proxyApiRegistrar.getInstanceManager().stopFinalizationListener();
      proxyApiRegistrar = null;
    }
  }

  @Override
  public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
    try {
      switch (call.method) {
        case "setProxy":
          handleSetProxy(call, result);
          return;
        case "clearProxy":
          handleClearProxy(result);
          return;
        default:
          result.notImplemented();
      }
    } catch (Exception exception) {
      result.error("WEBVIEW_PROXY_ERROR", exception.getMessage(), null);
    }
  }

  private void handleSetProxy(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
    if (!WebViewFeature.isFeatureSupported(WebViewFeature.PROXY_OVERRIDE)) {
      result.error(
          "WEBVIEW_PROXY_UNSUPPORTED",
          "WebView proxy override is not supported on this device/WebView version.",
          null);
      return;
    }

    final String host = call.argument("host");
    final Number portNumber = call.argument("port");
    final String schemeArgument = call.argument("scheme");
    @SuppressWarnings("unchecked")
    final List<String> bypassRules = call.argument("bypassRules");

    if (host == null || host.isEmpty() || portNumber == null) {
      result.error("WEBVIEW_PROXY_INVALID_ARGUMENTS", "host and port are required.", null);
      return;
    }

    final int port = portNumber.intValue();
    if (port <= 0) {
      result.error("WEBVIEW_PROXY_INVALID_ARGUMENTS", "port must be greater than 0.", null);
      return;
    }

    final String scheme = (schemeArgument == null || schemeArgument.isEmpty()) ? "http" : schemeArgument;
    final ProxyConfig.Builder builder = new ProxyConfig.Builder();
    builder.addProxyRule(scheme + "://" + host + ":" + port);
    if (bypassRules != null) {
      for (String rule : bypassRules) {
        if (rule != null && !rule.isEmpty()) {
          builder.addBypassRule(rule);
        }
      }
    }

    ProxyController.getInstance().setProxyOverride(
        builder.build(),
        Runnable::run,
        () -> result.success(null));
  }

  private void handleClearProxy(@NonNull MethodChannel.Result result) {
    if (!WebViewFeature.isFeatureSupported(WebViewFeature.PROXY_OVERRIDE)) {
      result.success(null);
      return;
    }
    ProxyController.getInstance()
        .clearProxyOverride(
            Runnable::run,
            () -> result.success(null));
  }

  @Override
  public void onAttachedToActivity(@NonNull ActivityPluginBinding activityPluginBinding) {
    if (proxyApiRegistrar != null) {
      proxyApiRegistrar.setContext(activityPluginBinding.getActivity());
    }
  }

  @Override
  public void onDetachedFromActivityForConfigChanges() {
    proxyApiRegistrar.setContext(pluginBinding.getApplicationContext());
  }

  @Override
  public void onReattachedToActivityForConfigChanges(
      @NonNull ActivityPluginBinding activityPluginBinding) {
    proxyApiRegistrar.setContext(activityPluginBinding.getActivity());
  }

  @Override
  public void onDetachedFromActivity() {
    proxyApiRegistrar.setContext(pluginBinding.getApplicationContext());
  }

  /** Maintains instances used to communicate with the corresponding objects in Dart. */
  @Nullable
  public AndroidWebkitLibraryPigeonInstanceManager getInstanceManager() {
    return proxyApiRegistrar.getInstanceManager();
  }
}
