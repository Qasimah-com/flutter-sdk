/// The checkout could not be presented.
///
/// Codes: `no_activity`, `no_browser`, `no_view_controller`, `busy`,
/// `invalid_url`, `unsupported_presentation`, `unsupported_platform`.
class CheckoutException implements Exception {
  const CheckoutException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => 'CheckoutException($code): $message';
}
