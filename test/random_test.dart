// Generated problems typed on the keys and compared with reference arithmetic
// that shares no code with the engine.
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'harness.dart';
import 'package:twincalc/device/device.dart';
import 'package:twincalc/device/keys.dart';

final Random rnd = Random(20261226);

String digits(num v) {
  final s = v.abs().toString().split('').join(' ');
  return v < 0 ? '(−) $s' : s;
}

double? shown(Device d) {
  final r = result(d);
  return r == null ? null : double.parse(r.replaceAll('×10^[', 'e').replaceAll(']', ''));
}

/// (keys, value) of a random expression in LineIO notation, in degrees.
(String, double) expr(int depth) {
  if (depth == 0 || rnd.nextInt(6) == 0) {
    final n = rnd.nextBool() ? rnd.nextInt(99) + 1 : (rnd.nextInt(998) + 1) / 100;
    return (digits(n), n.toDouble());
  }
  final (a, x) = expr(depth - 1);
  final (b, y) = expr(depth - 1);
  return switch (rnd.nextInt(12)) {
    0 || 1 => ('( $a + $b )', x + y),
    2 || 3 => ('( $a − $b )', x - y),
    4 || 5 => ('( $a × $b )', x * y),
    6 => ('( $a ÷ $b )', x / y),
    7 => ('( $a ) x²', x * x),
    8 => ('√ $a )', sqrt(x)),
    9 => ('sin $a )', sin(x * pi / 180)),
    10 => ('ln $a )', log(x)),
    _ => ('( (−) $a )', -x),
  };
}

