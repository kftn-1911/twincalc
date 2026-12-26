/// Elementary functions with the input ranges of guide pages E-38 and E-39.
library;

import 'dart:math' as math;
import 'dec.dart';
import 'exact.dart';
import 'value.dart';

enum Angle { deg, rad, gra }

final Rat _r12 = Rat.i(12);

/// Angle as a whole number of 15-degree units, when it is one.
int? _units(Num a, Angle u) {
  if (a.v.isZero) return 0;
  Rat? r;
  switch (u) {
    case Angle.deg:
      final q = a.rat;
      if (q == null) return null;
      r = q / Rat.i(15);
    case Angle.gra:
      final q = a.rat;
      if (q == null) return null;
      r = q * Rat.i(3, 50);
    case Angle.rad:
      if (a.x != null && a.x!.pi) {
        r = a.x!.ratValue * _r12;
      } else {
        final d = a.v.toDouble() / (Dec.pi.toDouble() / 12);
        final n = d.roundToDouble();
        if (n == 0 || n.abs() > 1e9 || (d - n).abs() > n.abs() * 2e-14) {
          return null;
        }
        r = Rat.i(n.toInt());
      }
  }
  if (!r.isInt) return null;
  return (r.n % BigInt.from(24)).toInt();
}

final Exact _s2 = Exact.sqrtOf(Rat.i(2))!, _s6 = Exact.sqrtOf(Rat.i(6))!;
final Exact _q = Exact.rat(Rat.i(1, 4)), _h = Exact.rat(Rat.i(1, 2));
final List<Exact> _sinTab = [
  Exact.ofInt(0),
  _s6.add(-_s2)!.mul(_q)!,
  _h,
  _s2.mul(_h)!,
  Exact.sqrtOf(Rat.i(3))!.mul(_h)!,
  _s6.add(_s2)!.mul(_q)!,
  Exact.ofInt(1),
];

Exact _sinUnits(int u) {
  var k = u % 24;
  var neg = false;
  if (k >= 12) {
    k -= 12;
    neg = true;
  }
  if (k > 6) k = 12 - k;
  return neg ? -_sinTab[k] : _sinTab[k];
}

void _trigRange(Dec v, Angle u) {
  final a = v.abs();
  final lim = switch (u) {
    Angle.deg => Dec.parse('9e9'),
    Angle.rad => Dec.parse('157079632.7'),
    Angle.gra => Dec.parse('1e10'),
  };
  if (a >= lim) mathErr();
}

/// sin(v + shift quarter turns) with exact decimal folding.
double _sinD(Dec v, Angle u, int quarters) {
  if (u == Angle.rad) {
    final x = v.toDouble();
    return quarters == 0 ? math.sin(x) : math.cos(x);
  }
  final quarter = Rat.i(u == Angle.deg ? 90 : 100);
  var r = Rat.fromDec(v);
  if (r == null) return quarters == 0 ? 0 : 1;
  r = r + quarter * Rat.i(quarters);
  final full = quarter * Rat.i(4), half = quarter * Rat.i(2);
  final t = r / full;
  r = r - full * Rat(_floor(t), BigInt.one);
  var neg = false;
  if (!(r - half).isNeg) {
    r = r - half;
    neg = true;
  }
  if (!(r - quarter).isNeg) r = half - r;
  final s = math.sin(r.toDec().toDouble() / quarter.toDec().toDouble() * math.pi / 2);
  return neg ? -s : s;
}

BigInt _floor(Rat r) {
  final q = r.n ~/ r.d;
  return r.isNeg && q * r.d != r.n ? q - BigInt.one : q;
}

Num sinN(Num a, Angle u) {
  _trigRange(a.v, u);
  final k = _units(a, u);
  if (k != null) return Num.exact(_sinUnits(k));
  return Num(Dec.fromDouble(_sinD(a.v, u, 0)));
}

Num cosN(Num a, Angle u) {
  _trigRange(a.v, u);
  final k = _units(a, u);
  if (k != null) return Num.exact(_sinUnits(k + 6));
  return Num(Dec.fromDouble(_sinD(a.v, u, 1)));
}

Num tanN(Num a, Angle u) {
  _trigRange(a.v, u);
  final k = _units(a, u);
  if (k != null) {
    final c = _sinUnits(k + 6);
    if (c.isZero) mathErr();
    return Num.exact(_sinUnits(k).div(c)!);
  }
  if (u == Angle.rad) return Num(Dec.fromDouble(math.tan(a.v.toDouble())));
  final c = _sinD(a.v, u, 1);
  if (c == 0) mathErr();
  return Num(Dec.fromDouble(_sinD(a.v, u, 0) / c));
}

