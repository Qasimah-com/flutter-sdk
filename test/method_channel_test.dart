import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qasimha_checkout/qasimha_checkout.dart';
import 'package:qasimha_checkout/qasimha_checkout_method_channel.dart';
import 'package:qasimha_checkout/qasimha_checkout_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final platform = MethodChannelQasimhaCheckout();
  final channel = platform.methodChannel;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('open sends the request map and close sends close', () async {
    await platform.open(
      OpenRequest(
        url: Uri.parse('https://checkout.example/pay/abc?lang=ar'),
        presentation: Presentation.systemBrowser,
        language: 'ar',
        callbackScheme: 'myshop',
      ),
    );
    await platform.close();
    expect(calls.map((c) => c.method), ['open', 'close']);
    expect(calls.first.arguments, {
      'url': 'https://checkout.example/pay/abc?lang=ar',
      'presentation': 'systemBrowser',
      'language': 'ar',
      'callbackScheme': 'myshop',
      'callbackHost': null,
      'callbackPath': null,
    });
  });

  test(
    'onReturn from native reaches the handler and answers with its verdict',
    () async {
      Uri? received;
      platform.setReturnHandler((uri) {
        received = uri;
        return uri.host == 'shop.example';
      });

      Future<Object?> native(Object? argument) async {
        const codec = StandardMethodCodec();
        Object? decoded;
        await messenger.handlePlatformMessage(
          channel.name,
          codec.encodeMethodCall(MethodCall('onReturn', argument)),
          (reply) => decoded = codec.decodeEnvelope(reply!),
        );
        return decoded;
      }

      expect(
        await native('https://shop.example/qasimha/return?status=confirmed'),
        isTrue,
      );
      expect(
        received.toString(),
        'https://shop.example/qasimha/return?status=confirmed',
      );
      expect(await native('https://other.example/x'), isFalse);
      expect(await native(42), isFalse);
      expect(await native('::not a uri::'), isFalse);

      platform.setReturnHandler(null);
      expect(await native('https://shop.example/qasimha/return'), isFalse);
    },
  );
}
