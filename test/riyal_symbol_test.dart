import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qasimha_checkout/qasimha_checkout.dart';

void main() {
  testWidgets('symbol sits left of the digits in an RTL page', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.rtl,
        child: Center(
          child: RiyalAmount(
            amount: 1200,
            style: TextStyle(fontSize: 20, color: Colors.black),
          ),
        ),
      ),
    );
    final symbol = tester.getRect(find.byType(RiyalSymbol));
    final digits = tester.getRect(find.text('1,200'));
    expect(symbol.right, lessThanOrEqualTo(digits.left));
    expect(
      Directionality.of(tester.element(find.text('1,200'))),
      TextDirection.ltr,
    );
  });

  testWidgets('symbol sits left of the digits in an LTR page', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: RiyalAmount(amount: 300.5)),
      ),
    );
    expect(
      tester.getRect(find.byType(RiyalSymbol)).right,
      lessThanOrEqualTo(tester.getRect(find.text('300.50')).left),
    );
  });

  testWidgets('no currency word, code or U+FDFC is rendered as text', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.rtl,
        child: Center(child: RiyalAmount(amount: 1200)),
      ),
    );
    final texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .join(' ');
    expect(texts, '1,200');
    expect(texts, isNot(contains('SAR')));
    expect(texts, isNot(contains('﷼')));
  });

  testWidgets('the inline span keeps the same order inside Text.rich', (
    tester,
  ) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: Center(
          child: Text.rich(
            TextSpan(
              style: const TextStyle(fontSize: 16, color: Colors.black),
              children: [
                const TextSpan(text: 'ادفع '),
                RiyalAmount.span(
                  amount: 250,
                  style: const TextStyle(fontSize: 16, color: Colors.black),
                ),
                const TextSpan(text: ' اليوم'),
              ],
            ),
          ),
        ),
      ),
    );
    expect(
      tester.getRect(find.byType(RiyalSymbol)).right,
      lessThanOrEqualTo(tester.getRect(find.text('250')).left),
    );
  });

  testWidgets('the glyph is a custom painting sized by the font', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: RiyalSymbol(size: 20, color: Colors.black)),
      ),
    );
    final size = tester.getSize(find.byType(RiyalSymbol));
    expect(size.height, 20);
    expect(size.width, closeTo(20 * RiyalSymbol.aspectRatio, 0.01));
    expect(
      find.descendant(
        of: find.byType(RiyalSymbol),
        matching: find.byType(CustomPaint),
      ),
      findsOneWidget,
    );
  });
}
