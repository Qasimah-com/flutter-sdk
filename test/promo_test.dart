import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qasimha_checkout/qasimha_checkout.dart';
import 'package:qasimha_checkout/src/promo/plans_api.dart';

Map<String, Object?> envelope({
  Object? success = true,
  String currency = 'SAR',
  num minAmount = 100,
  num maxAmount = 20000,
  List<Object?>? plans,
}) => {
  'success': success,
  'code': 'OK',
  'data': {
    'merchantName': 'Demo Store',
    'currency': currency,
    'minAmount': minAmount,
    'maxAmount': maxAmount,
    'plans':
        plans ??
        [
          {
            'instalments': 4,
            'frequency': 'monthly',
            'instalmentAmount': 300,
            'firstInstalmentAmount': 300,
            'lastInstalmentAmount': 300,
            'feesIncludingVat': 0,
            'totalPayable': 1200,
            'shariaCompliant': true,
          },
        ],
  },
};

http.Response json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

Widget host(Widget child, {TextDirection direction = TextDirection.ltr}) =>
    MaterialApp(
      home: Directionality(
        textDirection: direction,
        child: Scaffold(body: Center(child: child)),
      ),
    );

void main() {
  testWidgets('renders the headline plan with the symbol left of the number', (
    tester,
  ) async {
    http.Request? seen;
    final client = MockClient((request) async {
      seen = request;
      return json(envelope());
    });
    await tester.pumpWidget(
      host(
        QasimhaPromo(
          amount: 1200,
          publicKey: 'pk_test_Abc123',
          lang: 'en',
          client: client,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(seen, isNotNull);
    expect(
      seen!.url.toString(),
      'https://api-uat.qasimha.com/api/v1/widget/plans?amount=1200.00&currency=SAR&lang=en',
    );
    expect(seen!.headers['X-Public-Key'], 'pk_test_Abc123');
    expect(find.textContaining('4 monthly payments'), findsOneWidget);
    expect(find.text('300'), findsOneWidget);
    expect(find.text('Interest-free · Sharia-compliant'), findsOneWidget);
    expect(
      tester.getRect(find.byType(RiyalSymbol)).right,
      lessThanOrEqualTo(tester.getRect(find.text('300')).left),
    );
    expect(
      Directionality.of(tester.element(find.text('300'))),
      TextDirection.ltr,
    );
  });

  testWidgets('Arabic copy is RTL while the money row stays LTR', (
    tester,
  ) async {
    final client = MockClient((_) async => json(envelope()));
    await tester.pumpWidget(
      host(
        QasimhaPromo(amount: 1200, publicKey: 'pk_test_Abc123', client: client),
        direction: TextDirection.rtl,
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('4 دفعات شهرية'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.textContaining('4 دفعات شهرية'))),
      TextDirection.rtl,
    );
    expect(
      Directionality.of(tester.element(find.text('300'))),
      TextDirection.ltr,
    );
    expect(
      tester.getRect(find.byType(RiyalSymbol)).right,
      lessThanOrEqualTo(tester.getRect(find.text('300')).left),
    );
    final texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .join(' ');
    expect(texts, isNot(contains('ريال')));
    expect(texts, isNot(contains('SAR')));
    expect(texts, isNot(contains('﷼')));
  });

  testWidgets(
    'live keys talk to production, unknown languages fall back to Arabic',
    (tester) async {
      http.Request? seen;
      final client = MockClient((request) async {
        seen = request;
        return json(envelope());
      });
      await tester.pumpWidget(
        host(
          QasimhaPromo(
            amount: 300.5,
            publicKey: 'pk_live_Xyz',
            lang: 'fr',
            client: client,
          ),
        ),
      );
      await tester.pump();
      expect(
        seen!.url.toString(),
        'https://api.qasimha.com/api/v1/widget/plans?amount=300.50&currency=SAR&lang=ar',
      );
    },
  );

  group('fails closed', () {
    Future<void> expectNothing(WidgetTester tester, Widget promo) async {
      await tester.pumpWidget(host(promo));
      await tester.pump();
      await tester.pump();
      expect(find.byType(RiyalSymbol), findsNothing);
      expect(find.byType(Text), findsNothing);
      expect(tester.getSize(find.byType(QasimhaPromo)), Size.zero);
    }

    testWidgets('on a non-2xx status', (tester) async {
      await expectNothing(
        tester,
        QasimhaPromo(
          amount: 1200,
          publicKey: 'pk_test_a',
          client: MockClient((_) async => json(envelope(), 500)),
        ),
      );
    });

    testWidgets('on a transport error', (tester) async {
      await expectNothing(
        tester,
        QasimhaPromo(
          amount: 1200,
          publicKey: 'pk_test_a',
          client: MockClient((_) async => throw http.ClientException('down')),
        ),
      );
    });

    testWidgets('on a body that is not JSON', (tester) async {
      await expectNothing(
        tester,
        QasimhaPromo(
          amount: 1200,
          publicKey: 'pk_test_a',
          client: MockClient((_) async => http.Response('<html>', 200)),
        ),
      );
    });

    testWidgets('when success is not true', (tester) async {
      await expectNothing(
        tester,
        QasimhaPromo(
          amount: 1200,
          publicKey: 'pk_test_a',
          client: MockClient((_) async => json(envelope(success: false))),
        ),
      );
    });

    testWidgets('when the currency is not SAR', (tester) async {
      await expectNothing(
        tester,
        QasimhaPromo(
          amount: 1200,
          publicKey: 'pk_test_a',
          client: MockClient((_) async => json(envelope(currency: 'USD'))),
        ),
      );
    });

    testWidgets('when the amount is outside the merchant range', (
      tester,
    ) async {
      await expectNothing(
        tester,
        QasimhaPromo(
          amount: 50,
          publicKey: 'pk_test_a',
          client: MockClient((_) async => json(envelope())),
        ),
      );
      await expectNothing(
        tester,
        QasimhaPromo(
          amount: 25000,
          publicKey: 'pk_test_a',
          client: MockClient((_) async => json(envelope())),
        ),
      );
    });

    testWidgets('when there are no usable plans', (tester) async {
      await expectNothing(
        tester,
        QasimhaPromo(
          amount: 1200,
          publicKey: 'pk_test_a',
          client: MockClient((_) async => json(envelope(plans: []))),
        ),
      );
      await expectNothing(
        tester,
        QasimhaPromo(
          amount: 1200,
          publicKey: 'pk_test_a',
          client: MockClient(
            (_) async => json(
              envelope(
                plans: [
                  {
                    'instalments': 0,
                    'instalmentAmount': 300,
                    'totalPayable': 1200,
                  },
                  {
                    'instalments': 4,
                    'instalmentAmount': '300',
                    'totalPayable': 1200,
                  },
                ],
              ),
            ),
          ),
        ),
      );
    });

    testWidgets('without a request when the key or amount is invalid', (
      tester,
    ) async {
      var calls = 0;
      final client = MockClient((_) async {
        calls++;
        return json(envelope());
      });
      await expectNothing(
        tester,
        QasimhaPromo(amount: 1200, publicKey: 'sk_test_secret', client: client),
      );
      await expectNothing(
        tester,
        QasimhaPromo(amount: 1200, publicKey: 'pk_test_', client: client),
      );
      await expectNothing(
        tester,
        QasimhaPromo(amount: 0, publicKey: 'pk_test_a', client: client),
      );
      await expectNothing(
        tester,
        QasimhaPromo(amount: -5, publicKey: 'pk_test_a', client: client),
      );
      await expectNothing(
        tester,
        QasimhaPromo(
          amount: double.nan,
          publicKey: 'pk_test_a',
          client: client,
        ),
      );
      await expectNothing(
        tester,
        QasimhaPromo(
          amount: 1200,
          publicKey: 'pk_test_a',
          apiBaseUrl: Uri.parse('http://shop.example'),
          client: client,
        ),
      );
      expect(calls, 0);
    });
  });

  test('parsePlans mirrors the widget rules', () {
    expect(parsePlans(envelope(), 1200), isNotNull);
    expect(parsePlans(envelope(), 1200)!.plans.first.instalments, 4);
    expect(parsePlans('nope', 1200), isNull);
    expect(parsePlans({'success': true}, 1200), isNull);
    expect(parsePlans(envelope(minAmount: -1), 1200), isNull);
    final defaults = parsePlans(
      envelope(
        plans: [
          {'instalments': 3, 'instalmentAmount': 400, 'totalPayable': 1200},
        ],
      ),
      1200,
    )!;
    expect(defaults.plans.single.firstInstalmentAmount, 400);
    expect(defaults.plans.single.feesIncludingVat, 0);
    expect(defaults.plans.single.frequency, 'monthly');
    expect(defaults.plans.single.shariaCompliant, isFalse);
  });

  test('plansUrl keeps a base path', () {
    expect(
      plansUrl(
        Uri.parse('https://api.qasimha.com/prefix/'),
        300.5,
        'en',
      ).toString(),
      'https://api.qasimha.com/prefix/api/v1/widget/plans?amount=300.50&currency=SAR&lang=en',
    );
  });
}
