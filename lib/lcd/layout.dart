/// Lays out two-dimensional mathematics on the display grid.
library;

import 'dart:math' as math;
import '../engine/nodes.dart';
import 'font.dart';
import 'sheet.dart';

class CursorSpot {
  CursorSpot(this.x, this.axis, this.sz);
  final int x, axis;
  final Sz sz;
}

/// A laid-out piece of mathematics; [up]/[dn] are rows above/below the axis.
class Box {
  Box(this.w, this.up, this.dn, this.paint);
  final int w, up, dn;
  final void Function(Pen p, int x, int axis) paint;
  int get h => up + dn + 1;
}

/// Drawing target that can also just record cursor positions.
class Pen {
  Pen(this.sheet);
  final Sheet? sheet;
  final Map<Seq, List<CursorSpot>> spots = {};
  void rect(int x, int y, int w, int h) => sheet?.rect(x, y, w, h);
  void text(String t, Sz s, int x, int y) => sheet?.text(t, s, x, y, fill: true);
  void stroke(List<double> points, {bool smooth = false}) => sheet?.stroke(points, smooth: smooth);
}

Box _text(String t, Sz s) {
  final n = t.runes.length;
  return Box(n * s.adv, s.axis, s.h - 1 - s.axis, (p, x, a) => p.text(t, s, x, a - s.axis));
}

Box layoutSeq(Seq s, Sz z, {bool slot = false}) {
  if (s.isEmpty) {
    if (!slot) {
      return Box(0, z.axis, z.h - 1 - z.axis, (p, x, a) {
        p.spots[s] = [CursorSpot(x, a, z)];
      });
    }
    final h = z == Sz.large ? 7 : 6;
    final up = z == Sz.large ? 3 : 3;
    return Box(6, math.max(up, z.axis), math.max(h - 1 - up, z.h - 1 - z.axis),
        (p, x, a) {
      p.rect(x, a - up, 5, 1);
      p.rect(x, a - up + h - 1, 5, 1);
      p.rect(x, a - up, 1, h);
      p.rect(x + 4, a - up, 1, h);
      p.spots[s] = [CursorSpot(x, a, z)];
    });
  }
  final boxes = <Box>[];
  final shift = <int>[];
  var up = z.axis, dn = z.h - 1 - z.axis;
  var prevUp = z.axis;
  for (var k0 = 0; k0 < s.length; k0++) {
    final n = s.nodes[k0];
    Box b;
    var lift = 0;
    if (n is Sym) {
      b = _text(tokenLabel(n.id), z);
      prevUp = z.axis;
    } else {
      final t = n as Tpl;
      if (t.kind == T.pow) {
        // The exponent after a raised x10 is tiny so ten digits still fit.
        final sci = k0 > 0 && s.idAt(k0 - 1) == 'E';
        b = layoutSeq(t.slots[0], sci ? Sz.tiny : Sz.medium, slot: true);
        // Bottom of the exponent overlaps the top rows of the base.
        lift = prevUp - (z == Sz.large ? 3 : 1) + b.dn;
        prevUp = lift + b.up;
      } else {
        b = _tpl(t, z);
        prevUp = b.up;
      }
    }
    boxes.add(b);
    shift.add(lift);
    up = math.max(up, b.up + lift);
    dn = math.max(dn, b.dn - lift);
  }
  final w = boxes.fold(0, (a, b) => a + b.w);
  return Box(w, up, dn, (p, x, a) {
    final spots = <CursorSpot>[];
    var i = x;
    for (var k = 0; k < boxes.length; k++) {
      spots.add(CursorSpot(i, a, z));
      boxes[k].paint(p, i, a - shift[k]);
      i += boxes[k].w;
    }
    spots.add(CursorSpot(i, a, z));
    p.spots[s] = spots;
  });
}

Box _radical(Box c, [Box? index]) {
  final iw = index == null ? 0 : math.max(0, index.w - 2);
  final up = math.max(c.up + 2, index == null ? 0 : index.h + 1);
  return Box(c.w + 6 + iw, up, c.dn, (p, x, a) {
    final top = a - c.up - 2, bot = a + c.dn;
    final o = x + iw;
    p.stroke([o + .3, bot - 1.6, o + 1.2, bot - 2.2, o + 2.2, bot + .6, o + 3.6, top + .5, o + c.w + 6, top + .5]);
    c.paint(p, o + 5, a);
    if (index != null) index.paint(p, x, a - up + index.up);
  });
}

