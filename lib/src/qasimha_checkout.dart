import 'dart:async';

import 'package:flutter/services.dart';

import '../qasimha_checkout_platform_interface.dart';
import 'checkout_exception.dart';
import 'checkout_options.dart';
import 'checkout_result.dart';
import 'return_url.dart';

class _Pending {
  _Pending(this.options);

  final CheckoutOptions options;
  final Completer<CheckoutResult> completer = Completer<CheckoutResult>();
}

/// Presents the hosted checkout and reports how it ended.
class QasimhaCheckout {
  QasimhaCheckout._();

  static _Pending? _pending;

  /// Opens [CheckoutOptions.paymentUrl] and completes when the checkout
  /// navigates to one of the merchant URLs or the shopper dismisses it.
  ///
  /// Throws [ArgumentError] for invalid options, [StateError] when a checkout
  /// is already in progress and [CheckoutException] when the platform cannot
  /// present it.
  static Future<CheckoutResult> start(CheckoutOptions options) async {
    validateOptions(options);
    if (_pending != null) {
      throw StateError('A Qasimha checkout is already in progress.');
    }
    final pending = _Pending(options);
    _pending = pending;
    final platform = QasimhaCheckoutPlatform.instance;
    platform.setReturnHandler(handleReturn);
    try {
      await platform.open(_request(options));
    } on PlatformException catch (e) {
      if (!pending.completer.isCompleted) {
        throw CheckoutException(e.code, e.message ?? e.code);
      }
    } on MissingPluginException {
      if (!pending.completer.isCompleted) {
        throw const CheckoutException(
          'unsupported_platform',
          'qasimha_checkout runs on Android and iOS only.',
        );
      }
    } finally {
      _pending = null;
      platform.setReturnHandler(null);
    }
    if (!pending.completer.isCompleted) {
      pending.completer.complete(const CheckoutCancelled());
    }
    return pending.completer.future;
  }

  /// Hands a return link received by the app to the pending checkout.
  ///
  /// Returns true when [uri] matched one of its merchant URLs, in which case
  /// the presentation is closed and [start] completes. Returns false when no
  /// checkout is pending or the link is not a Qasimha return, so the app can
  /// route it itself. The plugin receives return links on its own in the
  /// standard setups; see the README for when to call this.
  static bool handleReturn(Uri uri) {
    final pending = _pending;
    if (pending == null || pending.completer.isCompleted) return false;
    final result = parseReturnUrl(uri, pending.options.merchantUrl);
    if (result == null) return false;
    pending.completer.complete(result);
    unawaited(_closeQuietly());
    return true;
  }

  static Future<void> _closeQuietly() async {
    try {
      await QasimhaCheckoutPlatform.instance.close();
    } catch (_) {}
  }

  static OpenRequest _request(CheckoutOptions options) {
    final success = options.merchantUrl.success;
    final custom = isCustomScheme(success);
    return OpenRequest(
      url: _withLanguage(options.paymentUrl, options.language),
      presentation: options.presentation,
      language: options.language,
      callbackScheme: custom ? success.scheme : null,
      callbackHost: custom ? null : success.host,
      callbackPath: custom ? null : success.path,
    );
  }

  static Uri _withLanguage(Uri url, String language) {
    if (url.queryParametersAll.containsKey('lang')) return url;
    return url.replace(
      queryParameters: <String, dynamic>{
        ...url.queryParametersAll,
        'lang': language,
      },
    );
  }
}
