/// The keys and their drawing.
library;

import 'dart:math' as math;
import 'package:flutter/widgets.dart' hide Key;
import '../device/keys.dart';
import 'layout.dart';
import 'legends.dart';

/// Behind everything, and under the system bars.
const kBackground = Color(0xff14213a);

enum KeyLook { shift, alpha, system, pad, function, number, clear, equals }

class KeySpec {
  const KeySpec(this.key, this.look, this.rect, this.label, this.above, {this.size = 34});
  final Key key;
  final KeyLook look;
  final Rect rect;

  /// Printed on the key; the arrows draw a chevron instead.
  final List<Part> label;

  /// Printed on the casing above the key.
  final List<Legend> above;
  final double size;
}

const _brk = Color(0xff8f86c9);
const _abcBrk = Color(0xff4f9c93);
const _navy = kBackground;
const _cream = Color(0xfff3ead9);
const _coral = Color(0xffc8452f);

Legend _y(List<Part> p, [Color? b]) => Legend(kShift, p, b);
Legend _yt(String s, [Color? b]) => Legend(kShift, [Tx(s)], b);
Legend _r(String s, [Color? b]) => Legend(kAlpha, [Tx(s)], b);
Legend _b(String s) => Legend(kBase, [Tx(s)]);
const _x = Tx('x', math: true, k: 1.25);
const _inv = Tx('−1', k: .62, rise: .42);

