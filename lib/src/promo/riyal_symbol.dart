import 'package:flutter/widgets.dart';

import 'svg_path.dart';

/// The Saudi riyal symbol, drawn from its outline. Never the U+FDFC
/// character or the letters SAR.
class RiyalSymbol extends StatelessWidget {
  const RiyalSymbol({super.key, required this.size, required this.color});

  /// Height of the glyph; the width follows [aspectRatio].
  final double size;
  final Color color;

  static const double viewBoxWidth = 1124.14;
  static const double viewBoxHeight = 1256.39;
  static const double aspectRatio = viewBoxWidth / viewBoxHeight;

  static const List<String> pathData = [
    'M699.62,1113.02h0c-20.06,44.48-33.32,92.75-38.4,143.37l424.51-90.24c20.06-44.47,33.31-92.75,38.4-143.37l-424.51,90.24Z',
    'M1085.73,895.8c20.06-44.47,33.32-92.75,38.4-143.37l-330.68,70.33v-135.2l292.27-62.11c20.06-44.47,33.32-92.75,38.4-143.37l-330.68,70.27V66.13c-50.67,28.45-95.67,66.32-132.25,110.99v403.35l-132.25,28.11V0c-50.67,28.44-95.67,66.32-132.25,110.99v525.69l-295.91,62.88c-20.06,44.47-33.33,92.75-38.42,143.37l334.33-71.05v170.26l-358.3,76.14c-20.06,44.47-33.32,92.75-38.4,143.37l375.04-79.7c30.53-6.35,56.77-24.4,73.83-49.24l68.78-101.97v-.02c7.14-10.55,11.3-23.27,11.3-36.97v-149.98l132.25-28.11v270.4l424.53-90.28Z',
  ];

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'SAR',
      child: CustomPaint(
        size: Size(size * aspectRatio, size),
        painter: RiyalPainter(color),
      ),
    );
  }
}

class RiyalPainter extends CustomPainter {
  RiyalPainter(this.color);

  final Color color;

  static final List<Path> _outlines = RiyalSymbol.pathData
      .map((d) => buildPath(parseSvgPath(d)))
      .toList();

  static Path buildPath(List<PathSegment> segments) {
    final path = Path();
    for (final segment in segments) {
      switch (segment) {
        case MoveTo(:final x, :final y):
          path.moveTo(x, y);
        case LineTo(:final x, :final y):
          path.lineTo(x, y);
        case CubicTo(
          :final x1,
          :final y1,
          :final x2,
          :final y2,
          :final x,
          :final y,
        ):
          path.cubicTo(x1, y1, x2, y2, x, y);
        case ClosePath():
          path.close();
      }
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.save();
    canvas.scale(size.height / RiyalSymbol.viewBoxHeight);
    for (final outline in _outlines) {
      canvas.drawPath(outline, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(RiyalPainter oldDelegate) => oldDelegate.color != color;
}
