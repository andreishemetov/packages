// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';

/// Proxy configuration for WebView network requests.
@immutable
class WebViewProxySettings {
  /// Creates proxy settings for WebView requests.
  const WebViewProxySettings({
    required this.host,
    required this.port,
    this.scheme = 'http',
    this.bypassRules = const <String>[],
  });

  /// Proxy host.
  final String host;

  /// Proxy port.
  final int port;

  /// Proxy scheme.
  ///
  /// Defaults to `http`.
  final String scheme;

  /// Optional list of bypass rules.
  ///
  /// Example values include domain patterns like `*.example.com`.
  final List<String> bypassRules;
}
