/// Runtime values: real numbers with exact forms, complex, matrix, vector.
library;

import 'dec.dart';
import 'exact.dart';

sealed class Value {
  Object toJson();
  static Value fromJson(Object? j) {
    if (j is Map) {
      if (j.containsKey('re')) {
        return Cx(fromJson(j['re']) as Num, fromJson(j['im']) as Num);
      }
      if (j.containsKey('mat')) {
        return Mat(j['r'] as int, j['c'] as int,
            [for (final x in j['mat'] as List) fromJson(x) as Num]);
      }
      if (j.containsKey('vct')) {
        return Vct([for (final x in j['vct'] as List) fromJson(x) as Num]);
      }
      final x = j['x'] as String?;
      return Num(Dec.parse(j['v'] as String), x == null ? null : Exact.decode(x),
          j['k'] as int? ?? 2, j['s'] as bool? ?? false);
    }
    return Num.zero;
  }
}

/// How a rational value came about; decides the Linear Display default form.
abstract class K {
  static const int integer = 0, fraction = 1, decimal = 2;
}

class Num extends Value {
  Num(this.v, [this.x, this.k = K.decimal, this.sexa = false]);
  final Dec v;
  final Exact? x;
  final int k;

  /// Result should be shown in degrees, minutes and seconds.
  final bool sexa;

  static final Num zero = Num.i(0);
  static final Num one = Num.i(1);

  factory Num.i(int i) => Num(Dec.fromInt(i), Exact.ofInt(i), K.integer);
  factory Num.rat(Rat r, [int k = K.decimal]) =>
      Num(r.toDec(), Exact.rat(r), r.isInt ? K.integer : k);
  factory Num.exact(Exact x, [int k = K.decimal]) =>
      Num(x.toDec(), x, x.isRat && x.ratValue.isInt ? K.integer : k);

  /// Result of a numeric function; integers become exact.
  factory Num.dec(Dec d) {
    if (d.isInt && d.e < 14) {
      return Num(d, Exact.rat(Rat(d.toBig(), BigInt.one)), K.integer);
    }
    return Num(d);
  }

  /// A typed literal is exactly the decimal it shows.
  factory Num.literal(Dec d) {
    final r = Rat.fromDec(d);
    return Num(d, r == null ? null : Exact.rat(r),
        d.isInt ? K.integer : K.decimal);
  }

  bool get isZero => v.isZero;
  bool get isNeg => v.isNeg;
  bool get isInt => v.isInt;
  Rat? get rat => x != null && x!.isRat ? x!.ratValue : null;
  Num withSexa(bool s) => Num(v, x, k, s);

  static int _join(Num a, Num b) =>
      a.k == K.decimal || b.k == K.decimal ? K.decimal : K.fraction;

  static Num _pick(Exact? x, Dec Function() d, int k, bool sexa) {
    if (x != null) {
      if (x.isRat) {
        final r = x.ratValue;
        return Num(r.toDec(), x, r.isInt ? K.integer : k, sexa);
      }
      return Num(x.toDec(), x, K.decimal, sexa);
    }
    final v = d();
    return Num(v, null, K.decimal, sexa);
  }

  Num operator +(Num o) => _pick(x == null || o.x == null ? null : x!.add(o.x!),
      () => v + o.v, _join(this, o), sexa || o.sexa);
  Num operator -() => Num(-v, x == null ? null : -x!, k, sexa);
  Num operator -(Num o) => this + (-o);
  Num operator *(Num o) => _pick(x == null || o.x == null ? null : x!.mul(o.x!),
      () => v * o.v, _join(this, o), sexa != o.sexa);

  /// [frac] is true for the fraction key, false for the division key.
  Num divide(Num o, {bool frac = false}) {
    if (o.v.isZero) mathErr();
    var kk = _join(this, o);
    if (!frac && k == K.integer && o.k == K.integer) kk = K.decimal;
    return _pick(x == null || o.x == null ? null : x!.div(o.x!), () => v / o.v,
        kk, sexa && !o.sexa);
  }

  @override
  Object toJson() => {
        'v': v.toString(),
        if (x != null) 'x': x!.encode(),
        'k': k,
        if (sexa) 's': true,
      };
}

class Cx extends Value {
  Cx(this.re, this.im);
  final Num re, im;
  static Cx of(Value v) => v is Cx ? v : Cx(v as Num, Num.zero);

