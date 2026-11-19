import 'package:flutter/widgets.dart';

import 'money_format.dart';
import 'riyal_symbol.dart';

/// An amount with the riyal symbol on the physical left of the number, in
/// Arabic and English alike; the row is rendered left-to-right on its own.
class RiyalAmount extends StatelessWidget {
  const RiyalAmount({
    super.key,
    required this.amount,
    this.style,
    this.symbolColor,
  });

  final num amount;
  final TextStyle? style;
  final Color? symbolColor;

  static const double _symbolScale = 0.82;
  static const double _gapScale = 0.2;

  @override
  Widget build(BuildContext context) {
    final resolved = DefaultTextStyle.of(context).style.merge(style);
    return _row(amount, resolved, symbolColor);
  }

  /// The same layout as an [InlineSpan], for use inside `Text.rich`.
  static InlineSpan span({
    required num amount,
    required TextStyle style,
    Color? symbolColor,
  }) {
    return WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: _row(amount, style, symbolColor),
    );
  }

  static Widget _row(num amount, TextStyle style, Color? symbolColor) {
    final fontSize = style.fontSize ?? 14;
    final color = symbolColor ?? style.color ?? const Color(0xFF000000);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          RiyalSymbol(size: fontSize * _symbolScale, color: color),
          SizedBox(width: fontSize * _gapScale),
          Text(
            formatAmount(amount),
            style: style,
            maxLines: 1,
            softWrap: false,
          ),
        ],
      ),
    );
  }
}
