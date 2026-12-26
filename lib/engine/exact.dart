/// Exact rational, surd and pi forms used by Natural Display results.
library;

import 'dart:math' as math;
import 'dec.dart';

class Rat {
  Rat._(this.n, this.d);
  factory Rat(BigInt n, BigInt d) {
    if (d == BigInt.zero) mathErr();
    final g = n.gcd(d);
    var a = n, b = d;
    if (g > BigInt.one) {
      a = a ~/ g;
      b = b ~/ g;
    }
    if (b.isNegative) {
      a = -a;
      b = -b;
    }
    return Rat._(a, b);
  }
  factory Rat.i(int n, [int d = 1]) => Rat(BigInt.from(n), BigInt.from(d));
  final BigInt n, d;

  static final Rat zero = Rat.i(0);
  static final Rat one = Rat.i(1);

  Rat operator +(Rat o) => Rat(n * o.d + o.n * d, d * o.d);
  Rat operator -(Rat o) => Rat(n * o.d - o.n * d, d * o.d);
  Rat operator *(Rat o) => Rat(n * o.n, d * o.d);
  Rat operator /(Rat o) => Rat(n * o.d, d * o.n);
  Rat operator -() => Rat._(-n, d);
  Rat abs() => Rat._(n.abs(), d);
  bool get isZero => n == BigInt.zero;
  bool get isInt => d == BigInt.one;
  bool get isNeg => n.isNegative;
  Dec toDec() => Dec.ratio(n, d);
  bool get sane => n.bitLength < 110 && d.bitLength < 110;

  @override
  bool operator ==(Object o) => o is Rat && o.n == n && o.d == d;
  @override
  int get hashCode => Object.hash(n, d);
  @override
  String toString() => '$n/$d';

  static Rat? fromDec(Dec v) {
    if (v.isZero) return zero;
    final k = v.e - (v.digits.length - 1);
    final b = BigInt.parse(v.digits) * (v.isNeg ? -BigInt.one : BigInt.one);
    if (k >= 0) return k > 20 ? null : Rat(b * bigPow10(k), BigInt.one);
    return k < -20 ? null : Rat(b, bigPow10(-k));
  }
}

BigInt isqrt(BigInt n) {
  if (n < BigInt.two) return n;
  var x = BigInt.one << ((n.bitLength + 1) ~/ 2);
  while (true) {
    final y = (x + n ~/ x) >> 1;
    if (y >= x) return x;
    x = y;
  }
}

/// Sum of at most two terms c*sqrt(r) (r square-free; r == 1 is rational),
/// or a single rational multiple of pi.
class Exact {
  Exact._(this.terms, this.pi);
  final Map<int, Rat> terms;
  final bool pi;

  static Exact rat(Rat r) => Exact._(r.isZero ? {} : {1: r}, false);
  static Exact ofInt(int i) => rat(Rat.i(i));
  static Exact piTimes(Rat r) =>
      r.isZero ? rat(r) : Exact._({1: r}, true);

  /// Applies the documented limits of the square-root display form.
  static Exact? _mk(Map<int, Rat> t, [bool pi = false]) {
    t.removeWhere((_, v) => v.isZero);
    if (t.isEmpty) return Exact._({}, false);
    if (t.length > 2) return null;
    final surd = t.keys.any((k) => k != 1);
    for (final en in t.entries) {
      if (!en.value.sane) return null;
      if (surd) {
        final a = en.value.n.abs(), c = en.value.d;
        final h = BigInt.from(100);
        if (a >= h || c >= h || en.key >= 1000) return null;
      }
    }
    return Exact._(t, pi);
  }

  bool get isRat => !pi && (terms.isEmpty || (terms.length == 1 && terms.containsKey(1)));
  Rat get ratValue => terms[1] ?? Rat.zero;
  bool get isZero => terms.isEmpty;

  Exact operator -() =>
      Exact._({for (final e in terms.entries) e.key: -e.value}, pi);

  Exact? add(Exact o) {
    if (isZero) return o;
    if (o.isZero) return this;
    if (pi != o.pi) return null;
    final t = Map<int, Rat>.of(terms);
    o.terms.forEach((k, v) => t[k] = (t[k] ?? Rat.zero) + v);
    return _mk(t, pi);
  }