Num _fromRad(double r, Angle u) => Num.dec(Dec.fromDouble(switch (u) {
      Angle.deg => r * 180 / math.pi,
      Angle.rad => r,
      Angle.gra => r * 200 / math.pi,
    }));

Num asinN(Num a, Angle u) {
  if (a.v.abs() > Dec.one) mathErr();
  return _fromRad(math.asin(a.v.toDouble()), u);
}

Num acosN(Num a, Angle u) {
  if (a.v.abs() > Dec.one) mathErr();
  return _fromRad(math.acos(a.v.toDouble()), u);
}

Num atanN(Num a, Angle u) => _fromRad(math.atan(a.v.toDouble()), u);
Num atan2N(Num y, Num x, Angle u) {
  if (x.isZero && y.isZero) mathErr();
  return _fromRad(math.atan2(y.v.toDouble(), x.v.toDouble()), u);
}

final Dec _expMax = Dec.parse('230.2585092');

Num sinhN(Num a) {
  if (a.v.abs() > _expMax) mathErr();
  final x = a.v.toDouble();
  if (x.abs() < 0.02) {
    final s = x * x;
    return Num.dec(Dec.fromDouble(x * (1 + s / 6 * (1 + s / 20 * (1 + s / 42)))));
  }
  return Num.dec(Dec.fromDouble((math.exp(x) - math.exp(-x)) / 2));
}

Num coshN(Num a) {
  if (a.v.abs() > _expMax) mathErr();
  final x = a.v.toDouble();
  return Num.dec(Dec.fromDouble((math.exp(x) + math.exp(-x)) / 2));
}

Num tanhN(Num a) {
  final x = a.v.toDouble();
  if (x.abs() > 40) return Num.i(x.sign.toInt());
  if (x.abs() < 0.02) {
    final s = x * x;
    return Num.dec(Dec.fromDouble(
        x * (1 - s / 3 + 2 * s * s / 15 - 17 * s * s * s / 315)));
  }
  final p = math.exp(2 * x);
  return Num.dec(Dec.fromDouble((p - 1) / (p + 1)));
}

Num asinhN(Num a) {
  final x = a.v.toDouble();
  if (x.abs() > 4.999999999e99) mathErr();
  final t = x.abs();
  double r;
  if (t < 0.02) {
    final s = t * t;
    r = t * (1 - s / 6 + 3 * s * s / 40 - 15 * s * s * s / 336);
  } else {
    r = math.log(t + math.sqrt(t * t + 1));
  }
  return Num.dec(Dec.fromDouble(x < 0 ? -r : r));
}

Num acoshN(Num a) {
  final x = a.v.toDouble();
  if (x < 1 || x > 4.999999999e99) mathErr();
  return Num.dec(Dec.fromDouble(math.log(x + math.sqrt((x - 1) * (x + 1)))));
}

Num atanhN(Num a) {
  final x = a.v.toDouble();
  if (x.abs() > 9.999999999e-1) mathErr();
  if (x.abs() < 0.02) {
    final s = x * x;
    return Num.dec(Dec.fromDouble(x * (1 + s / 3 + s * s / 5 + s * s * s / 7)));
  }
  return Num.dec(Dec.fromDouble(math.log((1 + x) / (1 - x)) / 2));
}

Num lnN(Num a) {
  if (a.v.sign <= 0) mathErr();
  return Num.dec(Dec.fromDouble(math.log(a.v.toDouble())));
}

Num log10N(Num a) {
  if (a.v.sign <= 0) mathErr();
  if (a.v.m == 100000000000000) return Num.i(a.v.e);
  return Num.dec(Dec.fromDouble(math.log(a.v.toDouble()) / math.ln10));
}

Num logN(Num base, Num a) {
  if (base.v.sign <= 0 || base.v == Dec.one || a.v.sign <= 0) mathErr();
  return Num.dec(Dec.fromDouble(
      math.log(a.v.toDouble()) / math.log(base.v.toDouble())));
}

Num expN(Num a) {
  if (a.v > _expMax) mathErr();
  if (a.isZero) return Num.one;
  if (a.v == Dec.one) return Num(Dec.euler);
  return Num.dec(Dec.fromDouble(math.exp(a.v.toDouble())));
}

Num exp10N(Num a) {
  if (a.v >= Dec.fromInt(100)) mathErr();
  return powN(Num.i(10), a);
}

Num sqrtN(Num a) {
  if (a.v.isNeg) mathErr();
  final r = a.rat;
  final x = r == null ? null : Exact.sqrtOf(r);
  if (x != null) {
    return Num.exact(x, a.k == K.integer ? K.decimal : a.k);
  }
  return Num.dec(Dec.fromDouble(math.sqrt(a.v.toDouble())));
}

