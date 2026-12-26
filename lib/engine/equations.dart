/// EQN mode solvers.
library;

import 'dart:math' as math;
import 'dec.dart';
import 'exact.dart';
import 'functions.dart';
import 'value.dart';

/// [c] is a row-major n x (n+1) coefficient grid.
List<Num> solveLinear(int n, List<Num> c) {
  Num at(int i, int j) => c[i * (n + 1) + j];
  Mat sub(int? col) => Mat(n, n, [
        for (var i = 0; i < n; i++)
          for (var j = 0; j < n; j++) j == col ? at(i, n) : at(i, j)
      ]);
  final d = sub(null).det;
  if (d.isZero || d.v.abs().toDouble() < 1e-13 * _scale(sub(null))) mathErr();
  return [
    for (var k = 0; k < n; k++) _noSurd(sub(k).det.divide(d)),
  ];
}

double _scale(Mat m) {
  var s = 1.0;
  for (var i = 0; i < m.r; i++) {
    var t = 0.0;
    for (var j = 0; j < m.c; j++) {
      t = math.max(t, m.at(i, j).v.abs().toDouble());
    }
    s *= t;
  }
  return s;
}

/// Simultaneous solutions never use square-root form (guide E-28).
Num _noSurd(Num x) =>
    x.x != null && !x.x!.isRat ? Num(x.v) : x;

List<Value> solveQuadratic(Num a, Num b, Num c) {
  if (a.isZero) mathErr();
  final a2 = Num.i(2) * a;
  var d = b * b - Num.i(4) * a * c;
  if (d.x == null &&
      d.v.abs().toDouble() < 1e-14 * (b.v * b.v).abs().toDouble()) {
    d = Num.zero;
  }
  final m = (-b).divide(a2);
  if (d.isZero) return [m];
  final s0 = sqrtN(d.isNeg ? -d : d).divide(a2);
  final s = s0.isNeg ? -s0 : s0;
  if (d.isNeg) return [Cx(m, s), Cx(m, -s)];
  Num root(Num q) {
    final r = m + q;
    if (r.x != null) return r;
    return _polish([a, b, c], r);
  }

  return [root(s), root(-s)];
}

Dec _poly(List<Num> c, Dec x) {
  var s = Dec.zero;
  for (final k in c) {
    s = s * x + k.v;
  }
  return s;
}

Num _polish(List<Num> c, Num r) {
  final x = r.v.round(12);
  return _poly(c, x).isZero ? Num.dec(x) : Num.dec(r.v);
}

double _newton(List<double> c, double x) {
  for (var i = 0; i < 60; i++) {
    var p = 0.0, q = 0.0;
    for (final k in c) {
      q = q * x + p;
      p = p * x + k;
    }
    if (p == 0 || q == 0) break;
    final n = x - p / q;
    if ((n - x).abs() <= 1e-16 * n.abs()) return n;
    x = n;
  }
  return x;
}

List<Value> solveCubic(Num a, Num b, Num c, Num d) {
  if (a.isZero) mathErr();
  final co = [a, b, c, d];
  final rats = [for (final k in co) k.rat];
  final allRat = !rats.contains(null);
  if (allRat) {
    final A = rats[0]!, B = rats[1]!, C = rats[2]!, D = rats[3]!;
    Rat i(int n) => Rat.i(n);
    final disc = i(18) * A * B * C * D -
        i(4) * B * B * B * D +
        B * B * C * C -
        i(4) * A * C * C * C -
        i(27) * A * A * D * D;
    if (disc.isZero) {
      final q = B * B - i(3) * A * C;
      if (q.isZero) return [Num.rat(-B / (i(3) * A))];
      final dbl = (i(9) * A * D - B * C) / (i(2) * q);
      final sgl = (i(4) * A * B * C - i(9) * A * A * D - B * B * B) / (A * q);
      return (sgl - dbl).isNeg
          ? [Num.rat(sgl), Num.rat(dbl)]
          : [Num.rat(dbl), Num.rat(sgl)];
    }
  }
  // Real roots in double precision, then refine.
  final f = [for (final k in co) k.v.toDouble()];
  final p2 = f[1] / f[0], p1 = f[2] / f[0], p0 = f[3] / f[0];
  final q = (p2 * p2 - 3 * p1) / 9;
  final r = (2 * p2 * p2 * p2 - 9 * p2 * p1 + 27 * p0) / 54;
  final real = <double>[];
  if (r * r < q * q * q) {
    final th = math.acos((r / math.sqrt(q * q * q)).clamp(-1.0, 1.0));
    for (var k = 0; k < 3; k++) {
      real.add(-2 * math.sqrt(q) * math.cos((th + 2 * math.pi * k) / 3) - p2 / 3);
    }
  } else {
    var t = math.pow(r.abs() + math.sqrt(math.max(0, r * r - q * q * q)), 1 / 3)
        .toDouble();
    if (r > 0) t = -t;
    real.add(t + (t == 0 ? 0 : q / t) - p2 / 3);
  }
  for (var k = 0; k < real.length; k++) {
    real[k] = _newton(f, real[k]);
  }
  real.sort();
  Num? exactRoot;
  if (allRat) {
    for (final x in real) {
      final g = x.abs() < 1e-13 ? Rat.zero : guessRat(Dec.fromDouble(x), tol: 1e-12);
      if (g == null) continue;
      var s = Rat.zero;
      for (final k in rats) {
        s = s * g + k!;
      }
      if (s.isZero) {
        exactRoot = Num.rat(g);
        break;
      }
    }
  }
  final x0 = exactRoot ?? _polish(co, Num(Dec.fromDouble(real.first)));
  final q1 = b + a * x0;
  final q0 = c + q1 * x0;
  final rest = solveQuadratic(a, q1, q0);
  if (real.length == 3 && rest.every((e) => e is Num)) {
    final l = [x0, ...rest.cast<Num>()]..sort((m, n) => m.v.compareTo(n.v));
    return [l.first, ...l.skip(1).toList().reversed];
  }
  return [x0, ...rest];
}