void main() {
  test('400 random expressions', () {
    var checked = 0;
    while (checked < 400) {
      final (k, v) = expr(3);
      if (v.isNaN || v.isInfinite || v.abs() > 1e12 || v.abs() < 1e-4) continue;
      if (k.contains('sin') && v.abs() < 1e-2) continue; // cancellation in the reference
      final d = after('SHIFT MODE 2 $k SHIFT =');
      expect(shown(d), isNotNull, reason: '$k = $v, shows ${d.render().text}');
      expect(shown(d), closeTo(v, v.abs() * 2e-9 + 1e-11), reason: k);
      checked++;
    }
  });

  test('150 random fractions stay exact', () {
    for (var i = 0; i < 150; i++) {
      final a = rnd.nextInt(60) + 1, b = rnd.nextInt(60) + 1, c = rnd.nextInt(60) + 1, e = rnd.nextInt(60) + 1;
      final n = a * e + c * b, m = b * e, g = n.gcd(m);
      final d = after('frac ${digits(a)} ↓ ${digits(b)} → + frac ${digits(c)} ↓ ${digits(e)} =');
      expect(result(d), m ~/ g == 1 ? '${n ~/ g}' : '[${n ~/ g}/${m ~/ g}]');
    }
  });

  test('100 quadratics and cubics built from known roots', () {
    String read(Device d) => result(d)!;
    for (var i = 0; i < 50; i++) {
      final r = List.generate(3, (_) => rnd.nextInt(19) - 9);
      if (r.toSet().length < 3) continue;
      final [p, q, s] = r;
      var d = after('MODE 5 3 1 = ${digits(-(p + q))} = ${digits(p * q)} = =');
      final two = {read(d)};
      d.pressAll('↓');
      two.add(read(d));
      expect(two, {'$p', '$q'});
      d = after('MODE 5 4 1 = ${digits(-(p + q + s))} = ${digits(p * q + p * s + q * s)} = ${digits(-p * q * s)} = =');
      final three = {read(d)};
      for (var j = 0; j < 2; j++) {
        d.pressAll('↓');
        three.add(read(d));
      }
      expect(three, {'$p', '$q', '$s'});
    }
  });

  test('40 linear systems with known solutions', () {
    for (var i = 0; i < 40; i++) {
      final x = List.generate(3, (_) => rnd.nextInt(19) - 9);
      final a = List.generate(3, (_) => List.generate(3, (_) => rnd.nextInt(19) - 9));
      final det = a[0][0] * (a[1][1] * a[2][2] - a[1][2] * a[2][1]) -
          a[0][1] * (a[1][0] * a[2][2] - a[1][2] * a[2][0]) +
          a[0][2] * (a[1][0] * a[2][1] - a[1][1] * a[2][0]);
      final cells = [
        for (final row in a) ...[...row, row[0] * x[0] + row[1] * x[1] + row[2] * x[2]]
      ].map((n) => '${digits(n)} =').join(' ');
      final d = after('MODE 5 2 $cells =');
      if (det == 0) {
        expect(field(d, 'error'), 'Math ERROR');
      } else {
        for (final v in x) {
          expect(result(d), '$v');
          d.pressAll('↓');
        }
      }
      final m = after('MODE 6 1 1 ${[for (final r in a) ...r].map((n) => '${digits(n)} =').join(' ')} AC SHIFT 4 7 SHIFT 4 3 ) =');
      expect(shown(m), det);
    }
  });

  test('200 BASE-N operations in 32 bits', () {
    const ops = {'+': 0, '−': 1, 'SHIFT 3 1': 2, 'SHIFT 3 2': 3, 'SHIFT 3 3': 4, 'SHIFT 3 4': 5};
    for (var i = 0; i < 200; i++) {
      final a = rnd.nextInt(1 << 30), b = rnd.nextInt(1 << 30);
      final op = ops.keys.elementAt(rnd.nextInt(ops.length));
      final v = switch (ops[op]!) { 0 => a + b, 1 => a - b, 2 => a & b, 3 => a | b, 4 => a ^ b, _ => ~(a ^ b) };
      final d = after('MODE 4 ${digits(a)} $op ${digits(b)} =');
      expect(result(d), '$v');
      d.pressAll('HEX');
      expect(result(d), v.toUnsigned(32).toRadixString(16).toUpperCase().padLeft(8, '0'));
      d.pressAll('OCT');
      expect(result(d), v.toUnsigned(32).toRadixString(8).padLeft(11, '0'));
    }
  });

  test('30 statistical samples', () {
    for (var i = 0; i < 30; i++) {
      final x = List.generate(rnd.nextInt(12) + 3, (_) => rnd.nextInt(200) - 80);
      final n = x.length, mean = x.reduce((a, b) => a + b) / n;
      final ss = x.fold(0.0, (a, v) => a + (v - mean) * (v - mean));
      final d = after('MODE 3 1 ${x.map((v) => '${digits(v)} =').join(' ')} AC');
      void check(String k, double v) {
        d.pressAll('AC SHIFT 1 $k =');
        expect(shown(d), closeTo(v, v.abs() * 1e-9 + 1e-9), reason: '$k $x');
      }

      check('4 1', n.toDouble());
      check('4 2', mean);
      check('4 3', sqrt(ss / n));
      check('4 4', sqrt(ss / (n - 1)));
      check('3 2', mean * n);
      check('6 1', x.reduce(min).toDouble());
      check('6 2', x.reduce(max).toDouble());
    }
  });

  test('numerical calculus against closed forms', () {
    void near(String k, double v, double tol) {
      final d = after('SHIFT MODE 4 $k SHIFT =');
      expect(shown(d), isNotNull, reason: '$k ${d.render().text}');
      expect(shown(d), closeTo(v, tol), reason: k);
    }

    for (var i = 0; i < 12; i++) {
      final a = rnd.nextInt(5) + 1, b = a + rnd.nextInt(5) + 1;
      near('∫ sin ALPHA ) ) → $a → $b', cos(a) - cos(b), 1e-8);
      near('∫ 1 ÷ ALPHA ) → $a → $b', log(b / a), 1e-8);
      near('SHIFT ∫ sin ALPHA ) ) → $a', cos(a), 1e-7);
      near('SHIFT logb ALPHA ) x² → $a → $b',
          [for (var j = a; j <= b; j++) j * j].fold(0, (p, q) => p + q).toDouble(), 1e-9);
    }
  });

  test('3000 random key presses never crash or leak host text', () {
    final names = kKeyNames.keys.where((k) => k != 'ON').toList();
    for (var run = 0; run < 60; run++) {
      final d = Device(seed: run);
      final log = <String>[];
      for (var i = 0; i < 50; i++) {
        final k = names[rnd.nextInt(names.length)];
        log.add(k);
        try {
          d.pressAll(k);
          final t = d.render().text.values.join(' ');
          for (final bad in ['NaN', 'Infinity', 'Exception', 'null']) {
            expect(t.contains(bad), isFalse, reason: log.join(' '));
          }
          Device().restore(d.toJson());
        } catch (e) {
          fail('$e after: ${log.join(' ')}');
        }
      }
    }
  });
}