  /// Collapses to a real value when the imaginary part is zero.
  Value get simple => im.isZero ? re : this;

  Cx operator +(Cx o) => Cx(re + o.re, im + o.im);
  Cx operator -(Cx o) => Cx(re - o.re, im - o.im);
  Cx operator -() => Cx(-re, -im);
  Cx operator *(Cx o) =>
      Cx(re * o.re - im * o.im, re * o.im + im * o.re);
  Num get norm2 => re * re + im * im;
  Cx operator /(Cx o) {
    if (o.im.isZero) return Cx(re.divide(o.re), im.divide(o.re));
    final d = o.norm2;
    final n = this * Cx(o.re, -o.im);
    return Cx(n.re.divide(d), n.im.divide(d));
  }

  @override
  Object toJson() => {'re': re.toJson(), 'im': im.toJson()};
}

Never dimErr() => throw CalcError(CalcErr.dimension);

class Mat extends Value {
  Mat(this.r, this.c, this.a);
  factory Mat.zero(int r, int c) => Mat(r, c, List.filled(r * c, Num.zero, growable: true));
  final int r, c;
  final List<Num> a;
  Num at(int i, int j) => a[i * c + j];
  Mat map(Num Function(Num) f) => Mat(r, c, a.map(f).toList());

  Mat operator +(Mat o) {
    if (r != o.r || c != o.c) dimErr();
    return Mat(r, c, [for (var i = 0; i < a.length; i++) a[i] + o.a[i]]);
  }

  Mat operator -(Mat o) => this + o.map((x) => -x);

  Mat operator *(Mat o) {
    if (c != o.r) dimErr();
    final out = <Num>[];
    for (var i = 0; i < r; i++) {
      for (var j = 0; j < o.c; j++) {
        var s = Num.zero;
        for (var k = 0; k < c; k++) {
          s = s + at(i, k) * o.at(k, j);
        }
        out.add(s);
      }
    }
    return Mat(r, o.c, out);
  }

  Mat get transposed => Mat(c, r, [
        for (var j = 0; j < c; j++)
          for (var i = 0; i < r; i++) at(i, j)
      ]);

  Num get det {
    if (r != c) dimErr();
    if (r == 1) return a[0];
    if (r == 2) return a[0] * a[3] - a[1] * a[2];
    var s = Num.zero;
    for (var j = 0; j < 3; j++) {
      final t = at(0, j) * _minor(0, j);
      s = j.isOdd ? s - t : s + t;
    }
    return s;
  }

  Num _minor(int i, int j) {
    final m = [
      for (var y = 0; y < r; y++)
        for (var x = 0; x < c; x++)
          if (y != i && x != j) at(y, x)
    ];
    return m.length == 1 ? m[0] : m[0] * m[3] - m[1] * m[2];
  }

  Mat get inverse {
    final d = det;
    if (d.isZero) mathErr();
    if (r == 1) return Mat(1, 1, [Num.one.divide(d)]);
    return Mat(r, c, [
      for (var i = 0; i < r; i++)
        for (var j = 0; j < c; j++)
          ((i + j).isOdd ? -_minor(j, i) : _minor(j, i)).divide(d)
    ]);
  }

  @override
  Object toJson() => {'mat': [for (final x in a) x.toJson()], 'r': r, 'c': c};
}

class Vct extends Value {
  Vct(this.a);
  final List<Num> a;
  int get n => a.length;
  Vct map(Num Function(Num) f) => Vct(a.map(f).toList());
  Vct operator +(Vct o) {
    if (n != o.n) dimErr();
    return Vct([for (var i = 0; i < n; i++) a[i] + o.a[i]]);
  }

  Vct operator -(Vct o) => this + o.map((x) => -x);
  Num dot(Vct o) {
    if (n != o.n) dimErr();
    var s = Num.zero;
    for (var i = 0; i < n; i++) {
      s = s + a[i] * o.a[i];
    }
    return s;
  }

  Vct cross(Vct o) {
    if (n != o.n) dimErr();
    Num g(Vct v, int i) => i < v.n ? v.a[i] : Num.zero;
    return Vct([
      g(this, 1) * g(o, 2) - g(this, 2) * g(o, 1),
      g(this, 2) * g(o, 0) - g(this, 0) * g(o, 2),
      g(this, 0) * g(o, 1) - g(this, 1) * g(o, 0),
    ]);
  }

  @override
  Object toJson() => {'vct': [for (final x in a) x.toJson()]};
}
