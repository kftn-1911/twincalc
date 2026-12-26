/// Where everything goes: fills any window, with no empty border.
library;

import 'dart:math' as math;
import 'dart:ui';
import 'lcd.dart';

/// Sizes are in design units; one unit is [scale] logical pixels. Extra room
/// makes the keys wider and taller while lettering keeps its proportions.
class FaceLayout {
  factory FaceLayout(Size view) {
    final wide = view.width > view.height * 1.1;
    var s = view.width / (wide ? 1360 : 760);
    // Shrink the unit until everything fits at the smallest key height.
    while (view.height / s < _need(view.width / s, wide)) {
      s *= .99;
    }
    return FaceLayout._(Size(view.width / s, view.height / s), s, wide);
  }

  FaceLayout._(this.size, this.scale, this.wide) {
    final w = size.width, h = size.height;
    pane = wide ? w * .56 : w;
    final k = _lcdScale(pane);
    lcd = Rect.fromLTWH(30, (wide ? 0 : _header) + 26, pane - 60, kLcd.height * k);
    pitch = (pane - 48) / 6;
    final top = lcd.bottom + 26;
    if (wide) {
      grow = (h - top - _functions(0)) / (_functions(1) - _functions(0));
      final panelTop = _header + 12;
      numbers = Rect.fromLTRB(pane, panelTop, w - 16, h - 16);
      numberGrow = (numbers.height - _numbers(0)) / (_numbers(1) - _numbers(0));
      header = Offset(pane + 14, 0);
    } else {
      grow = (h - top - 12 - _functions(0) - _numbers(0)) /
          (_functions(1) - _functions(0) + _numbers(1) - _numbers(0));
      numbers = Rect.fromLTRB(16, h - 12 - _numbers(grow), w - 16, h - 12);
      numberGrow = grow;
      header = const Offset(24, 0);
    }
    _control = top + 30 + 30 * grow;
    _row = _control + 57 * grow + 72;
  }

  /// Whole face in design units.
  final Size size;
  final double scale;

  /// Number keys beside the display instead of below it.
  final bool wide;

  late final double pane, pitch, grow, numberGrow, _control, _row;
  late final Rect lcd, numbers;
  late final Offset header;

  static const double _header = 76;
  static double _lcdScale(double pane) => math.min((pane - 60) / kLcd.width, 1.4);
  static double _functions(double g) => 30 + 30 * g + 57 * g + 72 + 3 * (54 * g + 44) + 27 * g + 22;
  static double _numbers(double g) => 40 + 4 * 80 * g + 3 * 33 + 18;
  static double _need(double w, bool wide) => wide
      ? 52 + kLcd.height * _lcdScale(w * .56) + _functions(1)
      : _header + 52 + kLcd.height * _lcdScale(w) + _functions(1) + _numbers(1) + 12;

  static Rect _at(double cx, double cy, double w, double h) =>
      Rect.fromCenter(center: Offset(cx, cy), width: w, height: h);

  double _column(double col) => 24 + pitch * (col + .5);

  /// Function keys: six columns, four rows.
  Rect function(int col, int row) =>
      _at(_column(col.toDouble()), _row + row * (54 * grow + 44), pitch - 22, 54 * grow);

  /// SHIFT, ALPHA, MODE and ON.
  Rect control(int i) =>
      _at(_column(const [0.0, .92, 4.08, 5.0][i]), _control, math.min(pitch - 24, .92 * pitch - 14), 60 * math.min(grow, 1.25));

  Rect get arrows => _at(pane / 2, (_control + _row) / 2, 2.3 * pitch, 214 * _arrowGrow);
  double get _arrowGrow => (57 * grow + 72) / 129;

  /// Arrow key [dx], [dy] steps from the middle.
  Rect arrow(int dx, int dy) {
    final o = arrows.center, g = _arrowGrow;
    return dx != 0
        ? _at(o.dx + dx * .72 * pitch, o.dy, .74 * pitch, 64 * g)
        : _at(o.dx, o.dy + dy * 56 * g, .56 * pitch, 86 * g);
  }

  /// Number keys: five columns, four rows.
  Rect number(int col, int row) {
    final p = (numbers.width - 24) / 5, h = 80 * numberGrow;
    return _at(numbers.left + 12 + p * (col + .5), numbers.top + 40 + h / 2 + row * (h + 33), p - 20, h);
  }

  /// Lettering grows a little on keys that have become larger both ways.
  double get functionText => (math.min(grow, pitch / 118.7)).clamp(1.0, 1.35);
  double get numberText => (math.min(numberGrow, numbers.width / 728)).clamp(.85, 1.35);
}
