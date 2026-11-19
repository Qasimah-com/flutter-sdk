import 'package:flutter/foundation.dart';

/// How the hosted checkout is presented.
enum Presentation {
  /// Android Custom Tabs, iOS `SFSafariViewController`. The default.
  systemBrowser,

  /// iOS `ASWebAuthenticationSession`; on Android the same as [systemBrowser].
  ///
  /// Needs a custom-scheme [MerchantUrl] on iOS below 17.4. With `https`
  /// return URLs, success, failure and cancel must share host and path.
  webAuthenticationSession,
}

/// The merchant's return URLs, the same values sent to the API when the
/// checkout session was created.
@immutable
class MerchantUrl {
  const MerchantUrl({required this.success, required this.failure, Uri? cancel})
    : cancel = cancel ?? failure;

  final Uri success;
  final Uri failure;

  /// Defaults to [failure].
  final Uri cancel;

  @override
  bool operator ==(Object other) =>
      other is MerchantUrl &&
      other.success == success &&
      other.failure == failure &&
      other.cancel == cancel;

  @override
  int get hashCode => Object.hash(success, failure, cancel);

  @override
  String toString() =>
      'MerchantUrl(success: $success, failure: $failure, cancel: $cancel)';
}

/// What [QasimhaCheckout.start] needs: the `paymentUrl` the merchant server
/// received when it created the session, and the return URLs it registered.
@immutable
class CheckoutOptions {
  const CheckoutOptions({
    required this.paymentUrl,
    required this.merchantUrl,
    this.presentation = Presentation.systemBrowser,
    this.language = 'ar',
  });

  final Uri paymentUrl;
  final MerchantUrl merchantUrl;
  final Presentation presentation;

  /// `ar` or `en`. Appended to [paymentUrl] as `lang` unless already present.
  final String language;

  @override
  String toString() =>
      'CheckoutOptions(paymentUrl: $paymentUrl, merchantUrl: $merchantUrl, '
      'presentation: ${presentation.name}, language: $language)';
}
