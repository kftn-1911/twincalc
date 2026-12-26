/// Draws a [Sheet] with smooth type and lines.
library;

import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import '../device/device.dart';
import '../lcd/font.dart';
import '../lcd/sheet.dart';

/// Size of one grid cell in face coordinates.
const double kCell = 6.3;
const kInk = Color(0xff16202e);
const double _capHeight = .705;

typedef Sketch = void Function(Canvas c, double s);

/// How one character is drawn: a letter, or one of the shapes below.
class Shape {
  const Shape(this.text, {this.k = 1, this.rise = 0, this.italic = false, this.over}) : sketch = null, width = 0;
  const Shape.sketch(this.width, this.sketch) : text = '', k = 1, rise = 0, italic = false, over = null;
  final String text;

  /// Scale, and height above the baseline, relative to the font size.
  final double k, rise;
  final bool italic;

  /// Statistics marks: '-' for a mean, '^' for an estimate.
  final String? over;
  final double width;
  final Sketch? sketch;
}

Paint _pen(double s, [double k = .088]) => Paint()
  ..color = kInk
  ..style = PaintingStyle.stroke
  ..strokeWidth = s * k
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

void _line(Canvas c, double s, List<double> v, [Paint? p]) {
  final path = Path()..moveTo(v[0] * s, v[1] * s);
  for (var i = 2; i < v.length; i += 2) {
    path.lineTo(v[i] * s, v[i + 1] * s);
  }
  c.drawPath(path, p ?? _pen(s));
}

void _oval(Canvas c, double s, double x, double y, double rx, double ry) =>
    c.drawOval(Rect.fromCenter(center: Offset(x * s, y * s), width: 2 * rx * s, height: 2 * ry * s), _pen(s));

void _triangle(Canvas c, double s, bool right, bool solid) {
  final a = right ? .06 : .46, b = right ? .46 : .06;
  final path = Path()
    ..moveTo(a * s, -.62 * s)
    ..lineTo(b * s, -.35 * s)
    ..lineTo(a * s, -.08 * s)
    ..close();
  if (solid) c.drawPath(path, Paint()..color = kInk);
  c.drawPath(path, _pen(s, .06));
}

Shape _sup(String t, {bool italic = false}) => Shape(t, k: .6, rise: .34, italic: italic);
Shape _sub(String t, {bool italic = false}) => Shape(t, k: .62, rise: -.1, italic: italic);

