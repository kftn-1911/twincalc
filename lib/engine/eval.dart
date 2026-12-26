/// Evaluation of syntax trees, numerical calculus, SOLVE and tables.
library;

import 'dart:math' as math;
import 'dec.dart';
import 'exact.dart';
import 'functions.dart';
import 'parser.dart';
import 'stats.dart';
import 'tables.dart';
import 'value.dart';

enum Mode { comp, cmplx, stat, base, eqn, matrix, table, vector }

enum DispFmt { norm, fix, sci }

/// Everything a calculation may read or change. It is plain data, so it can
/// be sent to a worker isolate.
class Env {
  Mode mode = Mode.comp;
  Angle angle = Angle.deg;
  DispFmt fmt = DispFmt.norm;
  int digits = 1;

  /// Active BASE-N radix.
  int radix = 10;
  Map<String, Value> vars = {for (final v in kVars) v: Num.zero};
  Value ans = Num.zero;
  Map<String, Mat?> mats = {'MatA': null, 'MatB': null, 'MatC': null, 'MatAns': null};
  Map<String, Vct?> vcts = {'VctA': null, 'VctB': null, 'VctC': null, 'VctAns': null};
  StatData stat = StatData();
  int seed = 20070301;

  int nextRandom(int n) {
    // xorshift32
    var x = seed & 0xffffffff;
    x ^= (x << 13) & 0xffffffff;
    x ^= x >> 17;
    x ^= (x << 5) & 0xffffffff;
    seed = x;
    return (x * n) >> 32;
  }

  Dec roundDisplay(Dec v) => switch (fmt) {
        DispFmt.norm => v.round(10),
        DispFmt.fix => v.roundPlaces(digits),
        DispFmt.sci => v.round(digits == 0 ? 10 : digits),
      };
}

class Outcome {
  Outcome(this.value, {this.second, this.pair, this.fmt});
  final Value value;
  final Num? second;

  /// 'Pol(' or 'Rec(' when the statement is a coordinate conversion.
  final String? pair;
  final String? fmt;
}

class Evaluator {
  Evaluator(this.env);
  final Env env;
  bool _inner = false;

  bool get _cx => env.mode == Mode.cmplx;

  Outcome run(Statement s) {
    if (env.mode == Mode.base) {
      return Outcome(Num.i(evalBase(s.expr)));
    }
    final e = s.expr;
    if (e.op == 'fn' && (e.str == 'Pol(' || e.str == 'Rec(')) {
      final (a, b) = _coord(e);
      return Outcome(a, second: b, pair: e.str);
    }
    final v = eval(e);
    return Outcome(v is Cx ? v.simple : v, fmt: s.fmt);
  }

  Value eval(Ast a) {
    try {
      return _ev(a);
    } on CalcError catch (e) {
      e.loc ??= Loc(a.row, a.end);
      rethrow;
    }
  }

  Num real(Ast a) {
    final v = eval(a);
    if (v is Num) return v;
    if (v is Cx) {
      if (v.im.isZero) return v.re;
      mathErr();
    }
    dimErr();
  }

