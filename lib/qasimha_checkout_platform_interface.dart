import 'package:flutter/foundation.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'qasimha_checkout_method_channel.dart';
import 'src/checkout_options.dart' show Presentation;

/// Receives a return URL from the native layer; returns whether it was
/// consumed by a pending checkout.
typedef ReturnHandler = bool Function(Uri uri);

/// What the native layer needs to present a checkout.
@immutable
class OpenRequest {
  const OpenRequest({
    required this.url,
    required this.presentation,
    required this.language,
    this.callbackScheme,
    this.callbackHost,
    this.callbackPath,
  });

  final Uri url;
  final Presentation presentation;
  final String language;

  /// The custom scheme of the merchant return URLs, when they use one.
  final String? callbackScheme;

  /// Host and path of the `https` success URL, for iOS 17.4+
  /// `ASWebAuthenticationSession` callbacks.
  final String? callbackHost;
  final String? callbackPath;

  Map<String, Object?> toMap() => <String, Object?>{
    'url': url.toString(),
    'presentation': presentation.name,
    'language': language,
    'callbackScheme': callbackScheme,
    'callbackHost': callbackHost,
    'callbackPath': callbackPath,
  };
}

abstract class QasimhaCheckoutPlatform extends PlatformInterface {
  QasimhaCheckoutPlatform() : super(token: _token);

  static final Object _token = Object();

  static QasimhaCheckoutPlatform _instance = MethodChannelQasimhaCheckout();

  static QasimhaCheckoutPlatform get instance => _instance;

  static set instance(QasimhaCheckoutPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  /// Presents the checkout. Completes when the presentation has ended:
  /// dismissed by the user, closed after an accepted return, or [close]d.
  Future<void> open(OpenRequest request) {
    throw UnimplementedError('open() has not been implemented.');
  }

  /// Dismisses the presentation, if one is showing. Safe to call twice.
  Future<void> close() {
    throw UnimplementedError('close() has not been implemented.');
  }

  /// Installs the handler the native layer calls with return URLs it receives.
  void setReturnHandler(ReturnHandler? handler) {
    throw UnimplementedError('setReturnHandler() has not been implemented.');
  }
}
