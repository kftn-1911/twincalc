/// Vector legends: text runs, template boxes and math symbols.
library;

import 'package:flutter/widgets.dart';

const kWhite = Color(0xfff1f0ea);
/// SHIFT, ALPHA and number-base legends.
const kShift = Color(0xfff0a63a);
const kAlpha = Color(0xff62d3bf);
const kBase = Color(0xffb3a6ff);

/// One symbol; sizes are fractions of the font size, up is negative.
abstract class Part {
  const Part();
  double width(double s);
  void paint(Canvas c, double x, double base, double s, Color color);
}

class Tx extends Part {
  const Tx(this.text, {this.k = 1, this.rise = 0, this.math = false, this.wght = 500, this.pad = 0});
  final String text;
  final double k, rise, wght, pad;
  final bool math;

  Tx weight(double w) => Tx(text, k: k, rise: rise, math: math, wght: w, pad: pad);

  TextPainter _tp(double s, Color color) => TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
          text: text,
          style: TextStyle(
              color: color,
              fontSize: s * k,
              height: 1,
              fontFamily: math ? 'MathItalic' : 'Legend',
              fontStyle: math ? FontStyle.italic : FontStyle.normal,
              fontVariations: math ? null : [FontVariation('wght', wght)])))
    ..layout();

  @override
  double width(double s) => _tp(s, kWhite).width + pad * s;
  @override
  void paint(Canvas c, double x, double base, double s, Color color) {
    final tp = _tp(s, color);
    tp.paint(c, Offset(x, base - rise * s - tp.computeDistanceToActualBaseline(TextBaseline.alphabetic)));
  }
}

/// Template box, filled or outlined.
class Bx extends Part {
  const Bx(this.filled, {this.w = .36, this.h = .4, this.rise = 0, this.pad = .06});
  final bool filled;
  final double w, h, rise, pad;
  @override
  double width(double s) => (w + pad) * s;
  @override
  void paint(Canvas c, double x, double base, double s, Color color) =>
      box(c, Rect.fromLTWH(x, base - (rise + h) * s, w * s, h * s), filled, s, color);
}

void box(Canvas c, Rect r, bool filled, double s, Color color) {
  final p = Paint()..color = color;
  if (filled) {
    c.drawRect(r, p);
  } else {
    p
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * .065;
    c.drawRect(r.deflate(s * .032), p);
  }
}

/// Anything drawn with paths in a unit system of the font size.
class Sk extends Part {
  const Sk(this.w, this.draw);
  final double w;
  final void Function(Canvas c, double s, Color color) draw;
  @override
  double width(double s) => w * s;
  @override
  void paint(Canvas c, double x, double base, double s, Color color) {
    c.save();
    c.translate(x, base);
    draw(c, s, color);
    c.restore();
  }
}

Paint _line(double s, Color color, [double k = .075]) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = s * k
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

void _poly(Canvas c, double s, Paint p, List<double> v) {
  final path = Path()..moveTo(v[0] * s, v[1] * s);
  for (var i = 2; i < v.length; i += 2) {
    path.lineTo(v[i] * s, v[i + 1] * s);
  }
  c.drawPath(path, p);
}

/// Stacked fraction of boxes; [top] and [bottom] say whether they are filled.
Sk fractionPart(bool top, bool bottom) => Sk(.72, (c, s, col) {
      box(c, Rect.fromLTWH(.12 * s, -.88 * s, .46 * s, .32 * s), top, s, col);
      _poly(c, s, _line(s, col), const [.03, -.42, .67, -.42]);
      box(c, Rect.fromLTWH(.12 * s, -.28 * s, .46 * s, .32 * s), bottom, s, col);
    });

/// Radical over a box.
Sk rootPart(bool filled) => Sk(.98, (c, s, col) {
      _poly(c, s, _line(s, col), const [.04, -.34, .14, -.4, .27, -.02, .44, -.78, .94, -.78]);
      box(c, Rect.fromLTWH(.5 * s, -.58 * s, .38 * s, .5 * s), filled, s, col);
    });

final Sk leftArrow = Sk(.95, (c, s, col) {
  _poly(c, s, _line(s, col, .09), const [.12, -.34, .85, -.34]);
  c.drawPath(
      Path()
        ..moveTo(.02 * s, -.34 * s)
        ..lineTo(.34 * s, -.55 * s)
        ..lineTo(.34 * s, -.13 * s)
        ..close(),
      Paint()..color = col);
});