  Value _ev(Ast a) {
    switch (a.op) {
      case 'num':
        return Num.literal(a.lit!);
      case 'par':
        return eval(a.kids[0]);
      case 'neg':
        final v = eval(a.kids[0]);
        return switch (v) {
          Num() => -v,
          Cx() => -v,
          Mat() => v.map((x) => -x),
          Vct() => v.map((x) => -x),
        };
      case '+' || '-':
        return _add(eval(a.kids[0]), eval(a.kids[1]), a.op == '-');
      case '*':
        return _mul(eval(a.kids[0]), eval(a.kids[1]));
      case '/':
        return _div(eval(a.kids[0]), eval(a.kids[1]), false);
      case 'frac':
        return _div(eval(a.kids[0]), eval(a.kids[1]), true);
      case 'mix':
        final n = real(a.kids[0]), p = real(a.kids[1]), q = real(a.kids[2]);
        final f = p.divide(q, frac: true);
        return n.isNeg ? n - f : n + f;
      case 'dot':
        final x = eval(a.kids[0]), y = eval(a.kids[1]);
        if (x is Vct && y is Vct) return x.dot(y);
        throw CalcError(CalcErr.syntax);
      case 'nPr':
        return permN(real(a.kids[0]), real(a.kids[1]));
      case 'nCr':
        return combN(real(a.kids[0]), real(a.kids[1]));
      case 'ang':
        if (!_cx) throw CalcError(CalcErr.syntax);
        final r = real(a.kids[0]), t = real(a.kids[1]);
        return Cx(r * cosN(t, env.angle), r * sinN(t, env.angle)).simple;
      case 'pow':
        final b = eval(a.kids[0]), e = eval(a.kids[1]);
        if (b is Num && e is Num) return powN(b, e);
        // In Natural Display the square, cube and reciprocal keys enter an
        // ordinary exponent, so those exponents also accept complex bases.
        if (b is Cx && e is Num) {
          final op = {'2': 'sq', '3': 'cu', '-1': 'inv'}[e.v.toDouble() == e.v.toDouble().roundToDouble() ? '${e.v.toDouble().toInt()}' : ''];
          if (op != null) return _post(op, b);
        }
        mathErr();
      case 'xrt':
        return rootN(real(a.kids[0]), real(a.kids[1]));
      case 'post':
        return _post(a.str!, eval(a.kids[0]));
      case 'dms':
        var s = Num.zero;
        var d = 1;
        for (final k in a.kids) {
          final v = real(k);
          if (d > 1 && v.isNeg) mathErr();
          s = s + v.divide(Num.i(d));
          d *= 60;
        }
        return s.withSexa(true);
      case 'var':
        final v = env.vars[a.str]!;
        return v is Cx && !_cx ? v.re : v;
      case 'name':
        return _name(a.str!);
      case 'fn':
        return _fn(a);
    }
    throw CalcError(CalcErr.syntax);
  }

  Value _add(Value x, Value y, bool sub) {
    if (x is Num && y is Num) return sub ? x - y : x + y;
    if ((x is Cx || x is Num) && (y is Cx || y is Num)) {
      final p = Cx.of(x), q = Cx.of(y);
      return (sub ? p - q : p + q).simple;
    }
    if (x is Mat && y is Mat) return sub ? x - y : x + y;
    if (x is Vct && y is Vct) return sub ? x - y : x + y;
    throw CalcError(CalcErr.syntax);
  }

  Value _mul(Value x, Value y) {
    if (x is Num && y is Num) return x * y;
    if (x is Num && y is Mat) return y.map((v) => x * v);
    if (x is Mat && y is Num) return x.map((v) => v * y);
    if (x is Mat && y is Mat) return x * y;
    if (x is Num && y is Vct) return y.map((v) => x * v);
    if (x is Vct && y is Num) return x.map((v) => v * y);
    if (x is Vct && y is Vct) return x.cross(y);
    if ((x is Cx || x is Num) && (y is Cx || y is Num)) {
      return (Cx.of(x) * Cx.of(y)).simple;
    }
    throw CalcError(CalcErr.syntax);
  }

  Value _div(Value x, Value y, bool frac) {
    if (x is Num && y is Num) return x.divide(y, frac: frac);
    if (x is Mat && y is Num) return x.map((v) => v.divide(y, frac: frac));
    if (x is Vct && y is Num) return x.map((v) => v.divide(y, frac: frac));
    if ((x is Cx || x is Num) && (y is Cx || y is Num)) {
      return (Cx.of(x) / Cx.of(y)).simple;
    }
    throw CalcError(CalcErr.syntax);
  }

  Num _sq(Num v) {
    if (v.v.abs().e >= 50) mathErr();
    return powN(v, Num.i(2));
  }

