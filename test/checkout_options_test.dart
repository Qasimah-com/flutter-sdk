import 'package:flutter_test/flutter_test.dart';
import 'package:qasimha_checkout/qasimha_checkout.dart';

void main() {
  final pay = Uri.parse('https://checkout.example/pay/abc');
  final https = Uri.parse('https://shop.example/qasimha/return');

  CheckoutOptions options({
    Uri? paymentUrl,
    Uri? success,
    Uri? failure,
    Uri? cancel,
    Presentation presentation = Presentation.systemBrowser,
    String language = 'ar',
  }) => CheckoutOptions(
    paymentUrl: paymentUrl ?? pay,
    merchantUrl: MerchantUrl(
      success: success ?? https,
      failure: failure ?? https,
      cancel: cancel,
    ),
    presentation: presentation,
    language: language,
  );

  Matcher argumentNamed(String name) =>
      isA<ArgumentError>().having((e) => e.name, 'name', name);

  test('https everywhere passes', () {
    expect(() => validateOptions(options()), returnsNormally);
  });

  test('cancel defaults to failure', () {
    final m = MerchantUrl(
      success: https,
      failure: Uri.parse('https://shop.example/failed'),
    );
    expect(m.cancel, Uri.parse('https://shop.example/failed'));
  });

  group('paymentUrl', () {
    test('accepts http on localhost and 127.0.0.1', () {
      expect(
        () => validateOptions(
          options(paymentUrl: Uri.parse('http://localhost:5000/pay/x')),
        ),
        returnsNormally,
      );
      expect(
        () => validateOptions(
          options(paymentUrl: Uri.parse('http://127.0.0.1/pay/x')),
        ),
        returnsNormally,
      );
    });

    test('rejects http elsewhere, custom schemes and relative URLs', () {
      expect(
        () => validateOptions(
          options(paymentUrl: Uri.parse('http://checkout.example/pay/x')),
        ),
        throwsA(argumentNamed('paymentUrl')),
      );
      expect(
        () => validateOptions(options(paymentUrl: Uri.parse('myshop://pay'))),
        throwsA(argumentNamed('paymentUrl')),
      );
      expect(
        () => validateOptions(options(paymentUrl: Uri.parse('/pay/x'))),
        throwsA(argumentNamed('paymentUrl')),
      );
    });
  });

  group('merchantUrl', () {
    test('accepts http on localhost and 127.0.0.1', () {
      expect(
        () => validateOptions(
          options(success: Uri.parse('http://localhost:3000/return')),
        ),
        returnsNormally,
      );
      expect(
        () => validateOptions(
          options(failure: Uri.parse('http://127.0.0.1/return')),
        ),
        returnsNormally,
      );
    });

    test('rejects http on other hosts and names the field', () {
      expect(
        () => validateOptions(
          options(failure: Uri.parse('http://shop.example/return')),
        ),
        throwsA(argumentNamed('merchantUrl.failure')),
      );
      expect(
        () => validateOptions(
          options(cancel: Uri.parse('http://shop.example/cart')),
        ),
        throwsA(argumentNamed('merchantUrl.cancel')),
      );
    });

    test('accepts custom app schemes of three characters or more', () {
      expect(
        () => validateOptions(
          options(success: Uri.parse('myshop://qasimha/return')),
        ),
        returnsNormally,
      );
      expect(
        () => validateOptions(options(success: Uri.parse('abc://x'))),
        returnsNormally,
      );
      expect(
        () => validateOptions(
          options(success: Uri.parse('com.shop.app://return')),
        ),
        returnsNormally,
      );
      expect(
        () => validateOptions(options(success: Uri.parse('ab://x'))),
        throwsA(argumentNamed('merchantUrl.success')),
      );
    });

    test('rejects browser-internal schemes', () {
      for (final url in [
        'javascript:alert(1)',
        'data:text/html,x',
        'file:///etc/passwd',
        'blob:https://x/y',
        'vbscript:x',
      ]) {
        expect(
          () => validateOptions(options(success: Uri.parse(url))),
          throwsA(argumentNamed('merchantUrl.success')),
          reason: url,
        );
      }
    });

    test('rejects fragments, relative URLs and over-long URLs', () {
      expect(
        () => validateOptions(
          options(success: Uri.parse('https://shop.example/return#x')),
        ),
        throwsA(argumentNamed('merchantUrl.success')),
      );
      expect(
        () => validateOptions(options(success: Uri.parse('/return'))),
        throwsA(argumentNamed('merchantUrl.success')),
      );
      final long = Uri.parse('https://shop.example/${'a' * 1010}');
      expect(long.toString().length, greaterThan(1024));
      expect(
        () => validateOptions(options(success: long)),
        throwsA(argumentNamed('merchantUrl.success')),
      );
      expect(
        merchantUrlProblem(Uri.parse('https://shop.example/${'a' * 1000}')),
        isNull,
      );
    });

    test('problem helpers describe the rule', () {
      expect(
        merchantUrlProblem(Uri.parse('https://shop.example/return')),
        isNull,
      );
      expect(
        merchantUrlProblem(Uri.parse('http://shop.example/return')),
        contains('localhost'),
      );
      expect(paymentUrlProblem(Uri.parse('https:///x')), contains('host'));
    });
  });

  test('language must be ar or en', () {
    expect(() => validateOptions(options(language: 'en')), returnsNormally);
    expect(
      () => validateOptions(options(language: 'fr')),
      throwsA(argumentNamed('language')),
    );
  });

  group('webAuthenticationSession', () {
    test('custom scheme shared by all three URLs passes', () {
      expect(
        () => validateOptions(
          options(
            success: Uri.parse('myshop://qasimha/return'),
            failure: Uri.parse('myshop://qasimha/return'),
            cancel: Uri.parse('myshop://qasimha/cancel'),
            presentation: Presentation.webAuthenticationSession,
          ),
        ),
        returnsNormally,
      );
    });

    test('mixed schemes are rejected', () {
      expect(
        () => validateOptions(
          options(
            success: Uri.parse('myshop://qasimha/return'),
            presentation: Presentation.webAuthenticationSession,
          ),
        ),
        throwsArgumentError,
      );
    });

    test('https needs one host and path across the three URLs', () {
      expect(
        () => validateOptions(
          options(
            success: Uri.parse('https://shop.example/qasimha/return?o=1'),
            failure: Uri.parse('https://shop.example/qasimha/return?o=1&f=1'),
            cancel: Uri.parse('https://shop.example/qasimha/return/'),
            presentation: Presentation.webAuthenticationSession,
          ),
        ),
        returnsNormally,
      );
      expect(
        () => validateOptions(
          options(
            cancel: Uri.parse('https://shop.example/cart'),
            presentation: Presentation.webAuthenticationSession,
          ),
        ),
        throwsArgumentError,
      );
    });
  });
}