Num cbrtN(Num a) => rootN(Num.i(3), a);

/// x-th root of y.
Num rootN(Num x, Num y) {
  if (x.isZero) mathErr();
  if (y.isZero) return x.isNeg ? mathErr() : Num.zero;
  if (x.v == Dec.two) return sqrtN(y);
  final inv = Num.one.divide(x);
  final r = powN(y, inv);
  final yr = y.rat;
  if (yr != null && x.isInt && x.v.abs() <= Dec.fromInt(100)) {
    // Recognise exact rational roots, e.g. the cube root of 8/27.
    final g = guessRat(r.v);
    if (g != null) {
      var t = Rat.one;
      final n = x.v.toInt();
      for (var i = 0; i < n.abs() && t.sane; i++) {
        t = t * g;
      }
      if (n < 0) t = Rat.one / t;
      if (t == yr) return Num.rat(g, y.k);
    }
  }
  return r;
}

Num powN(Num a, Num b) {
  if (a.isZero) return b.v.sign <= 0 ? mathErr() : Num.zero;
  if (b.isInt && b.v.e < 14) {
    final n = b.v.toInt();
    if (a.x != null && !a.x!.pi && n.abs() < 2000) {
      final r = a.rat;
      if (r != null) {
        if (n.abs() * math.max(r.n.bitLength, r.d.bitLength) < 1400) {
          final p = Rat(r.n.pow(n.abs()), r.d.pow(n.abs()));
          final q = n < 0 ? Rat.one / p : p;
          if (q.sane) return Num.rat(q, a.k == K.fraction ? K.fraction : K.decimal);
          return Num.dec(q.toDec());
        }
      } else if (n.abs() <= 16) {
        Exact? p = Exact.ofInt(1);
        for (var i = 0; i < n.abs() && p != null; i++) {
          p = p.mul(a.x!);
        }
        if (n < 0) p = p?.inverse();
        if (p != null) return Num.exact(p);
      }
    }
    final d = math.pow(a.v.abs().toDouble(), n.toDouble()).toDouble();
    return Num.dec(Dec.fromDouble(a.isNeg && n.isOdd ? -d : d));
  }
  final r = b.rat ?? guessRat(b.v);
  final e = r != null ? r.n.toDouble() / r.d.toDouble() : b.v.toDouble();
  var neg = false;
  if (a.isNeg) {
    if (r == null || r.d.isEven) mathErr();
    neg = r.n.isOdd;
  }
  final d = math.pow(a.v.abs().toDouble(), e).toDouble();
  return Num.dec(Dec.fromDouble(neg ? -d : d));
}

int _natural(Num a, [int maxE = 10]) {
  if (!a.isInt || a.isNeg || a.v.e >= maxE) mathErr();
  return a.v.toInt();
}

Num _big(BigInt b) => Num(Dec.fromBig(b, 0),
    b.bitLength < 100 ? Exact.rat(Rat(b, BigInt.one)) : null, K.integer);

Num factN(Num a) {
  final n = _natural(a);
  if (n > 69) mathErr();
  var r = BigInt.one;
  for (var i = 2; i <= n; i++) {
    r *= BigInt.from(i);
  }
  return _big(r);
}

final BigInt _lim100 = bigPow10(100);

Num permN(Num a, Num b) {
  final n = _natural(a), r = _natural(b);
  if (r > n) mathErr();
  var p = BigInt.one;
  for (var i = 0; i < r; i++) {
    p *= BigInt.from(n - i);
    if (p >= _lim100) mathErr();
  }
  return _big(p);
}

Num combN(Num a, Num b) {
  final n = _natural(a);
  var r = _natural(b);
  if (r > n) mathErr();
  if (n - r < r) r = n - r;
  var p = BigInt.one;
  for (var i = 0; i < r; i++) {
    p = p * BigInt.from(n - i) ~/ BigInt.from(i + 1);
    if (p >= _lim100) mathErr();
  }
  return _big(p);
}

/// Standard normal cumulative distribution.
double normalP(double t) {
  final x = t.abs();
  double tail;
  if (x < 3) {
    var term = x, s = x;
    for (var k = 1; k < 200; k++) {
      term *= x * x / (2 * k + 1);
      s += term;
      if (term < 1e-18 * s) break;
    }
    tail = 0.5 - s * math.exp(-x * x / 2) / math.sqrt(2 * math.pi);
  } else {
    var f = 0.0;
    for (var k = 120; k > 0; k--) {
      f = k / (x + f);
    }
    tail = math.exp(-x * x / 2) / math.sqrt(2 * math.pi) / (x + f);
  }
  return t >= 0 ? 1 - tail : tail;
}