  Value _post(String op, Value v) {
    if (v is Mat) {
      switch (op) {
        case 'sq':
          return v * v;
        case 'cu':
          return v * v * v;
        case 'inv':
          return v.inverse;
      }
      throw CalcError(CalcErr.syntax);
    }
    if (v is Vct) throw CalcError(CalcErr.syntax);
    if (v is Cx) {
      switch (op) {
        case 'sq':
          return (v * v).simple;
        case 'cu':
          return (v * v * v).simple;
        case 'inv':
          return (Cx(Num.one, Num.zero) / v).simple;
      }
      mathErr();
    }
    final x = v as Num;
    if (op.length == 3 && op[0] == 'v') return convert(int.parse(op.substring(1)), x);
    switch (op) {
      case 'sq':
        return x.isZero ? Num.zero : _sq(x);
      case 'cu':
        return x.isZero ? Num.zero : powN(x, Num.i(3));
      case 'inv':
        return Num.one.divide(x, frac: x.k == K.fraction);
      case '!':
        return factN(x);
      case '%':
        return x.divide(Num.i(100));
      case 'deg':
        return _toUnit(x, Angle.deg);
      case 'rad':
        return _toUnit(x, Angle.rad);
      case 'gra':
        return _toUnit(x, Angle.gra);
      case 'toT':
        return Num.dec((x - env.stat.get('s:mx')).divide(env.stat.get('s:ox')).v);
      case 'yh':
        return Num.dec(env.stat.yHat(x).v);
      case 'xh' || 'xh1':
        return Num.dec(env.stat.xHat(x, 1).v);
      case 'xh2':
        return Num.dec(env.stat.xHat(x, 2).v);
    }
    throw CalcError(CalcErr.syntax);
  }

  static final Num _pi = Num(Dec.pi, Exact.piTimes(Rat.one));

  Num _toUnit(Num x, Angle from) {
    if (from == env.angle) return x;
    Num half(Angle u) =>
        switch (u) { Angle.deg => Num.i(180), Angle.rad => _pi, Angle.gra => Num.i(200) };
    final r = (x * half(env.angle)).divide(half(from));
    return r.x == null ? Num.dec(r.v) : r;
  }

  Value _name(String n) {
    switch (n) {
      case 'Ans':
        final v = env.ans;
        return v is Cx && !_cx ? v.re : v;
      case 'pi':
        return _pi;
      case 'e':
        return Num(Dec.euler);
      case 'i':
        if (!_cx) throw CalcError(CalcErr.syntax);
        return Cx(Num.zero, Num.one);
      case 'Ran#':
        return Num.rat(Rat.i(env.nextRandom(1000), 1000));
    }
    if (n.startsWith('Mat')) return env.mats[n] ?? dimErr();
    if (n.startsWith('Vct')) return env.vcts[n] ?? dimErr();
    if (n.startsWith('s:')) return env.stat.get(n);
    return kConstants[int.parse(n.substring(1)) - 1];
  }

  (Num, Num) _coord(Ast a) {
    if (_inner) throw CalcError(CalcErr.syntax);
    final x = real(a.kids[0]), y = real(a.kids[1]);
    Num p, q;
    if (a.str == 'Pol(') {
      p = _hyp(x, y);
      q = atan2N(y, x, env.angle);
    } else {
      if (x.isNeg) mathErr();
      p = x * cosN(y, env.angle);
      q = x * sinN(y, env.angle);
    }
    env.vars['X'] = p;
    env.vars['Y'] = q;
    return (p, q);
  }

  /// |c| of a complex number.
  Num magnitude(Cx c) => _hyp(c.re, c.im);

  /// sqrt(x^2+y^2), exact when the radicand is rational.
  Num _hyp(Num x, Num y) {
    final s = x * x + y * y;
    if (s.rat != null) return sqrtN(s);
    final a = x.v.toDouble(), b = y.v.toDouble();
    return Num.dec(Dec.fromDouble(math.sqrt(a * a + b * b)));
  }

