/// STAT mode sums, deviations and regressions.
library;

import 'dec.dart';
import 'functions.dart';
import 'value.dart';

class StatRow {
  StatRow(this.x, this.y, this.f);
  Num x, y, f;
}

class StatData {
  StatData([List<StatRow>? r]) : rows = r ?? [];
  final List<StatRow> rows;

  /// 1 to 8, as numbered in the type menu.
  int type = 1;
  bool get single => type == 1;

  Num _sum(Num Function(StatRow) f) {
    var s = Num.zero;
    for (final r in rows) {
      s = s + f(r) * r.f;
    }
    return s;
  }

  Num get n => _sum((_) => Num.one);
  Num get sx => _sum((r) => r.x);
  Num get sx2 => _sum((r) => r.x * r.x);
  Num get sy => _sum((r) => r.y);
  Num get sy2 => _sum((r) => r.y * r.y);

  Num mean(Num s) => s.divide(n);
  Num _dev(Num s, Num s2, bool sample) {
    final c = n;
    final d = sample ? c - Num.one : c;
    if (d.v.sign <= 0) mathErr();
    var q = s2 - (s * s).divide(c);
    if (q.isNeg) q = Num.zero;
    return Num.dec(sqrtN(q.divide(d)).v);
  }

  Num sigma(bool y) => y ? _dev(sy, sy2, false) : _dev(sx, sx2, false);
  Num sample(bool y) => y ? _dev(sy, sy2, true) : _dev(sx, sx2, true);

  Num _ext(bool y, bool max) {
    if (rows.isEmpty) mathErr();
    Num? b;
    for (final r in rows) {
      final v = y ? r.y : r.x;
      if (b == null || (max ? v.v > b.v : v.v < b.v)) b = v;
    }
    return b!;
  }

  Num get(String id) {
    if (rows.isEmpty) mathErr();
    switch (id) {
      case 's:n':
        return n;
      case 's:Sx':
        return sx;
      case 's:Sx2':
        return sx2;
      case 's:Sy':
        return sy;
      case 's:Sy2':
        return sy2;
      case 's:Sxy':
        return _sum((r) => r.x * r.y);
      case 's:Sx3':
        return _sum((r) => r.x * r.x * r.x);
      case 's:Sx2y':
        return _sum((r) => r.x * r.x * r.y);
      case 's:Sx4':
        return _sum((r) => r.x * r.x * r.x * r.x);
      case 's:mx':
        return mean(sx);
      case 's:my':
        return mean(sy);
      case 's:ox':
        return sigma(false);
      case 's:oy':
        return sigma(true);
      case 's:sx':
        return sample(false);
      case 's:sy':
        return sample(true);
      case 's:minX':
        return _ext(false, false);
      case 's:maxX':
        return _ext(false, true);
      case 's:minY':
        return _ext(true, false);
      case 's:maxY':
        return _ext(true, true);
      case 's:A':
        return _coef().$1;
      case 's:B':
        return _coef().$2;
      case 's:C':
        return _quad().$3;
      case 's:r':
        return _r();
    }
    throw CalcError(CalcErr.syntax);
  }

  // Transformed data for the linearised regressions.
  Num _tx(Num x) => switch (type) {
        4 || 7 => lnN(x),
        8 => Num.one.divide(x),
        _ => x,
      };
  Num _ty(Num y) => switch (type) { 5 || 6 || 7 => lnN(y), _ => y };

  (Num, Num, Num, Num, Num, Num) _lin() {
    if (rows.isEmpty) mathErr();
    var n = Num.zero, x = Num.zero, y = Num.zero;
    var xx = Num.zero, yy = Num.zero, xy = Num.zero;
    for (final r in rows) {
      if (r.f.isZero) continue;
      final a = _tx(r.x), b = _ty(r.y);
      n = n + r.f;
      x = x + a * r.f;
      y = y + b * r.f;
      xx = xx + a * a * r.f;
      yy = yy + b * b * r.f;
      xy = xy + a * b * r.f;
    }
    return (n, x, y, xx, yy, xy);
  }

  (Num, Num) _rawCoef() {
    final (n, x, y, xx, _, xy) = _lin();
    final b = (n * xy - x * y).divide(n * xx - x * x);
    final a = (y - b * x).divide(n);
    return (a, b);
  }

  (Num, Num) _coef() {
    if (type == 3) {
      final q = _quad();
      return (q.$1, q.$2);
    }
    final (a, b) = _rawCoef();
    return switch (type) {
      5 || 7 => (expN(a), b),
      6 => (expN(a), expN(b)),
      _ => (a, b),
    };
  }

  Num _r() {
    if (type == 3) mathErr();
    final (n, x, y, xx, yy, xy) = _lin();
    final d = (n * xx - x * x) * (n * yy - y * y);
    if (d.v.sign <= 0) mathErr();
    return Num.dec(((n * xy - x * y).divide(Num.dec(sqrtN(d).v))).v);
  }

  (Num, Num, Num) _quad() {
    final c = n;
    final x = sx, y = sy, x2 = sx2;
    final x3 = get('s:Sx3'), x4 = get('s:Sx4');
    final xy = get('s:Sxy'), x2y = get('s:Sx2y');
    final sxx = x2 - (x * x).divide(c);
    final sxy = xy - (x * y).divide(c);
    final sxx2 = x3 - (x * x2).divide(c);
    final sx2x2 = x4 - (x2 * x2).divide(c);
    final sx2y = x2y - (x2 * y).divide(c);
    final d = sxx * sx2x2 - sxx2 * sxx2;
    final b = (sxy * sx2x2 - sx2y * sxx2).divide(d);
    final a2 = (sx2y * sxx - sxy * sxx2).divide(d);
    final a = y.divide(c) - b * x.divide(c) - a2 * x2.divide(c);
    return (a, b, a2);
  }

  Num yHat(Num x) {
    if (type == 3) {
      final (a, b, c) = _quad();
      return a + b * x + c * x * x;
    }
    final (a, b) = _rawCoef();
    final t = a + b * _tx(x);
    return type >= 5 && type <= 7 ? expN(t) : t;
  }

  Num xHat(Num y, [int which = 0]) {
    if (type == 3) {
      final (a, b, c) = _quad();
      final d = b * b - Num.i(4) * c * (a - y);
      final s = Num.dec(sqrtN(d).v);
      return (which == 2 ? -b - s : -b + s).divide(Num.i(2) * c);
    }
    final (a, b) = _rawCoef();
    final t = (_ty(y) - a).divide(b);
    return switch (type) {
      4 || 7 => expN(t),
      8 => Num.one.divide(t),
      _ => t,
    };
  }

  Object toJson() => {
        't': type,
        'r': [
          for (final r in rows) [r.x.toJson(), r.y.toJson(), r.f.toJson()]
        ]
      };
  static StatData fromJson(Map j) {
    Num v(Object? o) => Value.fromJson(o) as Num;
    final d = StatData([
      for (final r in j['r'] as List) StatRow(v(r[0]), v(r[1]), v(r[2]))
    ]);
    d.type = j['t'] as int;
    return d;
  }
}