/// Every key at its place in [l].
List<KeySpec> keysFor(FaceLayout l) {
  KeySpec blk(Key k, int col, int row, List<Part> label, List<Legend> above, [double size = 35]) =>
      KeySpec(k, KeyLook.function, l.function(col, row), label, above, size: size * l.functionText);
  KeySpec low(Key k, int col, int row, List<Part> label, List<Legend> above, [double size = 55]) =>
      KeySpec(k, switch (k) {
            Key.del || Key.ac => KeyLook.clear,
            Key.eq => KeyLook.equals,
            _ => KeyLook.number,
          },
          l.number(col, row), label, above,
          size: size * l.numberText);
  List<Part> t(String s) => [Tx(s)];
  return [
    KeySpec(Key.shift, KeyLook.shift, l.control(0), t('SHIFT'), const [], size: 23 * l.functionText),
    KeySpec(Key.alpha, KeyLook.alpha, l.control(1), t('ALPHA'), const [], size: 23 * l.functionText),
    KeySpec(Key.up, KeyLook.pad, l.arrow(0, -1), const [], const []),
    KeySpec(Key.down, KeyLook.pad, l.arrow(0, 1), const [], const []),
    KeySpec(Key.left, KeyLook.pad, l.arrow(-1, 0), const [], const []),
    KeySpec(Key.right, KeyLook.pad, l.arrow(1, 0), const [], const []),
    KeySpec(Key.mode, KeyLook.system, l.control(2), t('MODE'), [_yt('SETUP')], size: 23 * l.functionText),
    KeySpec(Key.on, KeyLook.system, l.control(3), t('ON'), const [], size: 23 * l.functionText),
    blk(Key.calc, 0, 0, t('CALC'), [_yt('SOLVE'), _r('=')], 32),
    blk(Key.integ, 1, 0, [integralPart], [_y([derivativePart]), _r(':')], 31),
    blk(Key.inv, 4, 0, const [_x, _inv], [_y(const [Tx('x!', math: true, k: 1.15)])], 38),
    blk(Key.logb, 5, 0, const [
      Tx('log', pad: .03),
      Bx(true, w: .26, h: .28, rise: -.06),
      Bx(false, w: .28, h: .62, rise: .02, pad: 0),
    ], [_y([sumPart])], 33),
    blk(Key.frac, 0, 1, [fractionPart(true, false)],
        [_y([const Bx(true, w: .36, h: .34, rise: .22), fractionPart(false, false)])], 36),
    blk(Key.sqrt, 1, 1, [rootPart(true)], [_y([const Tx('3', k: .66, rise: .34), rootPart(true)])], 36),
    blk(Key.sq, 2, 1, const [_x, Tx('2', k: .62, rise: .42)],
        [_y(const [_x, Tx('3', k: .62, rise: .42)]), _b('DEC')], 38),
    blk(Key.pow, 3, 1, const [_x, Bx(true, w: .3, h: .34, rise: .4)],
        [_y([const Bx(true, w: .27, h: .32, rise: .42, pad: -.06), rootPart(false)]), _b('HEX')], 38),
    blk(Key.log, 4, 1, t('log'), [_y(const [Tx('10'), Bx(true, w: .3, h: .34, rise: .42)]), _b('BIN')]),
    blk(Key.ln, 5, 1, t('ln'),
        [_y(const [Tx('e', math: true, k: 1.25), Bx(true, w: .3, h: .34, rise: .42)]), _b('OCT')]),
    blk(Key.neg, 0, 2, t('(−)'), [_y([anglePart], _brk), _r('A', _abcBrk)]),
    blk(Key.dms, 1, 2, [dmsPart], [_y([leftArrow]), _r('B', _abcBrk)]),
    blk(Key.hyp, 2, 2, t('hyp'), [_yt('Abs'), _r('C', _abcBrk)], 34),
    blk(Key.sin, 3, 2, t('sin'), [_y(const [Tx('sin'), _inv]), _r('D', _abcBrk)], 34),
    blk(Key.cos, 4, 2, t('cos'), [_y(const [Tx('cos'), _inv]), _r('E', _abcBrk)], 34),
    blk(Key.tan, 5, 2, t('tan'), [_y(const [Tx('tan'), _inv]), _r('F', _abcBrk)], 34),
    blk(Key.rcl, 0, 3, t('RCL'), [_yt('STO')], 33),
    blk(Key.eng, 1, 3, t('ENG'), [_y([leftArrow]), const Legend(kBase, [Tx('i', math: true, k: 1.25)])], 33),
    blk(Key.lp, 2, 3, t('('), [_yt('%')]),
    blk(Key.rp, 3, 3, t(')'), [_y(const [Tx(',', k: 1.5)]), _r('X')]),
    blk(Key.sd, 4, 3, [const Tx('S'), doubleArrow, const Tx('D')], [
      _y([
        const Tx('a', k: .95),
        const Sk(.42, _bOverC),
        doubleArrow,
        const Sk(.42, _dOverC),
      ]),
      _r('Y')
    ], 31),
    blk(Key.mplus, 5, 3, t('M+'), [_yt('M−'), _r('M')]),
    low(Key.d7, 0, 0, t('7'), [_yt('CONST')]),
    low(Key.d8, 1, 0, t('8'), [_yt('CONV')]),
    low(Key.d9, 2, 0, t('9'), [_yt('CLR')]),
    low(Key.del, 3, 0, t('DEL'), [_yt('INS')], 41),
    low(Key.ac, 4, 0, t('AC'), [_yt('OFF')], 43),
    low(Key.d4, 0, 1, t('4'), [_yt('MATRIX', _brk)]),
    low(Key.d5, 1, 1, t('5'), [_yt('VECTOR', _brk)]),
    low(Key.d6, 2, 1, t('6'), const []),
    low(Key.mul, 3, 1, t('×'), [_y(const [Tx('n', math: true, k: 1.1), Tx('P'), Tx('r', math: true, k: 1.1)])]),
    low(Key.div, 4, 1, t('÷'), [_y(const [Tx('n', math: true, k: 1.1), Tx('C'), Tx('r', math: true, k: 1.1)])]),
    low(Key.d1, 0, 2, t('1'), [_yt('STAT', _brk)]),
    low(Key.d2, 1, 2, t('2'), [_yt('CMPLX', _brk)]),
    low(Key.d3, 2, 2, t('3'), [_yt('BASE', _brk)]),
    low(Key.add, 3, 2, t('+'), [_yt('Pol')]),
    low(Key.sub, 4, 2, t('−'), [_yt('Rec')]),
    low(Key.d0, 0, 3, t('0'), [_yt('Rnd')]),
    low(Key.dot, 1, 3, const [Bx(true, w: 0, h: 0, pad: 0), Sk(.3, _dot)], [_yt('Ran#'), _r('RanInt')]),
    low(Key.exp, 2, 3, const [Tx('×10', k: .95), Tx('x', math: true, k: .85, rise: .38)],
        [_yt('π'), const Legend(kAlpha, [Tx('e', math: true, k: 1.25)])], 40),
    low(Key.ans, 3, 3, t('Ans'), [_y([const Tx('DRG', pad: .1), playPart])], 41),
    low(Key.eq, 4, 3, t('='), const []),
  ];
}

void _dot(Canvas c, double s, Color col) =>
    c.drawCircle(Offset(.15 * s, -.24 * s), .1 * s, Paint()..color = col);
void _stack(Canvas c, double s, Color col, String a, String b) {
  Tx(a, k: .68).paint(c, .04 * s, -.5 * s, s, col);
  c.drawRect(Rect.fromLTWH(0, -.4 * s, .4 * s, .06 * s), Paint()..color = col);
  Tx(b, k: .68).paint(c, .04 * s, .12 * s, s, col);
}

void _bOverC(Canvas c, double s, Color col) => _stack(c, s, col, 'b', 'c');
void _dOverC(Canvas c, double s, Color col) => _stack(c, s, col, 'd', 'c');

/// Everything that never changes: header, screen frame, panels, legends.
class ShellPainter extends CustomPainter {
  const ShellPainter(this.layout, this.keys);
  final FaceLayout layout;
  final List<KeySpec> keys;