/// Characters that are not simply taken from the text font.
final Map<String, Shape> kShapes = {
  '²': _sup('2'), '³': _sup('3'), '⁴': _sup('4'), '\uE001': _sup('−1'),
  'ʳ': _sup('r'), 'ᵍ': _sup('g'), 'ˣ': _sup('x', italic: true),
  '₀': _sub('0'), '₁': _sub('1'), '₂': _sub('2'), '₃': _sub('3'),
  '\uE014': _sub('x', italic: true), '\uE015': _sub('y', italic: true),
  '\uE020': _sub('p'), '\uE021': _sub('n'), '\uE022': _sub('e'), '\uE023': _sub('μ'),
  '\uE024': _sub('N'), '\uE025': _sub('B'), '\uE026': _sub('c'), '\uE027': _sub('A'),
  '\uE028': _sub('∞'), '\uE029': _sub('m'),
  '\uE002': const Shape('e', italic: true, k: 1.15), '\uE003': const Shape('i', italic: true, k: 1.15),
  '\uE004': const Shape('×', k: .72), '\uE005': const Shape('10', k: .72), '\uE006': const Shape(''),
  '\uE007': const Shape('e'), '\uE008': const Shape('−', k: .72, rise: .1), '-': const Shape('−', k: .72, rise: .1),
  '\uE00A': const Shape('P', italic: true, k: 1.05), '\uE00B': const Shape('C', italic: true, k: 1.05),
  '\uE010': const Shape('x', italic: true, k: 1.1, over: '-'), '\uE011': const Shape('y', italic: true, k: 1.1, over: '-'),
  '\uE012': const Shape('x', italic: true, k: 1.1, over: '^'), '\uE013': const Shape('y', italic: true, k: 1.1, over: '^'),
  '▸': Shape.sketch(.52, (c, s) => _triangle(c, s, true, true)),
  '▶': Shape.sketch(.52, (c, s) => _triangle(c, s, true, true)),
  '◀': Shape.sketch(.52, (c, s) => _triangle(c, s, false, true)),
  '\uE00C': Shape.sketch(.52, (c, s) => _triangle(c, s, true, false)),
  '\uE00D': Shape.sketch(.52, (c, s) => _triangle(c, s, false, true)),
  '→': Shape.sketch(.74, (c, s) {
    _line(c, s, const [.06, -.35, .68, -.35]);
    _line(c, s, const [.46, -.56, .68, -.35, .46, -.14]);
  }),
  '∠': Shape.sketch(.62, (c, s) => _line(c, s, const [.5, -.62, .06, -.04, .56, -.04])),
  '√': Shape.sketch(.6, (c, s) => _line(c, s, const [.04, -.3, .13, -.36, .26, -.02, .4, -.74, .58, -.74])),
  '∛': Shape.sketch(.66, (c, s) {
    _line(c, s, const [.1, -.3, .19, -.36, .32, -.02, .46, -.74, .64, -.74]);
    final three = _letters('3', s * .42, 100, false);
    three.paint(c, Offset(0, -.5 * s - three.computeDistanceToActualBaseline(TextBaseline.alphabetic)));
  }),
  '⌟': Shape.sketch(.5, (c, s) => _line(c, s, const [.42, -.5, .42, -.08, .08, -.08])),
  'θ': Shape.sketch(.5, (c, s) {
    _oval(c, s, .25, -.352, .18, .32);
    _line(c, s, const [.09, -.352, .41, -.352]);
  }),
  'Φ': Shape.sketch(.68, (c, s) {
    _line(c, s, const [.34, -.68, .34, -.02]);
    _oval(c, s, .34, -.35, .28, .2);
  }),
  'α': Shape.sketch(.58, (c, s) {
    _oval(c, s, .24, -.235, .18, .21);
    c.drawPath(
        Path()
          ..moveTo(.5 * s, -.45 * s)
          ..cubicTo(.42 * s, -.2 * s, .4 * s, .0 * s, .54 * s, -.03 * s),
        _pen(s));
  }),
  'γ': Shape.sketch(.54, (c, s) {
    _line(c, s, const [.06, -.45, .27, -.02, .27, .17]);
    _line(c, s, const [.48, -.45, .27, -.02]);
  }),
  'ε': Shape.sketch(.48, (c, s) => c.drawPath(
      Path()
        ..moveTo(.4 * s, -.4 * s)
        ..cubicTo(.3 * s, -.5 * s, .08 * s, -.48 * s, .09 * s, -.35 * s)
        ..cubicTo(.1 * s, -.26 * s, .2 * s, -.25 * s, .3 * s, -.25 * s)
        ..cubicTo(.16 * s, -.25 * s, .05 * s, -.21 * s, .06 * s, -.12 * s)
        ..cubicTo(.08 * s, .01 * s, .32 * s, .0 * s, .42 * s, -.08 * s),
      _pen(s))),
  'λ': Shape.sketch(.54, (c, s) {
    _line(c, s, const [.1, -.68, .19, -.66, .25, -.54, .47, -.03]);
    _line(c, s, const [.29, -.42, .07, -.03]);
  }),
  'σ': Shape.sketch(.6, (c, s) {
    _oval(c, s, .26, -.23, .2, .2);
    _line(c, s, const [.27, -.43, .55, -.43]);
  }),
};

/// Letters are laid out once and kept; the display uses few different ones.
final Map<(String, double, int, bool), TextPainter> _type = {};

TextPainter _letters(String t, double size, int wdth, bool italic) =>
    _type.putIfAbsent((t, size, wdth, italic), () => TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
            text: t,
            style: TextStyle(
                color: kInk,
                fontSize: size,
                height: 1,
                fontFamily: italic ? 'MathItalic' : 'Legend',
                fontStyle: italic ? FontStyle.italic : FontStyle.normal,
                fontVariations: italic
                    ? null
                    : [const FontVariation('wght', 600), FontVariation('wdth', wdth.toDouble())])))
      ..layout());

double _fontSize(Sz z) => switch (z) { Sz.large => 64, Sz.medium => 49, Sz.tiny => 40 };

/// Cells from the top of a line to the middle of its capitals.
double _middle(Sz z) => switch (z) { Sz.large => 4.5, Sz.medium => 3.2, Sz.tiny => 2.5 };

Shape _shape(String ch) => kShapes[ch] ?? Shape(ch);

double _width(Shape h, double size, int wdth) =>
    h.sketch != null ? h.width * size : h.text.isEmpty ? 0 : _letters(h.text, size * h.k, wdth, h.italic).width;

void _paintShape(Canvas c, Shape h, double x, double base, double size, int wdth) {
  if (h.sketch != null) {
    c.save();
    c.translate(x, base);
    h.sketch!(c, size);
    c.restore();
    return;
  }
  if (h.text.isEmpty) return;
  final tp = _letters(h.text, size * h.k, wdth, h.italic);
  tp.paint(c, Offset(x, base - h.rise * size - tp.computeDistanceToActualBaseline(TextBaseline.alphabetic)));
  final w = tp.width, y = base - .64 * size;
  if (h.over == '-') c.drawLine(Offset(x + w * .1, y), Offset(x + w, y), _pen(size, .075));
  if (h.over == '^') {
    c.save();
    c.translate(x + w * .55, y);
    _line(c, size, const [-.13, .05, 0, -.09, .13, .05], _pen(size, .075));
    c.restore();
  }
}

