/// What is drawn on the display: a list of text and line instructions on a
/// 96 x 31 grid. The user interface turns it into smooth shapes.
library;

import 'font.dart';

sealed class Mark {
  const Mark();
}

/// A run of characters, each [Sz.adv] cells apart.
class TextMark extends Mark {
  const TextMark(this.text, this.size, this.x, this.y, {this.fill = false, this.right = false});
  final String text;
  final Sz size;
  final int x, y;

  /// Spread the letters over all their cells (function names in expressions).
  final bool fill;

  /// Words end, rather than start, at their cells.
  final bool right;
}

enum RectUse { ink, clear, invert }

class RectMark extends Mark {
  const RectMark(this.x, this.y, this.w, this.h, this.use);
  final int x, y, w, h;
  final RectUse use;
}

/// A pen stroke through x, y pairs; [smooth] rounds the corners.
class StrokeMark extends Mark {
  const StrokeMark(this.points, {this.smooth = false});
  final List<double> points;
  final bool smooth;
}

class Sheet {
  static const int w = 96, h = 31;
  final List<Mark> marks = [];

  void rect(int x, int y, int w, int h) => marks.add(RectMark(x, y, w, h, RectUse.ink));
  void clear(int x, int y, int w, int h) => marks.add(RectMark(x, y, w, h, RectUse.clear));
  void invert(int x, int y, int w, int h) => marks.add(RectMark(x, y, w, h, RectUse.invert));
  void stroke(List<double> points, {bool smooth = false}) =>
      marks.add(StrokeMark(points, smooth: smooth));

  void text(String t, Sz s, int x, int y, {bool fill = false}) {
    if (t.isNotEmpty) marks.add(TextMark(t, s, x, y, fill: fill));
  }

  /// Right-aligned text whose last cell ends at [right].
  void textRight(String t, Sz s, int right, int y) {
    if (t.isNotEmpty) marks.add(TextMark(t, s, right - t.runes.length * s.adv + 1, y, right: true));
  }
}
