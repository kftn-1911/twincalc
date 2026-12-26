/// Turns values into LCD token rows.
library;

import 'dec.dart';
import 'eval.dart';
import 'exact.dart';
import 'nodes.dart';
import 'value.dart';

/// Which presentation of a result is on the screen.
enum Form { natural, decimal, fraction, sexa }

class FmtOpts {
  FmtOpts({
    this.fmt = DispFmt.norm,
    this.digits = 1,
    this.mixed = false,
    this.comma = false,
    this.math = true,
  });
  final DispFmt fmt;
  final int digits;
  final bool mixed;
  final bool comma;

  /// Natural (MathO) output.
  final bool math;
  String get point => comma ? ',' : '.';
  String get listSep => comma ? ';' : ',';
}

/// Decimal text as (mantissa, exponent); exponent null when not scientific.
(String, int?) decimalParts(Dec v, FmtOpts o) {
  String plain(Dec d, int places) {
    // places < 0: strip trailing zeros
    final neg = d.isNeg;
    final e = d.e;
    var s = d.isZero ? '0' : d.digits;
    String ip, fp;
    if (d.isZero) {
      ip = '0';
      fp = '';
    } else if (e < 0) {
      ip = '0';
      fp = '0' * (-e - 1) + s;
    } else if (s.length <= e + 1) {
      ip = s + '0' * (e + 1 - s.length);
      fp = '';
    } else {
      ip = s.substring(0, e + 1);
      fp = s.substring(e + 1);
    }
    if (places >= 0) fp = fp.padRight(places, '0');
    return '${neg ? '-' : ''}$ip${fp.isEmpty ? '' : '.$fp'}';
  }

  (String, int?) sci(Dec d, int places) {
    if (d.isZero) return (plain(d, places), 0);
    final m = Dec.parse('${d.isNeg ? '-' : ''}${d.digits}e${1 - d.digits.length}');
    return (plain(m, places), d.e);
  }

  switch (o.fmt) {
    case DispFmt.sci:
      final n = o.digits == 0 ? 10 : o.digits;
      return sci(v.round(n), n - 1);
    case DispFmt.fix:
      final r = v.round(10).e >= 10 ? v.round(10) : v.roundPlaces(o.digits);
      if (!r.isZero && r.e >= 10) return sci(r, -1);
      final ip = r.isZero || r.e < 0 ? 1 : r.e + 1;
      final room = 10 - ip;
      if (room < o.digits) return (plain(v.roundPlaces(room), room), null);
      return (plain(r, o.digits), null);
    case DispFmt.norm:
      final r = v.round(10);
      if (r.isZero) return ('0', null);
      final low = o.digits == 1 ? -2 : -9;
      if (r.e >= 10 || r.e < low) return sci(r, -1);
      return (plain(r, -1), null);
  }
}

List<Node> _digits(String s, FmtOpts o) => [
      for (final c in s.split(''))
        Sym(c == '-' ? 'neg' : c == '.' ? (o.comma ? ',' : '.') : c)
    ];

/// Superscript exponent used in results: a power template on x10.
List<Node> _exp10(int e, FmtOpts o) =>
    [Sym('E'), Tpl(T.pow, [Seq(_digits('$e', o))])];

Seq decimalSeq(Dec v, FmtOpts o) {
  final (m, e) = decimalParts(v, o);
  return Seq([..._digits(m, o), if (e != null) ..._exp10(e, o)]);
}

String decimalText(Dec v, FmtOpts o) {
  final (m, e) = decimalParts(v, o);
  return e == null ? m : '${m}x10^$e';
}

int _len(BigInt b) => b.abs().toString().length;

/// Rational form to show for [n], if it fits the 10-character limit.
Rat? displayRat(Num n) {
  if (n.x != null && !n.x!.isRat) return null;
  final r = n.rat ?? guessRat(n.v);
  if (r == null || r.isInt) return r != null && n.v.e < 10 ? r : null;
  return _len(r.n) + _len(r.d) + 1 <= 10 ? r : null;
}

Seq ratSeq(Rat r, FmtOpts o) {
  if (r.isInt) return decimalSeq(r.toDec(), o);
  final neg = r.isNeg;
  final a = r.abs();
  final whole = a.n ~/ a.d;
  final rest = a.n - whole * a.d;
  final mixed = o.mixed &&
      whole > BigInt.zero &&
      _len(whole) + _len(rest) + _len(a.d) + 2 <= 10;
  Seq s(BigInt b) => Seq(_digits('$b', o));
  if (o.math) {
    return Seq([
      if (neg) Sym('neg'),
      mixed
          ? Tpl(T.mix, [s(whole), s(rest), s(a.d)])
          : Tpl(T.frac, [s(a.n), s(a.d)])
    ]);
  }
  return Seq([
    if (neg) Sym('neg'),
    if (mixed) ...[..._digits('$whole', o), Sym('frac')],
    ..._digits('${mixed ? rest : a.n}', o),
    Sym('frac'),
    ..._digits('${a.d}', o),
  ]);
}