/// Draws [chars] in the room of [n] cells starting at [x].
void _word(Canvas c, List<Shape> chars, double x, double base, Sz z, {required bool fill, required bool right}) {
  final size = _fontSize(z), n = chars.length;
  final room = (n * z.adv - .7) * kCell;
  var wdth = 105;
  double total() => chars.fold(0.0, (a, h) => a + _width(h, size, wdth));
  while (wdth > 75 && total() > room) {
    wdth -= 5;
  }
  final w = total(), squeeze = math.min(1.0, room / w);
  final gap = n == 1 || squeeze < 1 ? 0.0 : math.min((room - w) / (n - 1), fill ? size * .16 : size * .07);
  final used = w * squeeze + gap * (n - 1);
  final start = n == 1 || fill
      ? x + (room - used) / 2
      : right ? x + room - used : x;
  c.save();
  c.translate(start, 0);
  c.scale(squeeze, 1);
  var i = 0.0;
  for (final h in chars) {
    _paintShape(c, h, i, base, size, wdth);
    i += _width(h, size, wdth) + gap;
  }
  c.restore();
}

/// Numbers keep one character per place so that columns line up.
final _number = RegExp(r'^[0-9.,+\-−×⌟\uE008]+$');

void _text(Canvas c, TextMark m) {
  final z = m.size;
  final base = (m.y + _middle(z)) * kCell + _capHeight * _fontSize(z) / 2;
  final chars = [for (final r in m.text.runes) String.fromCharCode(r)];
  var i = 0;
  while (i < chars.length) {
    if (chars[i] == ' ') {
      i++;
      continue;
    }
    var j = i;
    while (j < chars.length && chars[j] != ' ') {
      j++;
    }
    final word = chars.sublist(i, j);
    final step = _number.hasMatch(word.join()) ? 1 : word.length;
    for (var k = 0; k < word.length; k += step) {
      _word(c, word.sublist(k, k + step).map(_shape).toList(), (m.x + (i + k) * z.adv) * kCell, base, z,
          fill: m.fill, right: m.right);
    }
    i = j;
  }
}

Rect _cells(num x, num y, num w, num h) => Rect.fromLTWH(x * kCell, y * kCell, w * kCell, h * kCell);

void _rect(Canvas c, RectMark m) {
  switch (m.use) {
    case RectUse.clear:
      c.drawRect(_cells(m.x, m.y, m.w, m.h), Paint()..blendMode = BlendMode.clear);
    case RectUse.invert:
      c.drawRRect(RRect.fromRectAndRadius(_cells(m.x, m.y, m.w, m.h), const Radius.circular(4)),
          Paint()..color = kInk..blendMode = BlendMode.xor);
    case RectUse.ink:
      // One-cell lines are drawn thinner, in the middle of their cells.
      var r = _cells(m.x, m.y, m.w, m.h);
      if (m.w == 1 || m.h == 1) r = r.deflate((kCell - 4) / 2);
      c.drawRect(r, Paint()..color = kInk);
  }
}

void _stroke(Canvas c, StrokeMark m) {
  final p = [for (var i = 0; i < m.points.length; i += 2) Offset(m.points[i], m.points[i + 1]) * kCell];
  final path = Path()..moveTo(p.first.dx, p.first.dy);
  if (m.smooth) {
    for (var i = 1; i < p.length - 1; i++) {
      final e = i == p.length - 2 ? p.last : (p[i] + p[i + 1]) / 2;
      path.quadraticBezierTo(p[i].dx, p[i].dy, e.dx, e.dy);
    }
  } else {
    for (final o in p.skip(1)) {
      path.lineTo(o.dx, o.dy);
    }
  }
  c.drawPath(path, Paint()
    ..color = kInk
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4.2
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round);
}

void _cursor(Canvas c, Frame f) {
  if (f.cursor.isEmpty) return;
  var r = _cells(f.cursor.first.$1, f.cursor.first.$2, 1, 1);
  for (final (x, y) in f.cursor) {
    r = r.expandToInclude(_cells(x, y, 1, 1));
  }
  final paint = Paint()..color = kInk;
  final kind = f.text['cursor'] ?? '';
  if (kind.startsWith('wrap')) {
    c.drawPath(Path()..addPolygon([r.topLeft, r.centerRight, r.bottomLeft], true), paint);
  } else {
    if (kind.startsWith('bar')) r = Rect.fromLTWH(r.left, r.top, 5, r.height);
    c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(1.5)), paint);
  }
}

/// Paints everything on [f]; expects a layer of its own, as marks can erase.
void paintSheet(Canvas c, Frame f, bool cursor) {
  c.save();
  c.clipRect(Rect.fromLTRB(0, -kCell, Sheet.w * kCell + 3, (Sheet.h + 1.6) * kCell));
  for (final m in f.sheet.marks) {
    switch (m) {
      case TextMark():
        _text(c, m);
      case RectMark():
        _rect(c, m);
      case StrokeMark():
        _stroke(c, m);
    }
  }
  if (cursor) _cursor(c, f);
  c.restore();
}