  Exact? mul(Exact o) {
    if (isZero || o.isZero) return Exact._({}, false);
    if (pi && o.pi) return null;
    if (pi || o.pi) {
      if (terms.keys.any((k) => k != 1) || o.terms.keys.any((k) => k != 1)) {
        return null;
      }
    }
    final t = <int, Rat>{};
    for (final a in terms.entries) {
      for (final b in o.terms.entries) {
        final g = a.key.gcd(b.key);
        final r = (a.key ~/ g) * (b.key ~/ g);
        t[r] = (t[r] ?? Rat.zero) + a.value * b.value * Rat.i(g);
      }
    }
    return _mk(t, pi || o.pi);
  }

  Exact? inverse() {
    if (isZero) mathErr();
    if (pi) return null;
    if (terms.length == 1) {
      final e = terms.entries.first;
      // 1/(c*sqrt r) = sqrt r/(c r)
      return _mk({e.key: Rat.one / (e.value * Rat.i(e.key))});
    }
    final l = terms.entries.toList();
    final a = l[0], b = l[1];
    final den = a.value * a.value * Rat.i(a.key) - b.value * b.value * Rat.i(b.key);
    if (den.isZero) return null;
    return _mk({a.key: a.value / den, b.key: -(b.value / den)});
  }

  Exact? div(Exact o) {
    if (o.isZero) mathErr();
    if (pi && o.pi) return rat(ratValue / o.ratValue);
    final i = o.inverse();
    return i == null ? null : mul(i);
  }

  static Exact? sqrtOf(Rat r) {
    if (r.isNeg) return null;
    if (r.isZero) return rat(r);
    // sqrt(n/d) = sqrt(n*d)/d
    var m = r.n * r.d;
    final whole = isqrt(m);
    if (whole * whole == m) return rat(Rat(whole, r.d));
    if (m.bitLength > 50) return null;
    var v = m.toInt();
    var out = 1;
    for (var p = 2; p * p <= v && p < 100000; p++) {
      while (v % (p * p) == 0) {
        v ~/= p * p;
        out *= p;
      }
    }
    if (v >= 1000) return null;
    return _mk({v: Rat(BigInt.from(out), r.d)});
  }

  /// 15-digit value.
  Dec toDec() {
    if (pi) return ratValue.toDec() * Dec.pi;
    if (isRat) return ratValue.toDec();
    final scale = bigPow10(40);
    var s = BigInt.zero;
    terms.forEach((k, v) {
      s += isqrt(BigInt.from(k) * scale * scale) * v.n ~/ v.d;
    });
    return Dec.fromBig(s, -40);
  }

  String encode() =>
      '${pi ? 'p' : 's'}${terms.entries.map((e) => '${e.key}:${e.value}').join(',')}';
  static Exact decode(String s) {
    final t = <int, Rat>{};
    if (s.length > 1) {
      for (final p in s.substring(1).split(',')) {
        final a = p.split(':');
        final b = a[1].split('/');
        t[int.parse(a[0])] = Rat(BigInt.parse(b[0]), BigInt.parse(b[1]));
      }
    }
    return Exact._(t, s[0] == 'p');
  }
}

/// Recognises a decimal as a short fraction (continued fractions).
Rat? guessRat(Dec v, {int maxDigits = 9, double tol = 2e-14}) {
  if (v.isZero) return Rat.zero;
  final x = v.abs();
  if (x.e > 9 || x.e < -9) return null;
  final target = Rat.fromDec(x);
  if (target == null) return null;
  var a = target.n, b = target.d;
  var h0 = BigInt.zero, h1 = BigInt.one, k0 = BigInt.one, k1 = BigInt.zero;
  final f = x.toDouble();
  for (var i = 0; i < 24 && b != BigInt.zero; i++) {
    final q = a ~/ b;
    final h2 = q * h1 + h0, k2 = q * k1 + k0;
    if (h2.toString().length + k2.toString().length > maxDigits) return null;
    h0 = h1;
    h1 = h2;
    k0 = k1;
    k1 = k2;
    final diff = (Rat(h1, k1) - target).abs();
    if (diff.toDec().toDouble() <= math.max(tol * f, 0)) {
      final r = Rat(h1, k1);
      return v.isNeg ? -r : r;
    }
    final t = a - q * b;
    a = b;
    b = t;
  }
  return null;
}
