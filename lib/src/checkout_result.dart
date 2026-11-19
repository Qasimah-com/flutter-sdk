import 'package:flutter/foundation.dart';

/// Outcome of a checkout, parsed from the merchant return URL.
///
/// A [CheckoutSuccess] is a navigation, not a proof of payment: confirm the
/// order with your own server (`GET /merchant/orders/{orderId}`) before
/// treating it as paid.
@immutable
sealed class CheckoutResult {
  const CheckoutResult({this.orderId, this.orderReferenceId});

  /// The Qasimha order id, when the return URL carried one.
  final String? orderId;

  /// The merchant's own reference, when the return URL carried one.
  final String? orderReferenceId;
}

/// The checkout reached the success URL with `status=confirmed`.
final class CheckoutSuccess extends CheckoutResult {
  const CheckoutSuccess({required String orderId, super.orderReferenceId})
    : super(orderId: orderId);

  @override
  String get orderId => super.orderId!;

  @override
  bool operator ==(Object other) =>
      other is CheckoutSuccess &&
      other.orderId == orderId &&
      other.orderReferenceId == orderReferenceId;

  @override
  int get hashCode => Object.hash(orderId, orderReferenceId);

  @override
  String toString() =>
      'CheckoutSuccess(orderId: $orderId, orderReferenceId: $orderReferenceId)';
}

/// The checkout ended without a payment.
///
/// [status] is `declined`, `expired` or `failed` from the hosted checkout;
/// `unknown` when the return URL carried no recognised status; `malformed`
/// when it claimed `confirmed` without an order id.
final class CheckoutFailure extends CheckoutResult {
  const CheckoutFailure({
    required this.status,
    super.orderId,
    super.orderReferenceId,
  });

  final String status;

  @override
  bool operator ==(Object other) =>
      other is CheckoutFailure &&
      other.status == status &&
      other.orderId == orderId &&
      other.orderReferenceId == orderReferenceId;

  @override
  int get hashCode => Object.hash(status, orderId, orderReferenceId);

  @override
  String toString() =>
      'CheckoutFailure(status: $status, orderId: $orderId, '
      'orderReferenceId: $orderReferenceId)';
}

/// The shopper cancelled, or dismissed the browser sheet.
///
/// The order, when one exists, is left awaiting checkout and expires on its
/// own; the merchant may cancel it through the API.
final class CheckoutCancelled extends CheckoutResult {
  const CheckoutCancelled({super.orderId, super.orderReferenceId});

  @override
  bool operator ==(Object other) =>
      other is CheckoutCancelled &&
      other.orderId == orderId &&
      other.orderReferenceId == orderReferenceId;

  @override
  int get hashCode => Object.hash(orderId, orderReferenceId);

  @override
  String toString() =>
      'CheckoutCancelled(orderId: $orderId, '
      'orderReferenceId: $orderReferenceId)';
}