  Value _fn(Ast a) {
    final f = a.str!;
    switch (f) {
      case 'int(':
        return _integral(a);
      case 'diff(':
        return _derivative(a);
      case 'sum(':
        return _summation(a);
      case 'Pol(' || 'Rec(':
        return _coord(a).$1;
      case 'Abs(':
        final v = eval(a.kids[0]);
        return switch (v) {
          Num() => v.isNeg ? -v : v,
          Cx() => _hyp(v.re, v.im),
          Mat() => v.map((x) => x.isNeg ? -x : x),
          Vct() => v.n == 2
              ? _hyp(v.a[0], v.a[1])
              : _hyp3(v.a[0], v.a[1], v.a[2]),
        };
      case 'arg(':
        final v = Cx.of(_scalar(eval(a.kids[0])));
        return atan2N(v.im, v.re, env.angle);
      case 'Conjg(':
        final v = Cx.of(_scalar(eval(a.kids[0])));
        return Cx(v.re, -v.im).simple;
      case 'det(':
        final v = eval(a.kids[0]);
        if (v is! Mat) throw CalcError(CalcErr.syntax);
        return v.det;
      case 'Trn(':
        final v = eval(a.kids[0]);
        if (v is! Mat) throw CalcError(CalcErr.syntax);
        return v.transposed;
      case 'log(':
        if (a.kids.length == 2) return logN(real(a.kids[0]), real(a.kids[1]));
        return log10N(real(a.kids[0]));
      case 'RanInt(':
        final x = real(a.kids[0]), y = real(a.kids[1]);
        final lim = Dec.parse('1e10');
        if (!x.isInt || !y.isInt || x.v >= y.v) argErr();
        if (x.v.abs() >= lim || y.v.abs() >= lim || y.v - x.v >= lim) argErr();
        final lo = x.v.toInt(), n = y.v.toInt() - lo + 1;
        if (n <= 0x7fffffff) return Num.i(lo + env.nextRandom(n));
        final r = env.nextRandom(0x40000000) * 0x100000 + env.nextRandom(0x100000);
        return Num.i(lo + r % n);
    }
    final x = real(a.kids[0]);
    final u = env.angle;
    return switch (f) {
      'sin(' => sinN(x, u),
      'cos(' => cosN(x, u),
      'tan(' => tanN(x, u),
      'asin(' => asinN(x, u),
      'acos(' => acosN(x, u),
      'atan(' => atanN(x, u),
      'sinh(' => sinhN(x),
      'cosh(' => coshN(x),
      'tanh(' => tanhN(x),
      'asinh(' => asinhN(x),
      'acosh(' => acoshN(x),
      'atanh(' => atanhN(x),
      'ln(' => lnN(x),
      'sqrt(' => sqrtN(x),
      'cbrt(' => cbrtN(x),
      '10^(' => exp10N(x),
      'e^(' => expN(x),
      'Rnd(' => Num.literal(env.roundDisplay(x.v)),
      'P(' => _norm(normalP(x.v.toDouble())),
      'Q(' => _norm((normalP(x.v.toDouble()) - 0.5).abs()),
      'R(' => _norm(normalP(-x.v.toDouble())),
      _ => throw CalcError(CalcErr.syntax),
    };
  }

  Num _norm(double d) => Num.dec(Dec.fromDouble(d));

  Value _scalar(Value v) => v is Num || v is Cx ? v : throw CalcError(CalcErr.syntax);

  Num _hyp3(Num a, Num b, Num c) {
    final s = a * a + b * b + c * c;
    return Num.dec(sqrtN(s).v);
  }

  // ---- numerical calculus ----

  void _noNesting(Ast f) {
    const bad = {'int(', 'diff(', 'sum(', 'Pol(', 'Rec('};
    if (_inner || f.any((k) => k.op == 'fn' && bad.contains(k.str))) {
      throw CalcError(CalcErr.syntax, Loc(f.row, f.end));
    }
    if (env.mode != Mode.comp) throw CalcError(CalcErr.syntax);
  }

  /// Runs [body] with X free for substitution, then restores it.
  R _withX<R>(R Function(double Function(double) f) body, Ast fx) {
    final keep = env.vars['X']!;
    _inner = true;
    try {
      return body((x) {
        env.vars['X'] = Num.literal(Dec.fromDouble(x));
        return real(fx).v.toDouble();
      });
    } finally {
      env.vars['X'] = keep;
      _inner = false;
    }
  }

  static const List<double> _xk = [
    0.9914553711208126392, 0.9491079123427585245, 0.8648644233597690728, //
    0.7415311855993944399, 0.5860872354676911303, 0.4058451513773971669,
    0.2077849550078984676, 0.0
  ];
  static const List<double> _wk = [
    0.0229353220105292250, 0.0630920926299785533, 0.1047900103222501838, //
    0.1406532597155259187, 0.1690047266392679028, 0.1903505780647854099,
    0.2044329400752988924, 0.2094821410847278280
  ];
  static const List<double> _wg = [
    0.1294849661688696933, 0.2797053914892766679, 0.3818300505051189449, //
    0.4179591836734693878
  ];

