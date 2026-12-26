// Menus, key layers, editing, limits, resets and errors beyond the examples.
import 'package:flutter_test/flutter_test.dart';
import 'package:twincalc/device/device.dart';
import 'package:twincalc/device/keys.dart';
import 'harness.dart';

const line = 'SHIFT MODE 2 ';

void main() {
  group('Menus', () {
    sequence('E-5', 'MODE menu', [
      ('MODE', {'lines': '1:COMP  2:CMPLX\n3:STAT  4:BASE-N\n5:EQN   6:MATRIX\n7:TABLE 8:VECTOR'}),
      ('9', {'lines': '1:COMP  2:CMPLX\n3:STAT  4:BASE-N\n5:EQN   6:MATRIX\n7:TABLE 8:VECTOR'}),
      ('AC', {'expr': ''}),
    ]);
    sequence('E-6', 'MthIO submenu', [
      ('SHIFT MODE 1', {'lines': '1:MathO 2:LineO'}),
      ('2 1 frac 2 =', {'result': '1⌟2', 'ind': 'Math'}),
      ('SHIFT MODE 1 1 1 frac 2 =', {'result': '[1/2]'}),
    ]);
    sequence('E-6', 'gradians', [('SHIFT MODE 5', {'ind': 'G'}), ('sin 1 0 0 ) =', {'result': '1'})]);
    sequence('E-7', 'mixed fractions by default', [
      ('SHIFT MODE ↓ 1 1 7 ÷ 5 =', {'result': '[3 2/5]'}),
      ('SHIFT MODE ↓ 2 1 7 ÷ 5 =', {'result': '[17/5]'}),
    ]);
    sequence('E-7', 'decimal comma', [
      ('SHIFT MODE ↓ 5', {'lines': '1:Dot   2:Comma'}),
      ('2 1 ÷ 4 SHIFT =', {'result': '0,25'}),
      ('SHIFT MODE ↓ 5 1 1 ÷ 4 SHIFT =', {'result': '0.25'}),
    ]);
    sequence('E-7', 'setup paging', [
      ('SHIFT MODE', {'ind': '▼', 'no': '▲'}),
      ('↓', {'ind': '▲', 'no': '▼'}),
      ('↑', {'ind': '▼'}),
      ('AC', {'expr': ''}),
    ]);
    test('E-7 contrast', () {
      final d = after('SHIFT MODE ↓ 6');
      final c = d.contrast;
      d.pressAll('→ →');
      expect(d.contrast, greaterThan(c));
      d.pressAll('← ← ←');
      expect(d.contrast, lessThan(c));
      d.pressAll('← ← ← ← ← ← ← ← ← ← ← ← ← ← ← ← ← ←');
      expect(d.contrast, 0);
      d.pressAll('AC 1 + 1 =');
      expect(result(d), '2');
    });
    test('every setup choice returns to the calculation screen', () {
      for (final k in ['1 1', '1 2', '2', '3', '4', '5', '6 0', '6 9', '7 0', '7 9', '8 1', '8 2',
          '↓ 1', '↓ 2', '↓ 3 1', '↓ 3 2', '↓ 4 1', '↓ 4 2', '↓ 5 1', '↓ 5 2']) {
        final d = after('SHIFT MODE $k 1 + 1 =');
        expect(double.parse(result(d)!.split('×').first.replaceAll(',', '.')), 2, reason: k);
      }
    });
  });

  group('Key layers', () {
    test('every key does something harmless in every layer, mode and screen', () {
      for (var m = 1; m <= 8; m++) {
        for (final l in ['', 'SHIFT', 'ALPHA', 'RCL', 'SHIFT RCL']) {
          for (final start in ['', '1', 'AC', 'MODE', 'SHIFT MODE', 'SHIFT 9', '1 ÷ 0 =']) {
            for (final k in Key.values) {
              final d = Device(seed: 1);
              d.pressAll('MODE $m 1 $start $l');
              d.press(k);
              d.render();
              d.pressAll('5 = =');
              d.render();
            }
          }
        }
      }
    });
    sequence('E-4', 'modifiers are one-shot and toggle', [
      ('SHIFT', {'ind': 'S'}), ('SHIFT', {'no': 'S'}),
      ('ALPHA', {'ind': 'A'}), ('SHIFT', {'ind': 'S', 'no': 'A'}),
      ('sin', {'expr': 'sin⁻¹(', 'no': 'S A'}),
    ]);
    for (final (k, t) in [
      ('SHIFT x⁻¹', '!'), ('SHIFT √', '³√([])'), ('SHIFT ( ', '%'), ('SHIFT )', ','),
      ('SHIFT ×', 'P'), ('SHIFT ÷', 'C'), ('SHIFT +', 'Pol('), ('SHIFT −', 'Rec('),
      ('SHIFT 0', 'Rnd('), ('SHIFT .', 'Ran#'), ('ALPHA .', 'RanInt#('), ('SHIFT ×10ˣ', 'π'),
      ('ALPHA ×10ˣ', 'e'), ('ALPHA CALC', '='), ('ALPHA ∫', ':'), ('SHIFT (−)', '∠'),
      ('ALPHA (−)', 'A'), ('ALPHA dms', 'B'), ('ALPHA hyp', 'C'), ('ALPHA sin', 'D'),
      ('ALPHA cos', 'E'), ('ALPHA tan', 'F'), ('ALPHA )', 'X'), ('ALPHA S⇔D', 'Y'),
      ('ALPHA M+', 'M'), ('(−)', '-'), ('−', '-'), ('Ans', 'Ans'),
    ]) {
      final mode = k == 'SHIFT (−)' ? 'MODE 2 ' : '';
      if (k == 'SHIFT √') continue; // template, covered below
      gives1('E-4', '$mode$k', t);
    }
    gives('E-16', 'SHIFT √ 2 7 =', '3');
    gives('E-16', 'SHIFT log 3 =', '1000');
    gives('E-16', '2 SHIFT x² =', '8');
    gives('E-16', 'SHIFT ln 1 → SHIFT = ', '2.718281828');
    gives('E-16', 'SHIFT cos 0 . 5 ) =', '60');
    gives('E-16', 'SHIFT tan 1 ) =', '45');
    gives('E-16', 'hyp 2 0 ) =', '1');
    gives('E-16', 'hyp 3 0 ) =', '0');
    gives('E-16', 'hyp 4 0 ) =', '0');
    gives('E-16', 'hyp 6 0 ) =', '0');
    gives('E-16', '5 0 SHIFT Ans 1 =', '50');
  });

  group('Editing', () {
    sequence('E-8', 'nested templates and deletion', [
      ('frac √ x² ', {}),
      ('AC frac 1 ↓ frac 2 ↓ 3 → → + 4', {'expr': '[1/[2/3]]+4'}),
      ('=', {'result': '[11/2]'}),
    ]);
    sequence('E-9', 'DEL removes the element to the left', [
      ('1 2 3 DEL', {'expr': '12'}),
      ('sin DEL', {'expr': '12'}),
      ('← DEL', {'expr': '2', 'cursor': 'bar 0'}),
    ]);
    sequence('E-9', 'insert in the middle', [('1 3 ← 2', {'expr': '123'}), ('=', {'result': '123'})]);
    sequence('E-8', 'cursor wraps at both ends', [
      ('1 2 3 →', {'cursor': 'bar 0'}),
      ('←', {'cursor': 'bar 3'}),
    ]);
    test('E-8 99 byte limit', () {
      final d = after(List.filled(120, '1').join(' '));
      expect(field(d, 'expr')!.length, 99);
      expect(field(d, 'cursor'), startsWith('block'));
    });
    sequence('E-8', 'long input scrolls', [
      ('${List.filled(20, '7').join(' ')} ', {'scrolled': 'left'}),
    ]);
    test('E-12 history is about 200 bytes and cleared by ON and MODE', () {
      final d = after([for (var i = 0; i < 30; i++) '1 2 3 4 5 + 1 ='].join(' '));
      expect(d.history.length, inInclusiveRange(5, 15));
      d.pressAll('ON');
      expect(d.history, isEmpty);
      d.pressAll('1 = MODE 1');
      expect(d.history, isEmpty);
    });
  });

  group('Arithmetic and priority', () {
    gives('E-8', '1 ÷ 2 SHIFT ×10ˣ SHIFT =', '0.1591549431');
    gives('E-8', '6 ÷ 2 ( 1 + 2 ) =', '1');
    gives('E-8', '2 + 3 × 4 =', '14');
    gives('E-8', '2 x^ 3 x^ 2 =', '512');
    gives('E-8', '$line 2 x^ 3 ) x^ 2 ) =', '64');
    gives('E-8', '$line(−) 2 x² =', '-4');
    gives('E-8', '3 SHIFT x⁻¹ x² =', '36');
    gives('E-41', '1 ×10ˣ 9 9 × 9 =', '9×10^[99]');
    gives('E-41', '1 ×10ˣ (−) 9 9 ÷ 1 0 =', '0');
    gives('E-41', '6 9 SHIFT x⁻¹ =', '1.711224524×10^[98]');
    gives('', '0 . 1 + 0 . 2 − 0 . 3 =', '0');
    gives('', '1 ÷ 3 × 3 =', '1');
    gives('', '√ 1 2 =', '2√[3]');
    gives('', '1 frac √ 2 =', '[√[2]/2]');
    gives('', 'sin 6 0 ) =', '[√[3]/2]');
    gives('', '9 9 9 9 9 9 9 9 9 9 + 1 =', '1×10^[10]');
    gives('', '1 2 3 4 5 6 7 8 9 0 =', '1234567890');
    gives('', '2 ÷ 3 SHIFT =', '0.6666666667');
    test('E-14 random numbers', () {
      final d = Device(seed: 7);
      final seen = <String>{};
      for (var i = 0; i < 40; i++) {
        d.pressAll('AC SHIFT . SHIFT =');
        final v = number(d);
        expect(v, inInclusiveRange(0, 0.999));
        expect((v * 1000 - (v * 1000).round()).abs(), lessThan(1e-9));
        d.pressAll('AC ALPHA . 1 SHIFT ) 6 ) =');
        seen.add(result(d)!);
      }
      expect(seen, {'1', '2', '3', '4', '5', '6'});
    });
  });

  group('Errors', () {
    fails('E-39', '6 9 SHIFT x⁻¹ × 1 0 0 =', 'Math ERROR');
    fails('E-39', '7 0 SHIFT x⁻¹ =', 'Math ERROR');
    fails('E-39', '√ (−) 1 =', 'Math ERROR');
    fails('E-39', 'log 0 ) =', 'Math ERROR');
    fails('E-39', 'tan 9 0 ) =', 'Math ERROR');
    fails('E-39', 'SHIFT sin 2 ) =', 'Math ERROR');
    fails('E-39', '1 . 5 SHIFT x⁻¹ =', 'Math ERROR');
    fails('E-39', '9 ×10ˣ 9 9 × 9 9 =', 'Math ERROR');
    fails('E-39', '1 + =', 'Syntax ERROR');
    fails('E-39', '1 × ÷ 2 =', 'Syntax ERROR');
    fails('E-39', ') =', 'Syntax ERROR');
    fails('E-39', '∫ 1 =', 'Syntax ERROR');
    fails('E-39', '${List.filled(26, '(').join(' ')} 1 =', 'Stack ERROR');
    fails('E-39', '1 + 2 SHIFT CALC', 'Variable ERROR');
    fails('E-39', 'ALPHA ) x² + 1 SHIFT CALC 1 =', "Can't Solve");
    fails('E-39', 'MODE 6 1 1 AC SHIFT 4 3 + SHIFT 4 4 =', 'Dimension ERROR');
    fails('E-39', 'MODE 6 1 2 AC SHIFT 4 7 SHIFT 4 3 ) =', 'Dimension ERROR');
    fails('E-39', 'MODE 6 1 5 AC SHIFT 4 3 x⁻¹ =', 'Math ERROR');
    fails('E-39', 'MODE 7 ALPHA ) = 1 = 5 0 = 1 =', 'Insufficient MEM');
    fails('E-39', 'MODE 7 ALPHA ) = 1 = 5 = 0 =', 'Math ERROR');
    sequence('E-39', 'AC cancels, arrows go to the error', [
      ('1 + × 2 =', {'error': 'Syntax ERROR'}),
      ('AC', {'expr': ''}),
      ('1 + × 2 = →', {'expr': '1+×2'}),
    ]);
    test('no host text or non-numbers ever reach the display', () {
      const hosts = ['NaN', 'Infinity', 'Exception', 'null', 'Error:'];
      for (final s in ['0 x^ 0 =', '0 x^ (−) 1 =', '9 9 9 x^ 9 9 9 =', 'ln (−) 1 ) =',
          'logb 1 → 5 =', '1 frac 0 =', 'SHIFT x^ 0 → 2 =', '∫ 1 frac ALPHA ) → → 0 → 1 =',
          'SHIFT ∫ ln ALPHA ) ) → 0 =', '(−) 8 x^ 1 frac 3 =', 'hyp 6 1 ) =', 'MODE 4 1 ÷ 0 =']) {
        final t = after(s).render().text;
        expect(t['error'] ?? t['result'], isNotNull, reason: s);
        for (final h in hosts) {
          expect(t.values.join(' '), isNot(contains(h)), reason: s);
        }
      }
    });
  });

  group('Modes', () {
    test('E-22 row limits 80, 40 and 26', () {
      for (final (keys, limit) in [
        ('MODE 3 1', 80), ('MODE 3 2', 40),
        ('SHIFT MODE ↓ 4 1 MODE 3 1', 40), ('SHIFT MODE ↓ 4 1 MODE 3 2', 26),
      ]) {
        final d = after('$keys ${List.filled(limit, '1 =').join(' ')}');
        expect(d.render().text['error'], isNull, reason: keys);
        d.pressAll('1 =');
        final f = d.render();
        expect(f.text['error'] ?? 'row ${f.cell?.$1}', anyOf('Insufficient MEM', 'row ${limit - 1}'), reason: keys);
        d.pressAll('AC AC SHIFT 1 4 1 =');
        expect(result(d), '$limit', reason: keys);
      }
    });
    sequence('E-22', 'edit menu inserts and deletes rows', [
      ('MODE 3 1 1 = 2 = 3 = SHIFT 1', {'lines': '1:Type  2:Data\n3:Edit'}),
      ('3', {'lines': '1:Ins   2:Del-A'}),
      ('1', {'cells': '2\n3\n0'}),
      ('SHIFT 1 3 2', {'cells': ''}),
    ]);
    test('E-23 every regression type fits data made from its own formula', () {
      // y at x = 1, 2, 4 for a = 2, b = 3 (quadratic adds c = 1).
      const y = {
        2: ['5', '8', '1 4'], 3: ['6', '1 2', '3 0'],
        4: ['2', '2 + 3 ln 2 )', '2 + 3 ln 4 )'],
        5: ['2 SHIFT ln 3 )', '2 SHIFT ln 6 )', '2 SHIFT ln 1 2 )'],
        6: ['6', '1 8', '1 6 2'], 7: ['2', '1 6', '1 2 8'],
        8: ['5', '3 . 5', '2 . 7 5'],
      };
      y.forEach((type, v) {
        final d = after('MODE 3 $type 1 = 2 = 4 = ↓ → ${v.map((e) => '$e =').join(' ')} AC');
        d.pressAll('SHIFT 1 5 1 =');
        expect(number(d), closeTo(2, 1e-8), reason: 'A of $type');
        d.pressAll('AC SHIFT 1 5 2 =');
        expect(number(d), closeTo(3, 1e-8), reason: 'B of $type');
        d.pressAll('AC 3 SHIFT 1 5 ${type == 3 ? 6 : 5} =');
        expect(result(d), isNotNull, reason: 'y of $type');
      });
    });
    sequence('E-23', 'sums and extrema', [
      ('MODE 3 2 1 = 2 = 3 = ↓ → 4 = 5 = 6 = AC SHIFT 1 3 1 =', {'result': '14'}),
      ('AC SHIFT 1 3 2 =', {'result': '6'}),
      ('AC SHIFT 1 3 5 =', {'result': '32'}),
      ('AC SHIFT 1 6 1 =', {'result': '1'}),
      ('AC SHIFT 1 6 2 =', {'result': '3'}),
      ('AC SHIFT 1 6 3 =', {'result': '4'}),
      ('AC SHIFT 1 6 4 =', {'result': '6'}),
    ]);
    fails('E-26', 'MODE 4 2 1 4 7 4 8 3 6 4 7 + 1 =', 'Math ERROR');
    gives('E-26', 'MODE 4 1 0 ÷ 3 =', '3');
    gives('E-26', 'MODE 4 (−) 1 HEX =', 'FFFFFFFF');
    gives('E-26', 'MODE 4 HEX tan tan tan tan tan tan tan tan = DEC', '-1');
    fails('E-26', 'MODE 4 BIN 2 =', 'Syntax ERROR');
    sequence('E-28', 'EQN shows no solution types as errors', [
      ('MODE 5 1 1 = 1 = 1 = 1 = 1 = 2 = =', {'error': 'Math ERROR'}),
    ]);
    test('E-30 all matrix sizes', () {
      const sizes = [(3, 3), (3, 2), (3, 1), (2, 3), (2, 2), (2, 1), (1, 3), (1, 2), (1, 1)];
      for (final (r, c) in sizes) {
        final i = sizes.indexOf((r, c));
        final d = after('MODE 6 1 ${i < 6 ? '${i + 1}' : '↓ ${i - 5}'}');
        final m = d.env.mats['MatA']!;
        expect((m.r, m.c), (r, c));
      }
    });
    test('E-33 x changes after a table and AC returns to the function', () {
      final d = after('MODE 7 2 ALPHA ) = 1 = 3 = 1 = AC');
      expect(field(d, 'expr'), 'f(X)=2X');
      d.pressAll('MODE 1 RCL )');
      expect(result(d), '3');
    });
    test('modes force linear display and COMP restores natural', () {
      for (final m in ['3 1 AC', '4', '6 1 1 AC', '8 1 1 AC']) {
        final d = after('MODE $m');
        expect(d.render().ind, isNot(contains('Math')), reason: m);
        d.pressAll('MODE 1');
        expect(d.render().ind, contains('Math'));
      }
    });
    test('E-35..37 all constants and conversions', () {
      for (var i = 1; i <= 40; i++) {
        final n = '$i'.padLeft(2, '0').split('').join(' ');
        final c = after('SHIFT 7 $n =');
        expect(field(c, 'error'), isNull, reason: 'constant $i');
        final v = after('1 SHIFT 8 $n =');
        expect(field(v, 'error'), isNull, reason: 'conversion $i');
      }
      expect(field(after('SHIFT 7 4 1'), 'lines'), contains('CONSTANT'));
      expect(field(after('SHIFT 7 0 0'), 'lines'), contains('CONSTANT'));
    });
    test('conversions come in inverse pairs', () {
      for (var i = 1; i <= 39; i += 2) {
        String n(int k) => '$k'.padLeft(2, '0').split('').join(' ');
        final d = after('$line 5 SHIFT 8 ${n(i)} = SHIFT 8 ${n(i + 1)} =');
        expect(number(d), closeTo(5, 1e-7), reason: '$i');
      }
    });
  });

  group('Memory, power and reset', () {
    const setA = '7 SHIFT RCL (−) ';
    sequence('E-38', 'reset menu and cancellation', [
      (setA, {}),
      ('SHIFT 9', {'lines': 'Clear?\n1:Setup 2:Memory\n3:All'}),
      ('2', {'lines': 'Clear Memory?\n[=]   :Yes\n[AC]  :Cancel'}),
      ('AC', {}),
      ('AC RCL (−)', {'result': '7'}),
      ('SHIFT 9 2 =', {}),
      ('AC RCL (−)', {'result': '0'}),
    ]);
    test('scopes of the three resets', () {
      const s = '${setA}SHIFT MODE 4 ';
      var d = after('${s}SHIFT 9 1 = AC');
      expect(d.render().ind, contains('D'));
      d.pressAll('RCL (−)');
      expect(result(d), '7');
      d = after('${s}SHIFT 9 2 = AC');
      expect(d.render().ind, contains('R'));
      d.pressAll('RCL (−)');
      expect(result(d), '0');
      d = after('${s}SHIFT 9 3 = AC');
      expect(d.render().ind, contains('D'));
      d.pressAll('RCL (−)');
      expect(result(d), '0');
    });
    test('OFF blanks the LCD, ignores keys and keeps memory', () {
      final d = after('${setA}SHIFT MODE 4 1 + 1 SHIFT AC');
      expect(d.on, isFalse);
      expect(d.render().ind, isEmpty);
      expect(d.render().sheet.marks.isEmpty, isTrue);
      d.pressAll('1 2 3 ON');
      expect(field(d, 'expr'), '');
      expect(d.render().ind, contains('R'));
      d.pressAll('RCL (−)');
      expect(result(d), '7');
    });
    test('saved state survives a JSON round trip', () {
      final d = after('$setA MODE 6 1 5 1 = 2 = 3 = 4 = AC SHIFT MODE 6 2 AC');
      final e = Device()..restore(d.toJson());
      e.pressAll('SHIFT 4 7 SHIFT 4 3 ) =');
      expect(result(e), '-2.00');
      e.pressAll('AC RCL (−)');
      expect(result(e), '7.00');
    });
    sequence('E-13', 'Ans survives errors', [
      ('5 = 1 ÷ 0 = AC Ans =', {'result': '5'}),
    ]);
  });

}

void gives1(String ref, String keys, String expr) =>
    sequence(ref, '$keys enters $expr', [(keys, {'expr': expr})]);

/// The shown result as a number.
double number(Device d) =>
    double.parse(result(d)!.replaceAll('×10^[', 'e').replaceAll(']', ''));
