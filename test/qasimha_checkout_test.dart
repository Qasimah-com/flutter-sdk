import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:qasimha_checkout/qasimha_checkout.dart';
import 'package:qasimha_checkout/qasimha_checkout_method_channel.dart';
import 'package:qasimha_checkout/qasimha_checkout_platform_interface.dart';

class FakePlatform
    with MockPlatformInterfaceMixin
    implements QasimhaCheckoutPlatform {
  OpenRequest? lastRequest;
  Completer<void>? presentation;
  ReturnHandler? handler;
  int closeCalls = 0;
  Object? openError;

  @override
  Future<void> open(OpenRequest request) {
    lastRequest = request;
    final error = openError;
    if (error != null) throw error;
    presentation = Completer<void>();
    return presentation!.future;
  }

  @override
  Future<void> close() async {
    closeCalls++;
    dismiss();
  }

  @override
  void setReturnHandler(ReturnHandler? handler) {
    this.handler = handler;
  }

  bool nativeReturn(String uri) => handler!(Uri.parse(uri));

  void dismiss() {
    final p = presentation;
    if (p != null && !p.isCompleted) p.complete();
  }
}

void main() {
  const orderId = '9b2f2a0e-4c9e-4a55-9d2f-0a1b2c3d4e5f';
  late FakePlatform platform;

  final options = CheckoutOptions(
    paymentUrl: Uri.parse('https://checkout.example/pay/abc?x=1'),
    merchantUrl: MerchantUrl(
      success: Uri.parse('https://shop.example/qasimha/return?order=1'),
      failure: Uri.parse('https://shop.example/qasimha/return?order=1'),
      cancel: Uri.parse('https://shop.example/cart'),
    ),
    language: 'en',
  );

  setUp(() {
    platform = FakePlatform();
    QasimhaCheckoutPlatform.instance = platform;
  });

  test('the default platform is the method channel', () {
    QasimhaCheckoutPlatform.instance = MethodChannelQasimhaCheckout();
    expect(
      QasimhaCheckoutPlatform.instance,
      isA<MethodChannelQasimhaCheckout>(),
    );
  });

  test('start appends the language and describes the https callback', () async {
    final future = QasimhaCheckout.start(options);
    await Future<void>.delayed(Duration.zero);
    final request = platform.lastRequest!;
    expect(
      request.url.toString(),
      'https://checkout.example/pay/abc?x=1&lang=en',
    );
    expect(request.presentation, Presentation.systemBrowser);
    expect(request.language, 'en');
    expect(request.callbackScheme, isNull);
    expect(request.callbackHost, 'shop.example');
    expect(request.callbackPath, '/qasimha/return');
    platform.dismiss();
    expect(await future, const CheckoutCancelled());
  });

  test(
    'an existing lang parameter is kept and custom schemes become the callback scheme',
    () async {
      final custom = CheckoutOptions(
        paymentUrl: Uri.parse('https://checkout.example/pay/abc?lang=ar'),
        merchantUrl: MerchantUrl(
          success: Uri.parse('myshop://qasimha/return'),
          failure: Uri.parse('myshop://qasimha/return'),
        ),
        presentation: Presentation.webAuthenticationSession,
      );
      final future = QasimhaCheckout.start(custom);
      await Future<void>.delayed(Duration.zero);
      final request = platform.lastRequest!;
      expect(
        request.url.toString(),
        'https://checkout.example/pay/abc?lang=ar',
      );
      expect(request.presentation, Presentation.webAuthenticationSession);
      expect(request.callbackScheme, 'myshop');
      expect(request.callbackHost, isNull);
      platform.dismiss();
      await future;
    },
  );

  test(
    'a native return that matches completes with the parsed result and closes',
    () async {
      final future = QasimhaCheckout.start(options);
      await Future<void>.delayed(Duration.zero);
      final consumed = platform.nativeReturn(
        'https://shop.example/qasimha/return?order=1&orderId=$orderId&orderReferenceId=R1&status=confirmed',
      );
      expect(consumed, isTrue);
      expect(
        await future,
        const CheckoutSuccess(orderId: orderId, orderReferenceId: 'R1'),
      );
      expect(platform.closeCalls, 1);
    },
  );

  test('failure and cancel statuses are typed', () async {
    var future = QasimhaCheckout.start(options);
    await Future<void>.delayed(Duration.zero);
    platform.nativeReturn(
      'https://shop.example/qasimha/return?orderId=$orderId&status=declined',
    );
    expect(
      await future,
      const CheckoutFailure(status: 'declined', orderId: orderId),
    );

    future = QasimhaCheckout.start(options);
    await Future<void>.delayed(Duration.zero);
    platform.nativeReturn(
      'https://shop.example/cart?orderId=$orderId&status=cancelled',
    );
    expect(await future, const CheckoutCancelled(orderId: orderId));
  });

  test(
    'dismissing the presentation without a return is a cancellation',
    () async {
      final future = QasimhaCheckout.start(options);
      await Future<void>.delayed(Duration.zero);
      platform.dismiss();
      expect(await future, const CheckoutCancelled());
      expect(platform.closeCalls, 0);
    },
  );

  test(
    'a non-matching link is refused and the checkout stays pending',
    () async {
      final future = QasimhaCheckout.start(options);
      await Future<void>.delayed(Duration.zero);
      expect(platform.nativeReturn('https://shop.example/account'), isFalse);
      expect(
        QasimhaCheckout.handleReturn(
          Uri.parse('https://evil.example/qasimha/return?status=confirmed'),
        ),
        isFalse,
      );
      expect(platform.closeCalls, 0);
      platform.nativeReturn(
        'https://shop.example/qasimha/return?orderId=$orderId&status=confirmed',
      );
      expect(await future, const CheckoutSuccess(orderId: orderId));
    },
  );

  test('handleReturn from the app completes the checkout too', () async {
    final future = QasimhaCheckout.start(options);
    await Future<void>.delayed(Duration.zero);
    expect(
      QasimhaCheckout.handleReturn(
        Uri.parse(
          'https://shop.example/qasimha/return?orderId=$orderId&status=expired',
        ),
      ),
      isTrue,
    );
    expect(
      await future,
      const CheckoutFailure(status: 'expired', orderId: orderId),
    );
    expect(platform.closeCalls, 1);
  });

  test(
    'handleReturn is false when nothing is pending and after completion',
    () async {
      expect(
        QasimhaCheckout.handleReturn(
          Uri.parse('https://shop.example/qasimha/return?status=confirmed'),
        ),
        isFalse,
      );
      final future = QasimhaCheckout.start(options);
      await Future<void>.delayed(Duration.zero);
      platform.nativeReturn(
        'https://shop.example/qasimha/return?orderId=$orderId&status=confirmed',
      );
      await future;
      expect(platform.handler, isNull);
      expect(
        QasimhaCheckout.handleReturn(
          Uri.parse(
            'https://shop.example/qasimha/return?orderId=$orderId&status=confirmed',
          ),
        ),
        isFalse,
      );
    },
  );

  test('only one checkout at a time', () async {
    final first = QasimhaCheckout.start(options);
    await Future<void>.delayed(Duration.zero);
    expect(() => QasimhaCheckout.start(options), throwsStateError);
    platform.dismiss();
    await first;
    final second = QasimhaCheckout.start(options);
    await Future<void>.delayed(Duration.zero);
    platform.dismiss();
    expect(await second, const CheckoutCancelled());
  });

  test('invalid options throw before anything is opened', () async {
    final bad = CheckoutOptions(
      paymentUrl: Uri.parse('http://checkout.example/pay/abc'),
      merchantUrl: options.merchantUrl,
    );
    await expectLater(QasimhaCheckout.start(bad), throwsArgumentError);
    expect(platform.lastRequest, isNull);
    final next = QasimhaCheckout.start(options);
    await Future<void>.delayed(Duration.zero);
    platform.dismiss();
    await next;
  });

  test('platform errors become CheckoutException and free the slot', () async {
    platform.openError = PlatformException(code: 'no_browser', message: 'none');
    await expectLater(
      QasimhaCheckout.start(options),
      throwsA(
        isA<CheckoutException>().having((e) => e.code, 'code', 'no_browser'),
      ),
    );
    platform.openError = MissingPluginException();
    await expectLater(
      QasimhaCheckout.start(options),
      throwsA(
        isA<CheckoutException>().having(
          (e) => e.code,
          'code',
          'unsupported_platform',
        ),
      ),
    );
    platform.openError = null;
    final next = QasimhaCheckout.start(options);
    await Future<void>.delayed(Duration.zero);
    platform.dismiss();
    expect(await next, const CheckoutCancelled());
  });
}