Box _fraction(Box n, Box d) {
  final w = math.max(n.w, d.w);
  return Box(w + 2, n.h + 1, d.h + 1, (p, x, a) {
    p.rect(x, a, w + 1, 1);
    n.paint(p, x + 1 + (w - n.w) ~/ 2, a - 2 - n.dn);
    d.paint(p, x + 1 + (w - d.w) ~/ 2, a + 2 + d.up);
  });
}

Box _hcat(List<Box> l) {
  final w = l.fold(0, (a, b) => a + b.w);
  return Box(w, l.map((b) => b.up).reduce(math.max),
      l.map((b) => b.dn).reduce(math.max), (p, x, a) {
    var i = x;
    for (final b in l) {
      b.paint(p, i, a);
      i += b.w;
    }
  });
}

Box _sup(Box base, Box e, int overlap) {
  final lift = base.up - overlap + e.dn;
  return Box(base.w + e.w, math.max(base.up, lift + e.up), base.dn, (p, x, a) {
    base.paint(p, x, a);
    e.paint(p, x + base.w, a - lift);
  });
}

Box _bar(int up, int dn) => Box(3, up, dn, (p, x, a) => p.rect(x + 1, a - up, 1, up + dn + 1));

Box _tpl(Tpl t, Sz z) {
  Box sl(int i, Sz s) => layoutSeq(t.slots[i], s, slot: true);
  const m = Sz.medium;
  final ov = z == Sz.large ? 3 : 1;
  switch (t.kind) {
    case T.frac:
      return _fraction(sl(0, m), sl(1, m));
    case T.mix:
      return _hcat([sl(0, z), _fraction(sl(1, m), sl(2, m))]);
    case T.sqrt:
      return _radical(sl(0, z));
    case T.cbrt:
      return _radical(sl(0, z), Box(4, 2, 2, (p, x, a) => p.text('3', Sz.tiny, x, a - 2)));
    case T.xrt:
      return _radical(sl(1, z), sl(0, m));
    case T.pow:
      return sl(0, m);
    case T.ten:
      return _sup(_text('10', z), sl(0, m), ov);
    case T.exp:
      return _sup(_text('\uE002', z), sl(0, m), ov);
    case T.logb:
      final b = sl(0, m), a0 = sl(1, z);
      final log = _text('log', z);
      final sub = Box(b.w, 0, 2 + b.h, (p, x, a) => b.paint(p, x, a + 2 + b.up));
      return _hcat([log, sub, _text('(', z), a0, _text(')', z)]);
    case T.abs:
      final c = sl(0, z);
      return _hcat([_bar(c.up, c.dn), c, _bar(c.up, c.dn)]);
    case T.integ:
      final f = sl(0, z), lo = sl(1, m), hi = sl(2, m);
      final s = math.max(6, math.max(f.up, f.dn) + 1);
      final hu = s - 3, ld = s - 3; // limit edges relative to the axis
      final sign = Box(6 + math.max(lo.w, hi.w), hu + hi.h - 1, ld + lo.h - 1,
          (p, x, a) {
        p.stroke([
          x + .3, a + s - .2, x + 1.1, a + s + .9, x + 2.4, a + s - .4, x + 2.5, a + .5, //
          x + 2.6, a - s + 1.4, x + 3.9, a - s + .1, x + 4.7, a - s + 1.2,
        ], smooth: true);
        hi.paint(p, x + 6, a - hu - hi.dn);
        lo.paint(p, x + 5, a + ld + lo.up);
      });
      return _hcat([
        Box(sign.w, math.max(sign.up, s), math.max(sign.dn, s), sign.paint),
        f,
        _text('dx', z)
      ]);
    case T.diff:
      final f = sl(0, z), at = _hcat([_text('x=', m), sl(1, m)]);
      final sub = Box(at.w, 0, 1 + at.h, (p, x, a) => at.paint(p, x, a + 1 + at.up));
      return _hcat([
        _fraction(_text('d', m), _text('dx', m)),
        _text('(', z), f, _text(')', z), //
        _bar(math.max(f.up, 4), math.max(f.dn, 6)), sub,
      ]);
    case T.sum:
      final f = sl(0, z);
      final lo = _hcat([_text('x=', m), sl(1, m)]), hi = sl(2, m);
      final g = _text('Σ', Sz.large);
      final w = math.max(lo.w, math.max(hi.w, g.w));
      final sign = Box(w, 4 + 1 + hi.h, 4 + 1 + lo.h, (p, x, a) {
        g.paint(p, x + (w - g.w) ~/ 2, a);
        hi.paint(p, x + (w - hi.w) ~/ 2, a - 6 - hi.dn);
        lo.paint(p, x + (w - lo.w) ~/ 2, a + 6 + lo.up);
      });
      return _hcat([sign, _text('(', z), f, _text(')', z)]);
  }
}