final Sk doubleArrow = Sk(.98, (c, s, col) {
  final p = _line(s, col);
  _poly(c, s, p, const [.2, -.44, .74, -.44]);
  _poly(c, s, p, const [.2, -.24, .74, -.24]);
  _poly(c, s, p, const [.3, -.62, .05, -.34, .3, -.06]);
  _poly(c, s, p, const [.64, -.62, .89, -.34, .64, -.06]);
});

final Sk anglePart = Sk(.75, (c, s, col) => _poly(c, s, _line(s, col), const [.62, -.68, .06, -.03, .7, -.03]));

final Sk playPart = Sk(.6, (c, s, col) => c.drawPath(
    Path()
      ..moveTo(.08 * s, -.66 * s)
      ..lineTo(.58 * s, -.36 * s)
      ..lineTo(.08 * s, -.06 * s)
      ..close(),
    Paint()..color = col));

final Sk integralPart = Sk(1.62, (c, s, col) {
  c.drawPath(
      Path()
        ..moveTo(.5 * s, -.92 * s)
        ..cubicTo(.28 * s, -1.12 * s, .27 * s, -.75 * s, .27 * s, -.42 * s)
        ..cubicTo(.27 * s, -.1 * s, .26 * s, .34 * s, .03 * s, .14 * s),
      _line(s, col, .085));
  box(c, Rect.fromLTWH(.62 * s, -.98 * s, .3 * s, .36 * s), false, s, col);
  box(c, Rect.fromLTWH(.42 * s, -.16 * s, .3 * s, .36 * s), false, s, col);
  box(c, Rect.fromLTWH(1 * s, -.56 * s, .56 * s, .32 * s), true, s, col);
});

final Sk derivativePart = Sk(1.3, (c, s, col) {
  const Tx('d', k: .72).paint(c, .2 * s, -.52 * s, s, col);
  _poly(c, s, _line(s, col, .06), const [.02, -.4, .74, -.4]);
  const Tx('dx', k: .72).paint(c, .02 * s, .16 * s, s, col);
  box(c, Rect.fromLTWH(.86 * s, -.62 * s, .38 * s, .42 * s), true, s, col);
});

final Sk sumPart = Sk(1.2, (c, s, col) {
  _poly(c, s, _line(s, col, .08), const [.56, -.72, .16, -.72, .38, -.46, .16, -.2, .56, -.2]);
  box(c, Rect.fromLTWH(.21 * s, -1.1 * s, .3 * s, .25 * s), false, s, col);
  box(c, Rect.fromLTWH(.21 * s, -.07 * s, .3 * s, .25 * s), false, s, col);
  box(c, Rect.fromLTWH(.7 * s, -.6 * s, .44 * s, .3 * s), true, s, col);
});

/// The degree, minute and second marks of the sexagesimal key.
final Sk dmsPart = Sk(1.85, (c, s, col) {
  c.drawCircle(Offset(.24 * s, -.34 * s), .17 * s, _line(s, col, .1));
  for (var i = 0; i < 3; i++) {
    final x = (.68 + i * .42) * s;
    c.drawCircle(Offset(x, -.42 * s), .12 * s, Paint()..color = col);
    c.drawPath(
        Path()
          ..moveTo(x + .07 * s, -.44 * s)
          ..quadraticBezierTo(x + .12 * s, -.18 * s, x - .1 * s, -.08 * s),
        _line(s, col, .08));
  }
});

/// A run of parts in one colour, optionally between corner brackets.
class Legend {
  const Legend(this.color, this.parts, [this.bracket]);
  final Color color;
  final List<Part> parts;
  final Color? bracket;

  double width(double s) =>
      parts.fold(0.0, (a, p) => a + p.width(s)) + (bracket == null ? 0 : s * .7);

  void paint(Canvas c, double x, double base, double s) {
    var i = x;
    if (bracket != null) {
      final p = _line(s, bracket!, .07)..strokeCap = StrokeCap.square;
      final r = x + width(s);
      c.save();
      c.translate(x, base);
      _poly(c, s, p, const [.05, -.3, .05, -.76, .22, -.76]);
      c.translate(r - x, 0);
      _poly(c, s, p, const [-.05, -.3, -.05, -.76, -.22, -.76]);
      c.restore();
      i += s * .35;
    }
    for (final e in parts) {
      e.paint(c, i, base, s, color);
      i += e.width(s);
    }
  }
}

/// Paints [ls] in a row centred on [cx].
void paintRow(Canvas c, List<Legend> ls, double cx, double base, double s, [double gap = .45]) {
  var w = (ls.length - 1) * gap * s;
  for (final l in ls) {
    w += l.width(s);
  }
  var x = cx - w / 2;
  for (final l in ls) {
    l.paint(c, x, base, s);
    x += l.width(s) + gap * s;
  }
}