  static (double, double) _gk(double Function(double) f, double a, double b) {
    final c = (a + b) / 2, h = (b - a) / 2;
    final fc = f(c);
    var k = fc * _wk[7], g = fc * _wg[3];
    for (var i = 0; i < 7; i++) {
      final s = f(c - h * _xk[i]) + f(c + h * _xk[i]);
      k += _wk[i] * s;
      if (i.isOdd) g += _wg[i ~/ 2] * s;
    }
    return (k * h, ((k - g) * h).abs());
  }

  Num _integral(Ast a) {
    _noNesting(a.kids[0]);
    final lo = real(a.kids[1]).v.toDouble(), hi = real(a.kids[2]).v.toDouble();
    var tol = 1e-5;
    if (a.kids.length > 3) {
      tol = real(a.kids[3]).v.toDouble();
      if (tol <= 0) argErr();
    }
    if (lo == hi) return Num.zero;
    return _withX((f) {
      final parts = <(double, double, double, double)>[];
      void push(double x, double y) {
        final (v, e) = _gk(f, x, y);
        parts.add((x, y, v, e));
      }

      push(lo, hi);
      double total(int i) => parts.fold(0.0, (s, p) => s + (i == 0 ? p.$3 : p.$4));
      var n = 0;
      while (true) {
        final v = total(0), e = total(1);
        // Aim well below the requested tolerance; accept it when the work
        // limit is reached.
        if (e <= 1e-13 * math.max(v.abs(), 1e-3)) break;
        if (++n > 260) {
          if (e <= tol * math.max(v.abs(), 1)) break;
          throw CalcError(CalcErr.timeout);
        }
        var w = 0;
        for (var i = 1; i < parts.length; i++) {
          if (parts[i].$4 > parts[w].$4) w = i;
        }
        final p = parts.removeAt(w);
        final m = (p.$1 + p.$2) / 2;
        if (m == p.$1 || m == p.$2) {
          parts.add((p.$1, p.$2, p.$3, 0));
          continue;
        }
        push(p.$1, m);
        push(m, p.$2);
      }
      final v = total(0);
      final mag = parts.fold(0.0, (s, p) => s + p.$3.abs());
      return _settle(v, math.max(total(1) * 1e-2, mag * 4e-15));
    }, a.kids[0]);
  }

  /// Rounds a numeric estimate to the shortest value within its error.
  static Num _settle(double v, double err) {
    if (v.abs() <= err) return Num.zero;
    final d = Dec.fromDouble(v);
    for (var n = 1; n < 13; n++) {
      final r = d.round(n);
      if ((r.toDouble() - v).abs() <= math.min(err, v.abs() * 1e-10)) return Num.dec(r);
    }
    final g = guessRat(d, tol: math.min(err / v.abs(), 1e-12), maxDigits: 7);
    if (g != null) return Num(g.toDec());
    return Num.dec(d);
  }

  Num _derivative(Ast a) {
    _noNesting(a.kids[0]);
    final x = real(a.kids[1]).v.toDouble();
    double? tol;
    if (a.kids.length > 2) {
      tol = real(a.kids[2]).v.toDouble();
      if (tol <= 0) argErr();
    }
    return _withX((f) {
      final f0 = f(x).abs();
      CalcError? last;
      for (var h0 = math.max(x.abs(), 1.0) * 0.1; h0 > 1e-9; h0 /= 16) {
        try {
          final (v, e) = _ridders(f, x, h0);
          final scale = math.max(v.abs(), f0 / math.max(x.abs(), 1.0));
          if (e > (tol ?? 1e-5) * math.max(scale, 1e-10)) {
            last = CalcError(CalcErr.timeout);
            continue;
          }
          return _settle(v, math.max(e, scale * 2e-13));
        } on CalcError catch (err) {
          last = err;
        }
      }
      throw last ?? CalcError(CalcErr.timeout);
    }, a.kids[0]);
  }

