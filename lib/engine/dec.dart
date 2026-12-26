/// 15-significant-digit decimal arithmetic, the calculator's internal precision.
library;

/// Errors with the exact wording that the LCD shows.
enum CalcErr {
  math('Math ERROR'),
  syntax('Syntax ERROR'),
  stack('Stack ERROR'),
  argument('Argument ERROR'),
  dimension('Dimension ERROR'),
  variable('Variable ERROR'),
  cantSolve("Can't Solve"),
  mem('Insufficient MEM'),
  timeout('Time Out');

  const CalcErr(this.text);
  final String text;
}

class CalcError implements Exception {
  CalcError(this.kind, [this.loc]);
  final CalcErr kind;

  /// Opaque location (set by the evaluator) used by the arrow "Goto" action.
  Object? loc;
  @override
  String toString() => kind.text;
}

Never mathErr() => throw CalcError(CalcErr.math);
Never argErr() => throw CalcError(CalcErr.argument);

final List<int> _p10 = List.generate(19, (i) {
  var r = 1;
  for (var k = 0; k < i; k++) {
    r *= 10;
  }
  return r;
});
final BigInt _b10 = BigInt.from(10);

BigInt bigPow10(int n) => _b10.pow(n);

/// value = m * 10^(e-14); |m| has exactly 15 digits, or m == 0.
class Dec implements Comparable<Dec> {
  const Dec._(this.m, this.e);
  final int m;
  final int e;

  static const Dec zero = Dec._(0, 0);
  static final Dec one = Dec.fromInt(1);
  static final Dec two = Dec.fromInt(2);
  static final Dec ten = Dec.fromInt(10);

  /// The device's internal constants (guide E-13).
  static final Dec pi = Dec.parse('3.14159265358980');
  static final Dec euler = Dec.parse('2.71828182845904');

  static const int _lo = 100000000000000; // 1e14
  static const int _hi = 1000000000000000; // 1e15

  static Dec _mk(int m, int e) {
    if (m == 0 || e < -99) return zero;
    if (e > 99) mathErr();
    return Dec._(m, e);
  }

  factory Dec.fromInt(int v) => Dec.fromBig(BigInt.from(v), 0);

  /// v * 10^scale, rounded half away from zero to 15 digits.
  factory Dec.fromBig(BigInt v, int scale) {
    if (v == BigInt.zero) return zero;
    final neg = v.isNegative;
    var a = v.abs();
    var n = a.toString().length;
    var e = n - 1 + scale;
    if (n < 15) {
      a *= bigPow10(15 - n);
    } else if (n > 15) {
      final d = bigPow10(n - 15);
      a = (a + (d >> 1)) ~/ d;
      if (a == BigInt.from(_hi)) {
        a = BigInt.from(_lo);
        e++;
      }
    }
    final m = a.toInt();
    return _mk(neg ? -m : m, e);
  }

  factory Dec.ratio(BigInt n, BigInt d) {
    if (d == BigInt.zero) mathErr();
    if (n == BigInt.zero) return zero;
    final shift = 18 + d.abs().toString().length - n.abs().toString().length;
    final sh = shift < 0 ? 0 : shift;
    // Double the quotient and fold in a sticky bit so rounding is correct.
    final num = n.abs() * bigPow10(sh);
    final den = d.abs();
    var q = num ~/ den * _b10;
    if (num % den != BigInt.zero) q += BigInt.one;
    if (n.isNegative != d.isNegative) q = -q;
    return Dec.fromBig(q, -sh - 1);
  }

  factory Dec.parse(String s) {
    var t = s.trim();
    var neg = false;
    if (t.startsWith('-')) {
      neg = true;
      t = t.substring(1);
    }
    var ex = 0;
    final ei = t.toLowerCase().indexOf('e');
    if (ei >= 0) {
      ex = int.parse(t.substring(ei + 1));
      t = t.substring(0, ei);
    }
    final p = t.indexOf('.');
    if (p >= 0) {
      ex -= t.length - p - 1;
      t = t.substring(0, p) + t.substring(p + 1);
    }
    if (t.isEmpty) t = '0';
    final b = BigInt.parse(t);
    return Dec.fromBig(neg ? -b : b, ex);
  }

  factory Dec.fromDouble(double d) {
    if (d.isNaN || d.isInfinite) mathErr();
    if (d == 0) return zero;
    final a = d.abs();
    if (a >= 1e100) mathErr();
    if (a < 1e-99) return zero;
    final s = a.toStringAsExponential(14);
    final i = s.indexOf('e');
    final m = int.parse(s.substring(0, 1) + s.substring(2, i));
    return _mk(d < 0 ? -m : m, int.parse(s.substring(i + 1)));
  }

