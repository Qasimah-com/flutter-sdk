import 'package:flutter_test/flutter_test.dart';
import 'package:qasimha_checkout/qasimha_checkout.dart';
import 'package:qasimha_checkout/src/promo/svg_path.dart';

void main() {
  Matcher near(double v) => closeTo(v, 1e-6);

  test('parses the first riyal outline into absolute segments', () {
    final segments = parseSvgPath(RiyalSymbol.pathData[0]);
    expect(segments, hasLength(7));

    expect(
      segments[0],
      isA<MoveTo>()
          .having((s) => s.x, 'x', near(699.62))
          .having((s) => s.y, 'y', near(1113.02)),
    );
    expect(
      segments[1],
      isA<LineTo>()
          .having((s) => s.x, 'x', near(699.62))
          .having((s) => s.y, 'y', near(1113.02)),
    );
    expect(
      segments[2],
      isA<CubicTo>()
          .having((s) => s.x1, 'x1', near(679.56))
          .having((s) => s.y1, 'y1', near(1157.50))
          .having((s) => s.x2, 'x2', near(666.30))
          .having((s) => s.y2, 'y2', near(1205.77))
          .having((s) => s.x, 'x', near(661.22))
          .having((s) => s.y, 'y', near(1256.39)),
    );
    expect(
      segments[3],
      isA<LineTo>()
          .having((s) => s.x, 'x', near(1085.73))
          .having((s) => s.y, 'y', near(1166.15)),
    );
    expect(
      segments[4],
      isA<CubicTo>()
          .having((s) => s.x, 'x', near(1124.13))
          .having((s) => s.y, 'y', near(1022.78)),
    );
    expect(
      segments[5],
      isA<LineTo>()
          .having((s) => s.x, 'x', near(699.62))
          .having((s) => s.y, 'y', near(1113.02)),
    );
    expect(segments[6], isA<ClosePath>());
  });

  test('both riyal outlines stay inside the view box', () {
    for (final data in RiyalSymbol.pathData) {
      for (final segment in parseSvgPath(data)) {
        final points = switch (segment) {
          MoveTo(:final x, :final y) => [(x, y)],
          LineTo(:final x, :final y) => [(x, y)],
          CubicTo(
            :final x1,
            :final y1,
            :final x2,
            :final y2,
            :final x,
            :final y,
          ) =>
            [(x1, y1), (x2, y2), (x, y)],
          ClosePath() => <(double, double)>[],
        };
        for (final (x, y) in points) {
          expect(x, inInclusiveRange(-0.1, RiyalSymbol.viewBoxWidth + 0.1));
          expect(y, inInclusiveRange(-0.1, RiyalSymbol.viewBoxHeight + 0.1));
        }
      }
    }
  });

  test('handles shorthand decimals and packed negative numbers', () {
    final segments = parseSvgPath('M1,1v-.02l.5-.5Z');
    expect(
      segments[1],
      isA<LineTo>()
          .having((s) => s.x, 'x', near(1))
          .having((s) => s.y, 'y', near(0.98)),
    );
    expect(
      segments[2],
      isA<LineTo>()
          .having((s) => s.x, 'x', near(1.5))
          .having((s) => s.y, 'y', near(0.48)),
    );
    expect(segments[3], isA<ClosePath>());
  });

  test('repeats the previous command for extra coordinates', () {
    final lines = parseSvgPath('M0,0 10,10 20,20');
    expect(lines, [isA<MoveTo>(), isA<LineTo>(), isA<LineTo>()]);
    expect((lines[2] as LineTo).x, near(20));

    final curves = parseSvgPath('m1,1c1,1 2,2 3,3 1,1 2,2 3,3');
    expect(curves, [isA<MoveTo>(), isA<CubicTo>(), isA<CubicTo>()]);
    expect((curves[2] as CubicTo).x, near(7));
    expect((curves[2] as CubicTo).y, near(7));
  });

  test('absolute H, V and relative m after a move', () {
    final segments = parseSvgPath('M5,5H10V20m1,1');
    expect(
      segments[1],
      isA<LineTo>()
          .having((s) => s.x, 'x', near(10))
          .having((s) => s.y, 'y', near(5)),
    );
    expect(
      segments[2],
      isA<LineTo>()
          .having((s) => s.x, 'x', near(10))
          .having((s) => s.y, 'y', near(20)),
    );
    expect(
      segments[3],
      isA<MoveTo>()
          .having((s) => s.x, 'x', near(11))
          .having((s) => s.y, 'y', near(21)),
    );
  });

  test('a close resets the current point to the subpath start', () {
    final segments = parseSvgPath('M1,2l3,3Zl1,1');
    expect(
      segments[3],
      isA<LineTo>()
          .having((s) => s.x, 'x', near(2))
          .having((s) => s.y, 'y', near(3)),
    );
  });

  test('rejects unsupported commands and malformed data', () {
    expect(() => parseSvgPath('M0,0A1,1 0 0 0 1,1'), throwsFormatException);
    expect(() => parseSvgPath('M0,0Q1,1 2,2'), throwsFormatException);
    expect(() => parseSvgPath('0,0L1,1'), throwsFormatException);
    expect(() => parseSvgPath('M0,0L1'), throwsFormatException);
    expect(() => parseSvgPath('M0,0Z1,1'), throwsFormatException);
  });

  test('builds a drawable path', () {
    final path = RiyalPainter.buildPath(parseSvgPath(RiyalSymbol.pathData[1]));
    final bounds = path.getBounds();
    expect(bounds.width, greaterThan(1000));
    expect(bounds.height, greaterThan(1100));
    expect(bounds.left, greaterThanOrEqualTo(-0.01));
    expect(bounds.top, greaterThanOrEqualTo(-0.01));
  });
}
