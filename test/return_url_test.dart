import 'package:flutter_test/flutter_test.dart';
import 'package:qasimha_checkout/qasimha_checkout.dart';

void main() {
  final merchant = MerchantUrl(
    success: Uri.parse('https://shop.example/qasimha/return?order=1001'),
    failure: Uri.parse('https://shop.example/qasimha/return?order=1001'),
    cancel: Uri.parse('https://shop.example/cart'),
  );
  final custom = MerchantUrl(
    success: Uri.parse('myshop://qasimha/return'),
    failure: Uri.parse('myshop://qasimha/return'),
    cancel: Uri.parse('myshop://qasimha/cancel'),
  );
  const orderId = '9b2f2a0e-4c9e-4a55-9d2f-0a1b2c3d4e5f';

  group('matchReturnUrl', () {
    test('matches scheme, host and path and ignores the query', () {
      final uri = Uri.parse(
        'https://shop.example/qasimha/return?order=1001&orderId=$orderId&status=confirmed',
      );
      expect(matchReturnUrl(uri, merchant), ReturnKind.success);
    });

    test('matches the cancel URL', () {
      final uri = Uri.parse(
        'https://shop.example/cart?orderId=$orderId&status=cancelled',
      );
      expect(matchReturnUrl(uri, merchant), ReturnKind.cancel);
    });

    test('is a prefix match on path segments', () {
      expect(
        matchReturnUrl(
          Uri.parse('https://shop.example/qasimha/return/'),
          merchant,
        ),
        ReturnKind.success,
      );
      expect(
        matchReturnUrl(
          Uri.parse('https://shop.example/qasimha/return/x?a=1'),
          merchant,
        ),
        ReturnKind.success,
      );
      expect(
        matchReturnUrl(
          Uri.parse('https://shop.example/qasimha/returned'),
          merchant,
        ),
        isNull,
      );
    });

    test('rejects other hosts, schemes, ports and paths', () {
      expect(
        matchReturnUrl(
          Uri.parse('https://evil.example/qasimha/return'),
          merchant,
        ),
        isNull,
      );
      expect(
        matchReturnUrl(
          Uri.parse('http://shop.example/qasimha/return'),
          merchant,
        ),
        isNull,
      );
      expect(
        matchReturnUrl(
          Uri.parse('https://shop.example:8443/qasimha/return'),
          merchant,
        ),
        isNull,
      );
      expect(
        matchReturnUrl(Uri.parse('https://shop.example/other'), merchant),
        isNull,
      );
      expect(
        matchReturnUrl(
          Uri.parse('https://shop.example.evil/qasimha/return'),
          merchant,
        ),
        isNull,
      );
    });

    test('a host-only merchant URL matches any path on that host', () {
      final m = MerchantUrl(
        success: Uri.parse('https://shop.example'),
        failure: Uri.parse('https://shop.example/'),
      );
      expect(
        matchReturnUrl(Uri.parse('https://shop.example/?status=confirmed'), m),
        ReturnKind.success,
      );
    });

    test('matches custom schemes', () {
      expect(
        matchReturnUrl(
          Uri.parse('myshop://qasimha/return?orderId=$orderId&status=declined'),
          custom,
        ),
        ReturnKind.success,
      );
      expect(
        matchReturnUrl(
          Uri.parse('myshop://qasimha/cancel?status=cancelled'),
          custom,
        ),
        ReturnKind.cancel,
      );
      expect(
        matchReturnUrl(Uri.parse('other://qasimha/return'), custom),
        isNull,
      );
    });

    test('scheme and host are case-insensitive, the path is not', () {
      expect(
        matchReturnUrl(
          Uri.parse('HTTPS://SHOP.EXAMPLE/qasimha/return'),
          merchant,
        ),
        ReturnKind.success,
      );
      expect(
        matchReturnUrl(
          Uri.parse('https://shop.example/Qasimha/Return'),
          merchant,
        ),
        isNull,
      );
    });
  });

  group('parseReturnUrl', () {
    test('confirmed with an order id is a success and decodes the reference', () {
      final uri = Uri.parse(
        'https://shop.example/qasimha/return?order=1001&orderId=$orderId&orderReferenceId=ORD%201001%2FA&status=confirmed',
      );
      expect(
        parseReturnUrl(uri, merchant),
        const CheckoutSuccess(orderId: orderId, orderReferenceId: 'ORD 1001/A'),
      );
    });

    test('declined, expired and failed are failures with the status', () {
      for (final status in ['declined', 'expired', 'failed']) {
        final uri = Uri.parse(
          'https://shop.example/qasimha/return?order=1001&orderId=$orderId&orderReferenceId=R1&status=$status',
        );
        expect(
          parseReturnUrl(uri, merchant),
          CheckoutFailure(
            status: status,
            orderId: orderId,
            orderReferenceId: 'R1',
          ),
        );
      }
    });

    test('cancelled keeps the order id so the app can void it', () {
      final uri = Uri.parse(
        'https://shop.example/cart?orderId=$orderId&orderReferenceId=R1&status=cancelled',
      );
      expect(
        parseReturnUrl(uri, merchant),
        const CheckoutCancelled(orderId: orderId, orderReferenceId: 'R1'),
      );
    });

    test('status decides, the matched URL only breaks ties', () {
      expect(
        parseReturnUrl(
          Uri.parse(
            'https://shop.example/cart?orderId=$orderId&status=confirmed',
          ),
          merchant,
        ),
        const CheckoutSuccess(orderId: orderId),
      );
      expect(
        parseReturnUrl(
          Uri.parse(
            'https://shop.example/qasimha/return?orderId=$orderId&status=declined',
          ),
          merchant,
        ),
        const CheckoutFailure(status: 'declined', orderId: orderId),
      );
      expect(
        parseReturnUrl(Uri.parse('https://shop.example/cart'), merchant),
        const CheckoutCancelled(),
      );
      expect(
        parseReturnUrl(
          Uri.parse('https://shop.example/qasimha/return?order=1001'),
          merchant,
        ),
        const CheckoutFailure(status: 'unknown'),
      );
    });

    test('never succeeds without an order id', () {
      expect(
        parseReturnUrl(
          Uri.parse(
            'https://shop.example/qasimha/return?status=confirmed&orderId=%20',
          ),
          merchant,
        ),
        const CheckoutFailure(status: 'malformed'),
      );
    });

    test('unknown statuses are failures carrying the status', () {
      expect(
        parseReturnUrl(
          Uri.parse(
            'https://shop.example/qasimha/return?orderId=$orderId&status=weird',
          ),
          merchant,
        ),
        const CheckoutFailure(status: 'weird', orderId: orderId),
      );
    });

    test('status is case-insensitive', () {
      expect(
        parseReturnUrl(
          Uri.parse(
            'https://shop.example/qasimha/return?orderId=$orderId&status=Confirmed',
          ),
          merchant,
        ),
        const CheckoutSuccess(orderId: orderId),
      );
    });

    test('custom-scheme returns parse the same way', () {
      expect(
        parseReturnUrl(
          Uri.parse(
            'myshop://qasimha/return?orderId=$orderId&orderReferenceId=R1&status=confirmed',
          ),
          custom,
        ),
        const CheckoutSuccess(orderId: orderId, orderReferenceId: 'R1'),
      );
      expect(
        parseReturnUrl(
          Uri.parse('myshop://qasimha/return?orderId=$orderId&status=expired'),
          custom,
        ),
        const CheckoutFailure(status: 'expired', orderId: orderId),
      );
    });

    test('a non-matching URL is null', () {
      expect(
        parseReturnUrl(
          Uri.parse('https://evil.example/qasimha/return?status=confirmed'),
          merchant,
        ),
        isNull,
      );
      expect(
        parseReturnUrl(Uri.parse('https://shop.example/account'), merchant),
        isNull,
      );
    });

    test('a malformed query does not throw', () {
      final uri = Uri.parse(
        'https://shop.example/qasimha/return?orderId=%E0%A4%A&status=confirmed',
      );
      expect(
        parseReturnUrl(uri, merchant),
        const CheckoutFailure(status: 'unknown'),
      );
    });
  });
}