  static (double, double) _ridders(double Function(double) f, double x, double h0) {
    const c = 1.6, c2 = c * c;
    final t = List.generate(14, (_) => List.filled(14, 0.0));
    var h = h0, best = 0.0, err = double.infinity;
    for (var i = 0; i < 14; i++) {
      t[0][i] = (f(x + h) - f(x - h)) / ((x + h) - (x - h));
      var fac = c2;
      for (var j = 1; j <= i; j++) {
        t[j][i] = (t[j - 1][i] * fac - t[j - 1][i - 1]) / (fac - 1);
        fac *= c2;
        final e = math.max((t[j][i] - t[j - 1][i]).abs(),
            (t[j][i] - t[j - 1][i - 1]).abs());
        if (e <= err) {
          err = e;
          best = t[j][i];
        }
      }
      if (i > 0 && (t[i][i] - t[i - 1][i - 1]).abs() >= 4 * err && i > 5) break;
      h /= c;
    }
    return (best, err);
  }

  Num _summation(Ast a) {
    _noNesting(a.kids[0]);
    final lo = real(a.kids[1]), hi = real(a.kids[2]);
    final lim = Dec.parse('1e10');
    if (!lo.isInt || !hi.isInt || lo.v > hi.v) mathErr();
    if (lo.v.abs() >= lim || hi.v.abs() >= lim) mathErr();
    final keep = env.vars['X']!;
    _inner = true;
    try {
      var s = Num.zero;
      final n = hi.v.toInt();
      for (var i = lo.v.toInt(); i <= n; i++) {
        env.vars['X'] = Num.i(i);
        s = s + real(a.kids[0]);
      }
      return s;
    } finally {
      env.vars['X'] = keep;
      _inner = false;
    }
  }

  // ---- BASE-N ----

  int _chk(int v) {
    if (env.radix == 2 ? (v < -32768 || v > 32767) : (v < -2147483648 || v > 2147483647)) {
      mathErr();
    }
    return v;
  }

  int evalBase(Ast a) {
    try {
      return _chk(_evb(a));
    } on CalcError catch (e) {
      e.loc ??= Loc(a.row, a.end);
      rethrow;
    }
  }

  int _evb(Ast a) {
    int k(int i) => evalBase(a.kids[i]);
    switch (a.op) {
      case 'bnum':
        final p = a.str!.split(':');
        return _literal(int.parse(p[0]), p[1]);
      case 'par':
        return k(0);
      case 'neg':
        // -2147483648 is reachable although +2147483648 is not.
        final c = a.kids[0];
        if (c.op == 'bnum' && c.str!.startsWith('10:')) {
          final b = BigInt.parse(c.str!.substring(3));
          if (b <= BigInt.from(2147483648)) return -b.toInt();
        }
        return -k(0);
      case '+':
        return k(0) + k(1);
      case '-':
        return k(0) - k(1);
      case '*':
        final r = BigInt.from(k(0)) * BigInt.from(k(1));
        if (r.bitLength > 33) mathErr();
        return r.toInt();
      case '/':
        final d = k(1);
        if (d == 0) mathErr();
        return k(0) ~/ d;
      case 'and':
        return k(0) & k(1);
      case 'or':
        return k(0) | k(1);
      case 'xor':
        return k(0) ^ k(1);
      case 'xnor':
        return ~(k(0) ^ k(1));
      case 'fn':
        if (a.str == 'Not(') return ~k(0);
        if (a.str == 'Neg(') return -k(0);
      case 'var' || 'name':
        final v = a.op == 'var' ? env.vars[a.str]! : a.str == 'Ans' ? env.ans : null;
        if (v is Num || v is Cx) {
          final n = v is Num ? v : (v as Cx).re;
          if (n.v.abs().e > 10) mathErr();
          return n.v.truncate().toInt();
        }
    }
    throw CalcError(CalcErr.syntax);
  }

  int _literal(int radix, String s) {
    final v = BigInt.parse(s, radix: radix);
    if (radix == 10) {
      if (v > BigInt.from(2147483647)) mathErr();
      return v.toInt();
    }
    // A two's-complement bit pattern of the notation's own width.
    final bits = radix == 2 ? 16 : 32;
    if (v.bitLength > bits) mathErr();
    return v.toSigned(bits).toInt();
  }

  // ---- SOLVE ----