  double toDouble() {
    if (m == 0) return 0;
    final x = e - 14;
    if (x >= 0 && x <= 22) return m.toDouble() * _dp(x);
    if (x < 0 && x >= -22) return m.toDouble() / _dp(-x);
    return double.parse('${m}e$x');
  }

  static final List<double> _d10 =
      List.generate(23, (i) => double.parse('1e$i'));
  static double _dp(int i) => _d10[i];

  bool get isZero => m == 0;
  bool get isNeg => m < 0;
  int get sign => m.sign;

  Dec operator -() => m == 0 ? this : Dec._(-m, e);
  Dec abs() => m < 0 ? Dec._(-m, e) : this;

  Dec operator +(Dec o) {
    if (m == 0) return o;
    if (o.m == 0) return this;
    var a = this, b = o;
    if (a.e < b.e) {
      a = o;
      b = this;
    }
    final d = a.e - b.e;
    if (d > 17) return a;
    final s = a.m * 1000 + (b.m * 1000) ~/ _p10[d];
    return _norm(s, a.e - 3);
  }

  /// Rounds an int s (value s*10^(x-14)) to 15 digits.
  static Dec _norm(int s, int x) {
    if (s == 0) return zero;
    final neg = s < 0;
    var a = neg ? -s : s;
    var e = x;
    while (a < _lo) {
      a *= 10;
      e--;
    }
    if (a >= _hi) {
      var k = 0;
      var t = a;
      while (t >= _hi) {
        t ~/= 10;
        k++;
      }
      a = (a + _p10[k] ~/ 2) ~/ _p10[k];
      e += k;
      if (a >= _hi) {
        a ~/= 10;
        e++;
      }
    }
    return _mk(neg ? -a : a, e);
  }

  Dec operator -(Dec o) => this + (-o);

  Dec operator *(Dec o) {
    if (m == 0 || o.m == 0) return zero;
    return Dec.fromBig(BigInt.from(m) * BigInt.from(o.m), e + o.e - 28);
  }

  Dec operator /(Dec o) {
    if (o.m == 0) mathErr();
    if (m == 0) return zero;
    final n = BigInt.from(m).abs() * bigPow10(18);
    final d = BigInt.from(o.m).abs();
    var q = n ~/ d * _b10;
    if (n % d != BigInt.zero) q += BigInt.one;
    if (isNeg != o.isNeg) q = -q;
    return Dec.fromBig(q, e - o.e - 19);
  }

  @override
  int compareTo(Dec o) {
    if (m.sign != o.m.sign) return m.sign.compareTo(o.m.sign);
    if (m == 0) return 0;
    if (e != o.e) return m > 0 ? e.compareTo(o.e) : o.e.compareTo(e);
    return m.compareTo(o.m);
  }

  bool operator <(Dec o) => compareTo(o) < 0;
  bool operator >(Dec o) => compareTo(o) > 0;
  bool operator <=(Dec o) => compareTo(o) <= 0;
  bool operator >=(Dec o) => compareTo(o) >= 0;
  @override
  bool operator ==(Object o) => o is Dec && o.m == m && o.e == e;
  @override
  int get hashCode => Object.hash(m, e);

  bool get isInt {
    if (m == 0) return true;
    if (e < 0) return false;
    if (e >= 14) return true;
    return m % _p10[14 - e] == 0;
  }

  BigInt toBig() {
    if (m == 0) return BigInt.zero;
    if (e >= 14) return BigInt.from(m) * bigPow10(e - 14);
    if (e < 0) return BigInt.zero;
    return BigInt.from(m ~/ _p10[14 - e]);
  }

  int toInt() => toBig().toInt();

  Dec truncate() => isInt ? this : Dec.fromBig(toBig(), 0);

  /// Round to n significant digits (1..15).
  Dec round(int n) {
    if (m == 0 || n >= 15) return this;
    if (n < 0) return zero;
    final p = _p10[15 - n];
    var a = m.abs();
    a = (a + p ~/ 2) ~/ p * p;
    var ex = e;
    if (a == 0) return zero;
    if (a >= _hi) {
      a ~/= 10;
      ex++;
    }
    return _mk(m < 0 ? -a : a, ex);
  }

  /// Round to n decimal places.
  Dec roundPlaces(int n) {
    final sig = e + 1 + n;
    if (sig >= 15) return this;
    if (sig < 0) return zero;
    if (sig == 0) {
      if (m.abs() >= 500000000000000) {
        return _mk(m < 0 ? -_lo : _lo, e + 1);
      }
      return zero;
    }
    return round(sig);
  }

  /// The digits of |m| without trailing zeros.
  String get digits {
    if (m == 0) return '0';
    var s = m.abs().toString();
    var n = s.length;
    while (n > 1 && s.codeUnitAt(n - 1) == 48) {
      n--;
    }
    return s.substring(0, n);
  }

  @override
  String toString() => m == 0 ? '0' : '${m}e${e - 14}';
}
