/// One absolute-coordinate segment of an SVG path.
sealed class PathSegment {
  const PathSegment();
}

final class MoveTo extends PathSegment {
  const MoveTo(this.x, this.y);
  final double x;
  final double y;

  @override
  String toString() => 'M $x $y';
}

final class LineTo extends PathSegment {
  const LineTo(this.x, this.y);
  final double x;
  final double y;

  @override
  String toString() => 'L $x $y';
}

final class CubicTo extends PathSegment {
  const CubicTo(this.x1, this.y1, this.x2, this.y2, this.x, this.y);
  final double x1;
  final double y1;
  final double x2;
  final double y2;
  final double x;
  final double y;

  @override
  String toString() => 'C $x1 $y1 $x2 $y2 $x $y';
}

final class ClosePath extends PathSegment {
  const ClosePath();

  @override
  String toString() => 'Z';
}

final RegExp _token = RegExp(
  r'[MmLlHhVvCcZz]|-?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?',
);
final RegExp _junk = RegExp(r'[\s,]+');

/// Parses the subset of SVG path data used by the riyal glyph (`M m L l H h
/// V v C c Z z`, implicit command repeats) into absolute segments.
///
/// Throws [FormatException] on anything else.
List<PathSegment> parseSvgPath(String data) {
  final tokens = <String>[];
  var index = 0;
  while (index < data.length) {
    final skip = _junk.matchAsPrefix(data, index);
    if (skip != null) {
      index = skip.end;
      continue;
    }
    final match = _token.matchAsPrefix(data, index);
    if (match == null) {
      throw FormatException('Unsupported path data', data, index);
    }
    tokens.add(match[0]!);
    index = match.end;
  }

  final segments = <PathSegment>[];
  var cx = 0.0;
  var cy = 0.0;
  var startX = 0.0;
  var startY = 0.0;
  String? command;
  var position = 0;

  double number() {
    if (position >= tokens.length) {
      throw FormatException('Path data ends inside a command', data);
    }
    final value = double.tryParse(tokens[position]);
    if (value == null) {
      throw FormatException('Expected a number', data, position);
    }
    position++;
    return value;
  }

  bool nextIsNumber() =>
      position < tokens.length && double.tryParse(tokens[position]) != null;

  while (position < tokens.length) {
    final token = tokens[position];
    if (double.tryParse(token) == null) {
      command = token;
      position++;
    } else if (command == null) {
      throw FormatException('Path data must start with a command', data);
    } else if (command == 'M') {
      command = 'L';
    } else if (command == 'm') {
      command = 'l';
    }
    switch (command) {
      case 'M':
      case 'm':
        final x = number();
        final y = number();
        cx = command == 'm' ? cx + x : x;
        cy = command == 'm' ? cy + y : y;
        startX = cx;
        startY = cy;
        segments.add(MoveTo(cx, cy));
      case 'L':
      case 'l':
        final x = number();
        final y = number();
        cx = command == 'l' ? cx + x : x;
        cy = command == 'l' ? cy + y : y;
        segments.add(LineTo(cx, cy));
      case 'H':
      case 'h':
        final x = number();
        cx = command == 'h' ? cx + x : x;
        segments.add(LineTo(cx, cy));
      case 'V':
      case 'v':
        final y = number();
        cy = command == 'v' ? cy + y : y;
        segments.add(LineTo(cx, cy));
      case 'C':
      case 'c':
        final relative = command == 'c';
        final ox = relative ? cx : 0.0;
        final oy = relative ? cy : 0.0;
        final x1 = ox + number();
        final y1 = oy + number();
        final x2 = ox + number();
        final y2 = oy + number();
        final x = ox + number();
        final y = oy + number();
        cx = x;
        cy = y;
        segments.add(CubicTo(x1, y1, x2, y2, x, y));
      case 'Z':
      case 'z':
        cx = startX;
        cy = startY;
        segments.add(const ClosePath());
        if (nextIsNumber()) {
          throw FormatException(
            'Numbers after a close command',
            data,
            position,
          );
        }
      default:
        throw FormatException('Unsupported command $command', data, position);
    }
  }
  return segments;
}