  /// Newton iteration from [guess]. Returns (x, left - right, converged).
  (Num, Num, bool) solve(Statement s, String v, Num guess) {
    final e = s.expr, l = s.lhs;
    (double, double) f(double x) {
      env.vars[v] = Num.literal(Dec.fromDouble(x));
      final b = real(e);
      if (l == null) return (b.v.toDouble(), b.v.abs().toDouble());
      final a = real(l);
      return ((a - b).v.toDouble(), math.max(a.v.abs().toDouble(), b.v.abs().toDouble()));
    }

    double? g(double x) {
      try {
        return f(x).$1;
      } on CalcError catch (c) {
        if (c.kind == CalcErr.math) return null;
        rethrow;
      }
    }

    (Num, Num, bool) finish(double x, bool ok, [double slope = 0]) {
      var best = Dec.fromDouble(x);
      var (r, scale) = f(best.toDouble());
      for (var n = 1; n < 13; n++) {
        final c = best.round(n);
        if ((c - best).abs().toDouble() > 1e-9 * math.max(best.abs().toDouble(), 1e-6)) continue;
        final t = g(c.toDouble());
        if (t != null && t.abs() <= r.abs()) {
          best = c;
          (r, scale) = f(c.toDouble());
          break;
        }
      }
      // What the last digit of X or of either side can cause is not a residual.
      if (ok && r.abs() <= math.max(1e-13 * scale, 1e-14 * (slope * x).abs())) r = 0;
      final n = Num.dec(best);
      env.vars[v] = n;
      return (n, Num.dec(Dec.fromDouble(r)), ok);
    }

    var x = guess.v.toDouble();
    var fx = g(x);
    if (fx == null) mathErr();
    final f0 = fx.abs();
    var stuck = 0;
    for (var i = 0; i < 120; i++) {
      if (fx == 0) return finish(x, true);
      final h = math.max(x.abs(), 1e-3) * 1e-5;
      final p = g(x + h), m = g(x - h);
      double? d;
      if (p != null && m != null) {
        d = (p - m) / (2 * h);
      } else if (p != null) {
        d = (p - fx!) / h;
      } else if (m != null) {
        d = (fx! - m) / h;
      }
      if (d == null || d == 0) {
        // Flat spot: step aside a few times before giving up.
        if (++stuck > 6) throw CalcError(CalcErr.cantSolve);
        x += math.max(x.abs(), 1) * 0.1 * stuck;
        fx = g(x);
        if (fx == null) throw CalcError(CalcErr.cantSolve);
        continue;
      }
      var step = fx! / d;
      var nx = x - step;
      double? nf;
      var tries = 0;
      while ((nf = nx.abs() < 1e99 ? g(nx) : null) == null) {
        if (++tries > 40) throw CalcError(CalcErr.cantSolve);
        step /= 2;
        nx = x - step;
      }
      final done = (nx - x).abs() <= 1e-14 * nx.abs() ||
          (nx.abs() < 1e-12 && nf!.abs() < 1e-20);
      x = nx;
      fx = nf;
      if (done) return finish(x, true, d);
    }
    // Without any headway there is nothing that continuing could improve.
    if (fx!.abs() > 1e-3 * f0) throw CalcError(CalcErr.cantSolve);
    return finish(x, false);
  }

  // ---- TABLE ----

  /// X and f(X); a null result is an undefined point.
  List<(Num, Num?)> table(Ast f, Num start, Num end, Num step) {
    if (f.any((k) =>
        k.op == 'fn' &&
        const {'int(', 'diff(', 'sum(', 'Pol(', 'Rec('}.contains(k.str))) {
      throw CalcError(CalcErr.syntax, Loc(f.row, f.end));
    }
    if (step.isZero) mathErr();
    final span = end - start;
    if (!span.isZero && span.isNeg != step.isNeg) mathErr();
    final n = span.divide(step).v.truncate();
    if (n >= Dec.fromInt(30)) throw CalcError(CalcErr.mem);
    final out = <(Num, Num?)>[];
    for (var i = 0; i <= n.toInt(); i++) {
      final x = start + step * Num.i(i);
      env.vars['X'] = x;
      Num? y;
      try {
        y = real(f);
      } on CalcError catch (e) {
        if (e.kind != CalcErr.math) rethrow;
      }
      out.add((x, y));
    }
    return out;
  }
}