  @override
  void paint(Canvas c, Size size) {
    _head(c);
    c.drawRRect(RRect.fromRectAndRadius(layout.lcd.inflate(14), const Radius.circular(22)),
        Paint()..color = const Color(0xff0a1120));
    // One quiet panel behind the number block.
    c.drawRRect(RRect.fromRectAndRadius(layout.numbers, const Radius.circular(28)),
        Paint()..color = const Color(0xff1c2c4a));
    final pad = layout.arrows;
    c.drawRRect(RRect.fromRectAndRadius(pad, Radius.circular(pad.shortestSide / 2)),
        Paint()..color = const Color(0xff0d172a));
    for (final k in keys) {
      _above(c, k);
    }
  }

  /// The app's own mark and name.
  void _head(Canvas c) {
    c.save();
    c.translate(layout.header.dx, layout.header.dy + 14);
    RRect tile(double x, double y) => RRect.fromRectAndRadius(Rect.fromLTWH(x, y, 32, 43), const Radius.circular(9));
    c.drawRRect(tile(17, 0), Paint()..color = kShift);
    c.drawRRect(tile(0, 9).inflate(3), Paint()..color = kBackground);
    c.drawRRect(tile(0, 9), Paint()..color = _cream);
    for (final y in const [24.0, 33.0]) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(7, y, 18, 4.5), const Radius.circular(2.25)),
          Paint()..color = kBackground);
    }
    const Legend(_cream, [Tx('twin', wght: 400), Tx('calc', wght: 900)]).paint(c, 64, 40, 40);
    c.restore();
  }

  void _above(Canvas c, KeySpec k) {
    if (k.above.isEmpty) return;
    final r = k.rect;
    final gap = switch (k.look) { KeyLook.function || KeyLook.system => 13, _ => 9 };
    final tight = k.key == Key.sd || k.key == Key.dot;
    paintRow(c, k.above, r.center.dx, r.top - gap, tight ? 20 : 22, tight ? .3 : .45);
  }

  @override
  bool shouldRepaint(ShellPainter o) => o.layout != layout;
}

/// One key cap; [down] is 0 at rest and 1 when fully pressed.
class KeyPainter extends CustomPainter {
  const KeyPainter(this.spec, this.down);
  final KeySpec spec;
  final double down;

  /// Room around the cap for its well and shadow.
  static const double margin = 8;

  @override
  void paint(Canvas c, Size size) {
    final cap = Rect.fromLTWH(margin, margin, spec.rect.width, spec.rect.height);
    final (face, edge, ink) = switch (spec.look) {
      KeyLook.shift => (kShift, const Color(0xffa8701c), _navy),
      KeyLook.alpha => (kAlpha, const Color(0xff2f8a7d), _navy),
      KeyLook.system => (const Color(0xffb9c6dd), const Color(0xff7787a6), _navy),
      KeyLook.pad => (const Color(0xff3d5680), const Color(0xff263858), _cream),
      KeyLook.function => (const Color(0xff2e4367), const Color(0xff1d2c47), _cream),
      KeyLook.number => (_cream, const Color(0xffb5a98f), _navy),
      KeyLook.clear => (_coral, const Color(0xff852a1c), const Color(0xffffffff)),
      KeyLook.equals => (kShift, const Color(0xffa8701c), _navy),
    };
    final shape = RRect.fromRectAndRadius(cap, Radius.circular(switch (spec.look) {
      KeyLook.number || KeyLook.clear || KeyLook.equals => 22,
      KeyLook.pad => 24,
      _ => 18,
    }));
    // A flat cap on a darker edge; pressing sinks the cap onto it.
    c.drawRRect(shape.shift(const Offset(0, 5)), Paint()..color = edge);
    c.save();
    c.translate(0, 4 * down);
    c.drawRRect(shape, Paint()..color = Color.lerp(face, edge, .35 * down)!);
    if (spec.look == KeyLook.pad) {
      _chevron(c, cap.center, ink);
    } else {
      final s = spec.size;
      final wght = spec.look == KeyLook.function || spec.look == KeyLook.number ? 500.0 : 700.0;
      final label = [for (final p in spec.label) p is Tx && !p.math ? p.weight(wght) : p];
      paintRow(c, [Legend(ink, label)], cap.center.dx, cap.center.dy + s * .36, s);
    }
    c.restore();
  }

  void _chevron(Canvas c, Offset o, Color ink) {
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(switch (spec.key) { Key.right => math.pi / 2, Key.down => math.pi, Key.left => -math.pi / 2, _ => 0 });
    c.drawPath(
        Path()
          ..moveTo(-14, 7)
          ..lineTo(0, -8)
          ..lineTo(14, 7),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = ink);
    c.restore();
  }

  @override
  bool shouldRepaint(KeyPainter o) => o.down != down || o.spec != spec;
}