/// Rational multiple of pi, exact or recognised numerically (guide E-39).
Rat? displayPi(Num n) {
  Rat? r;
  if (n.x != null) {
    if (!n.x!.pi) return null;
    r = n.x!.ratValue;
  } else {
    if (n.v.isZero || n.v.abs().e > 5 || n.v.e < -4) return null;
    r = guessRat(n.v / Dec.pi, maxDigits: 6);
  }
  if (r == null || r.isZero || n.v.abs().e > 5) return null;
  return _len(r.n) + _len(r.d) + 1 <= 9 ? r : null;
}

Seq piSeq(Rat r, FmtOpts o) {
  if (r == Rat.one) return Seq.ids(['pi']);
  if (r == -Rat.one) return Seq.ids(['neg', 'pi']);
  return Seq([...ratSeq(r, o).nodes, Sym('pi')]);
}

List<Node> _coef(BigInt c, int rad, FmtOpts o) => [
      if (rad == 1 || c != BigInt.one) ..._digits('$c', o),
      if (rad != 1) Tpl(T.sqrt, [Seq(_digits('$rad', o))]),
    ];

/// (a*sqrt b +- d*sqrt e)/c with a common denominator.
Seq surdSeq(Exact x, FmtOpts o) {
  final l = x.terms.entries.toList()
    ..sort((a, b) {
      // Positive terms lead; larger radicands come first, integers last
      // unless the only positive term is the integer.
      if (a.value.isNeg != b.value.isNeg) return a.value.isNeg ? 1 : -1;
      return b.key.compareTo(a.key);
    });
  // Integers are written first: 2+3(sqrt 2) as on the original display.
  if (l.length == 2 && l[1].key == 1 && l[1].value.isNeg == l[0].value.isNeg) {
    l.insert(0, l.removeAt(1));
  }
  var den = BigInt.one;
  for (final e in l) {
    den = den * e.value.d ~/ den.gcd(e.value.d);
  }
  final num = Seq();
  final lead = l.length == 1 && l[0].value.isNeg;
  for (var i = 0; i < l.length; i++) {
    final c = l[i].value.n * (den ~/ l[i].value.d);
    if (c.isNegative) {
      if (!lead) num.add(Sym(i == 0 ? 'neg' : '-'));
    } else if (i > 0) {
      num.add(Sym('+'));
    }
    for (final n in _coef(c.abs(), l[i].key, o)) {
      num.add(n);
    }
  }
  if (den == BigInt.one) {
    if (lead) num.insert(0, Sym('neg'));
    return num;
  }
  return Seq([
    if (lead) Sym('neg'),
    Tpl(T.frac, [num, Seq(_digits('$den', o))]),
  ]);
}

/// The Natural Display form, or null when only the decimal is available.
Seq? naturalSeq(Num n, FmtOpts o, {bool surd = true}) {
  final x = n.x;
  if (x != null && !x.isRat && !x.pi) return surd ? surdSeq(x, o) : null;
  final p = displayPi(n);
  if (p != null) return piSeq(p, o);
  final r = displayRat(n);
  if (r == null || r.isInt) return null;
  return ratSeq(r, o);
}

/// Degrees, minutes, seconds; null outside the documented range.
Seq? sexaSeq(Dec v, FmtOpts o) {
  final a = v.abs();
  if (a >= Dec.fromInt(10000000)) return null;
  var total = (a * Dec.fromInt(360000)).roundPlaces(0).toBig();
  final d = total ~/ BigInt.from(360000);
  total -= d * BigInt.from(360000);
  final m = total ~/ BigInt.from(6000);
  total -= m * BigInt.from(6000);
  var s = total.toInt() / 100;
  // Keep the whole display within ten digits.
  if (d.toString().length > 6) s = s.roundToDouble();
  var t = s.toStringAsFixed(2);
  t = t.replaceFirst(RegExp(r'\.?0+$'), '');
  if (t.isEmpty) t = '0';
  return Seq([
    if (v.isNeg) Sym('neg'),
    ..._digits('$d', o), Sym('dms'), //
    ..._digits('$m', o), Sym('min'), //
    ..._digits(t, o), Sym('sec'),
  ]);
}

/// Engineering notation with a given multiple-of-three exponent.
Seq? engSeq(Dec v, int exp, FmtOpts o) {
  if (exp.abs() > 99) return null;
  final r = v.round(10);
  final m = r.isZero ? r : Dec.parse('${r.m}e${r.e - 14 - exp}');
  if (m.e > 9 || (!m.isZero && m.e < -9)) return null;
  final (t, _) = decimalParts(
      m, FmtOpts(fmt: o.fmt == DispFmt.fix ? DispFmt.fix : DispFmt.norm,
          digits: o.fmt == DispFmt.fix ? o.digits : 2, comma: o.comma));
  return Seq([..._digits(t, o), ..._exp10(exp, o)]);
}

/// Fixed-width BASE-N digits.
String baseText(int v, int radix) => switch (radix) {
      10 => '$v',
      16 => (v & 0xffffffff).toRadixString(16).toUpperCase().padLeft(8, '0'),
      8 => (v & 0xffffffff).toRadixString(8).padLeft(11, '0'),
      _ => (v & 0xffff).toRadixString(2).padLeft(16, '0'),
    };
