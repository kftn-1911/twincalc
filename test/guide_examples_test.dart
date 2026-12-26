// Every worked example of the user's guide, pages E-5 to E-40.
import 'package:flutter_test/flutter_test.dart';
import 'harness.dart';

const line = 'SHIFT MODE 2 ';
const rad = 'SHIFT MODE 4 ';

void main() {
  group('Display and input', () {
    gives('E-5', '4 frac 5 → + 2 frac 3 =', '[22/15]');
    gives('E-6', '${line}4 frac 5 + 2 frac 3 =', '22⌟15');
    gives('E-6', '${line}SHIFT MODE 6 3 1 0 0 ÷ 7 =', '14.286');
    gives('E-6', '${line}SHIFT MODE 6 2 1 0 0 ÷ 7 =', '14.29');
    gives('E-6', '${line}SHIFT MODE 7 5 1 ÷ 7 =', '1.4286×10^[-1]');
    gives('E-6', '${line}SHIFT MODE 7 4 1 ÷ 7 =', '1.429×10^[-1]');
    gives('E-6', '${line}1 ÷ 2 0 0 =', '5×10^[-3]');
    gives('E-6', '${line}SHIFT MODE 8 2 1 ÷ 2 0 0 =', '0.005');
    gives('E-7', '4 × sin 3 0 ) × ( 3 0 + 1 0 × 3 ) =', '120');
    gives('E-7', '4 sin 3 0 ) ( 3 0 + 1 0 × 3 =', '120');
    sequence('E-7', 'long input is truncated beside a result', [
      ('4 × sin 3 0 ) × ( 3 0 + 1 0 × 3 ) =', {'truncated': 'right', 'ind': '▲'}),
    ]);
    gives('E-8', 'frac 2 + √ 2 → → 1 + √ 2 =', '√[2]');
    sequence('E-9', 'wrap an expression with INS', [
      ('1 + 7 frac 6', {'expr': '1+[7/6]'}),
      ('← ← ← ←', {'cursor': 'bar 2'}),
      ('SHIFT DEL', {'cursor': 'wrap 2'}),
      ('√', {'expr': '1+√[[7/6]]', 'cursor': 'bar 2.0.0'}),
    ]);
    sequence('E-9', 'overwrite mode', [
      ('${line}1 2 3 ← ← SHIFT DEL', {'cursor': 'under 1'}),
      ('9', {'expr': '193', 'cursor': 'under 2'}),
      ('SHIFT DEL 8', {'expr': '1983'}),
    ]);
    sequence('E-10', 'pi form', [
      ('SHIFT ×10ˣ ÷ 6 =', {'result': '[1/6]π'}),
      ('S⇔D', {'result': '0.5235987756'}),
      ('S⇔D', {'result': '[1/6]π'}),
    ]);
    sequence('E-10', 'root form', [
      ('( √ 2 → + 2 ) × √ 3 =', {'result': '√[6]+2√[3]'}),
      ('S⇔D', {'result': '5.913591358'}),
    ]);
    sequence('E-10', 'linear toggles', [
      ('${line}1 ÷ 5 =', {'result': '0.2'}),
      ('S⇔D', {'result': '1⌟5'}),
      ('AC 1 − 4 frac 5 =', {'result': '1⌟5'}),
      ('S⇔D', {'result': '0.2'}),
    ]);
    sequence('E-10', 'SHIFT = shows the decimal, never the root', [
      ('√ 2 SHIFT =', {'result': '1.414213562'}),
      ('S⇔D', {'result': '1.414213562'}),
      ('AC 1 ÷ 3 SHIFT =', {'result': '0.3333333333'}),
      ('S⇔D', {'result': '[1/3]'}),
    ]);
  });

  group('Basic calculations', () {
    gives('E-10', '2 frac 3 → + 1 frac 2 =', '[7/6]');
    gives('E-10', 'frac 2 ↓ 3 → + frac 1 ↓ 2 =', '[7/6]');
    gives('E-10', '${line}2 frac 3 + 1 frac 2 =', '7⌟6');
    gives('E-10', '4 − SHIFT frac 3 → 1 ↓ 2 =', '[1/2]');
    gives('E-10', '${line}4 − 3 frac 1 frac 2 =', '1⌟2');
    gives('E-10', '${line}1 frac 2 + 0 . 2 =', '0.7');
    sequence('E-10', 'mixed and improper', [
      ('1 7 ÷ 5 =', {'result': '[17/5]'}),
      ('SHIFT S⇔D', {'result': '[3 2/5]'}),
      ('SHIFT S⇔D', {'result': '[17/5]'}),
    ]);
    gives('E-11', '1 5 0 × 2 0 SHIFT ( =', '30');
    gives('E-11', '6 6 0 ÷ 8 8 0 SHIFT ( =', '75');
    gives('E-11', '2 5 0 0 + 2 5 0 0 × 1 5 SHIFT ( =', '2875');
    gives('E-11', '3 5 0 0 − 3 5 0 0 × 2 5 SHIFT ( =', '2625');
    gives('E-11', '2 dms 2 0 dms 3 0 dms + 0 dms 3 9 dms 3 0 dms =', '3°0\'0"');
    sequence('E-11', 'sexagesimal toggle', [
      ('2 dms 1 5 dms 1 8 dms =', {'result': '2°15\'18"'}),
      ('dms', {'result': '2.255'}),
      ('dms', {'result': '2°15\'18"'}),
    ]);
    sequence('E-11', 'multi-statement', [
      ('3 + 3 ALPHA ∫ 3 × 3 =', {'result': '6', 'ind': 'Disp'}),
      ('=', {'result': '9', 'no': 'Disp'}),
    ]);
    sequence('E-11', 'engineering right', [
      ('1 2 3 4 =', {'result': '1234'}),
      ('ENG', {'result': '1.234×10^[3]'}),
      ('ENG', {'result': '1234×10^[0]'}),
    ]);
    sequence('E-12', 'engineering left', [
      ('1 2 3 =', {'result': '123'}),
      ('SHIFT ENG', {'result': '0.123×10^[3]'}),
      ('SHIFT ENG', {'result': '0.000123×10^[6]'}),
    ]);
    sequence('E-12', 'history', [
      ('1 + 1 = 2 + 2 = 3 + 3 =', {'result': '6', 'ind': '▲', 'no': '▼'}),
      ('↑', {'result': '4', 'expr': '2+2', 'ind': '▲ ▼'}),
      ('↑', {'result': '2', 'ind': '▼', 'no': '▲'}),
      ('↓', {'result': '4'}),
    ]);
    sequence('E-12', 'replay', [
      ('${line}4 × 3 + 2 . 5 =', {'result': '14.5'}),
      ('← DEL DEL DEL DEL', {'expr': '4×3'}),
      ('− 7 . 1 =', {'result': '4.9'}),
    ]);
    sequence('E-12', 'Ans', [
      ('${line}3 × 4 =', {'result': '12'}),
      ('÷ 3 0 =', {'expr': 'Ans÷30', 'result': '0.4'}),
    ]);
    sequence('E-12', 'Ans in natural display', [
      ('1 2 3 + 4 5 6 =', {'result': '579'}),
      ('7 8 9 − Ans =', {'expr': '789-Ans', 'result': '210'}),
    ]);
    sequence('E-13', 'variables', [
      ('3 + 5 SHIFT RCL (−)', {'expr': '3+5→A', 'result': '8'}),
      ('ALPHA (−) × 1 0 =', {'result': '80'}),
      ('RCL (−)', {'result': '8'}),
      ('0 SHIFT RCL (−)', {'result': '0'}),
    ]);
    sequence('E-13', 'independent memory', [
      ('0 SHIFT RCL M+', {'result': '0', 'no': 'M'}),
      ('1 0 × 5 M+', {'expr': '10×5M+', 'result': '50', 'ind': 'M'}),
      ('1 0 + 5 SHIFT M+', {'expr': '10+5M-', 'result': '15'}),
      ('RCL M+', {'result': '35'}),
    ]);
  });

  group('Functions', () {
    gives('E-13', 'SHIFT ×10ˣ SHIFT =', '3.141592654');
    gives('E-13', 'ALPHA ×10ˣ =', '2.718281828');
    gives('E-16.1', '${line}sin 3 0 ) =', '0.5');
    gives('E-16.1', '${line}SHIFT sin 0 . 5 ) =', '30');
    sequence('E-16.2', 'hyp menu', [
      ('hyp', {'lines': '1:sinh  2:cosh\n3:tanh  4:sinh⁻¹\n5:cosh⁻¹ 6:tanh⁻¹'}),
      ('1 1 ) =', {'result': '1.175201194'}),
      ('hyp 5 1 ) =', {'result': '0'}),
    ]);
    sequence('E-16.3', 'angle units', [
      ('( SHIFT ×10ˣ ÷ 2 ) SHIFT Ans', {'lines': '1:°     2:ʳ\n3:ᵍ'}),
      ('2 =', {'result': '90'}),
      ('5 0 SHIFT Ans 3 =', {'result': '45'}),
    ]);
    gives('E-16.4', 'SHIFT MODE 7 3 SHIFT ln 5 → × 2 =', '2.97×10^[2]');
    gives('E-16.4', '${line}SHIFT MODE 7 3 SHIFT ln 5 ) × 2 =', '2.97×10^[2]');
    gives('E-16.5', 'log 1 0 0 0 ) =', '3');
    gives('E-16.5', 'log 2 SHIFT ) 1 6 ) =', '4');
    gives('E-16.5', 'logb 2 → 1 6 =', '4');
    gives('E-16.6', 'SHIFT MODE 7 3 ln 9 0 ) =', '4.50×10^[0]');
    gives('E-16.7', '1 . 2 × 1 0 x^ 3 =', '1200');
    gives('E-16.7', '( 1 + 1 ) x^ 2 + 2 =', '16');
    gives('E-16.7', '( 5 x² ) SHIFT x² =', '15625');
    gives('E-16.7', 'SHIFT x^ 5 → 3 2 =', '2');
    gives('E-16.7', '${line}5 SHIFT x^ 3 2 ) =', '2');
    sequence('E-17.7', 'root with Fix 3', [
      ('SHIFT MODE 6 3 √ 2 → × 3 =', {'result': '3√[2]'}),
      ('AC √ 2 → × 3 SHIFT =', {'result': '4.243'}),
    ]);
    gives('E-17.7', '${line}SHIFT MODE 6 3 √ 2 ) × 3 =', '4.243');
    gives('E-17.8', '∫ ln ALPHA ) ) → 1 → ALPHA ×10ˣ =', '1');
    gives('E-17.8', '${line}∫ ln ALPHA ) ) SHIFT ) 1 SHIFT ) ALPHA ×10ˣ ) =', '1');
    gives('E-17.9', '${rad}SHIFT ∫ sin ALPHA ) ) → frac SHIFT ×10ˣ → 2 =', '0');
    gives('E-17.9',
        '$rad${line}SHIFT ∫ sin ALPHA ) ) SHIFT ) SHIFT ×10ˣ frac 2 ) =', '0');
    gives('E-17.10', 'SHIFT logb ALPHA ) + 1 → 1 → 5 =', '20');
    gives('E-17.10', '${line}SHIFT logb ALPHA ) + 1 SHIFT ) 1 SHIFT ) 5 ) =', '20');
    sequence('E-17.11', 'Pol', [
      ('SHIFT + √ 2 → SHIFT ) √ 2 → ) =', {'result': 'r=2,θ=45'}),
      ('RCL )', {'result': '2'}),
      ('RCL S⇔D', {'result': '45'}),
    ]);
    gives('E-17.11', '${line}SHIFT + √ 2 ) SHIFT ) √ 2 ) ) =', 'r=2\nθ=45');
    gives('E-17.11', 'SHIFT − √ 2 → SHIFT ) 4 5 ) =', 'X=1,Y=1');
    sequence('E-4', 'wide results scroll', [
      ('${rad}SHIFT + √ 2 → SHIFT ) √ 2 → ) SHIFT =', {'more': 'right'}),
      ('→ → → → → →', {'more': 'left'}),
    ]);
    gives('E-17.12', '( 5 + 3 ) SHIFT x⁻¹ =', '40320');
    gives('E-17.13', 'SHIFT hyp 2 − 7 → × 2 =', '10');
    gives('E-17.13', '${line}SHIFT hyp 2 − 7 ) × 2 =', '10');
    gives('E-18.16', '1 0 SHIFT × 4 =', '5040');
    gives('E-18.16', '1 0 SHIFT ÷ 4 =', '210');
    gives('E-18.17', '${line}SHIFT MODE 6 3 1 0 ÷ 3 × 3 =', '10.000');
    gives('E-18.17', '${line}SHIFT MODE 6 3 SHIFT 0 1 0 ÷ 3 ) × 3 =', '9.999');
    gives('E-43', '${line}sin 3 0 ) + 1 5 =', '15.5');
    gives('E-43', '${line}sin 3 0 + 1 5 =', '0.7071067812');
  });

  group('Complex numbers', () {
    gives('E-18', 'MODE 2 ( 2 + 6 ENG ) ÷ ( 2 ENG ) =', '3-i');
    gives('E-18', 'MODE 2 2 SHIFT (−) 4 5 =', '√[2]+√[2]i');
    gives('E-18', 'MODE 2 SHIFT MODE ↓ 3 2 √ 2 → + √ 2 → ENG =', '2∠45');
    gives('E-18', 'MODE 2 ( 1 − ENG ) x⁻¹ =', '[1/2]+[1/2]i');
    gives('E-18', 'MODE 2 ( 1 + ENG ) x² + ( 1 − ENG ) x² =', '0');
    sequence('E-19', 'conjugate', [
      ('MODE 2 SHIFT 2', {'lines': '1:arg   2:Conjg\n3:▸r∠θ  4:▸a+bi'}),
      ('2 2 + 3 ENG ) =', {'expr': 'Conjg(2+3i)', 'result': '2-3i'}),
    ]);
    gives('E-19', 'MODE 2 SHIFT hyp 1 + ENG =', '√[2]');
    gives('E-19', 'MODE 2 SHIFT 2 1 1 + ENG ) =', '45');
    gives('E-19', 'MODE 2 √ 2 → + √ 2 → ENG SHIFT 2 3 =', '2∠45');
    gives('E-19', 'MODE 2 2 SHIFT (−) 4 5 SHIFT 2 4 =', '√[2]+√[2]i');
    gives('E-18', 'SHIFT MODE 2 MODE 2 1 + 2 ENG =', '1\n+2i');
  });

  group('CALC and SOLVE', () {
    sequence('E-19', 'CALC 3A+B', [
      ('3 ALPHA (−) + ALPHA dms', {'expr': '3A+B'}),
      ('CALC', {'prompt': 'A?', 'result': '0'}),
      ('5 =', {'prompt': 'B?'}),
      ('1 0 =', {'expr': '3A+B', 'result': '25'}),
      ('CALC', {'prompt': 'A?', 'result': '5'}),
      ('7 = 2 0 =', {'result': '41'}),
      ('=', {'prompt': 'A?', 'result': '7'}),
      ('AC', {'expr': ''}),
    ]);
    sequence('E-20', 'CALC with polar output', [
      ('MODE 2 ALPHA (−) + ALPHA dms ENG SHIFT 2 3', {'expr': 'A+Bi▸r∠θ'}),
      ('CALC √ 3 ) = 1 =', {'result': '2∠30'}),
      ('CALC 1 = √ 3 ) =', {'result': '2∠60'}),
    ]);
    sequence('E-20', 'SOLVE y=ax^2+b', [
      ('ALPHA S⇔D ALPHA CALC ALPHA (−) ALPHA ) x² + ALPHA dms', {'expr': 'Y=AX^[2]+B'}),
      ('SHIFT CALC', {'prompt': 'Y?', 'result': '0'}),
      ('0 =', {'prompt': 'A?'}),
      ('1 =', {'prompt': 'B?'}),
      ('(−) 2 =', {'prompt': 'Solve for X', 'result': '0'}),
      ('1 =', {'solution': 'X=1.414213562', 'residual': 'L−R=0'}),
      ('AC', {'expr': ''}),
    ]);
    sequence('E-21', 'repeated SOLVE', [
      ('ALPHA S⇔D ALPHA CALC ALPHA ) x² − ALPHA ) + 1 SHIFT CALC', {'prompt': 'Y?'}),
      ('3 = 1 =', {'solution': 'X=2', 'residual': 'L−R=0'}),
      ('= 7 = =', {'solution': 'X=3'}),
      ('= 1 3 = =', {'solution': 'X=4'}),
    ]);
  });

  group('Statistics', () {
    sequence('E-23.1', 'paired editor', [
      ('MODE 3 2', {'header': 'X Y', 'cell': '0,0'}),
      ('1 7 0 = 1 7 3 = 1 7 9 =', {'cell': '3,0'}),
      ('↓ →', {'cell': '0,1', 'cells': '170 0\n173 0\n179 0', 'value': '0'}),
      ('6 6 = 6 8 = 7 5 =', {'cell': '3,1', 'cells': '173 68\n179 75'}),
    ]);
    sequence('E-24.2', 'frequency data', [
      ('SHIFT MODE ↓ 4 1 MODE 3 1 1 = 2 = 3 = 4 = 5 = ↓ →', {'cell': '0,1'}),
      ('1 = 2 = 3 = 2 =', {'cell': '4,1', 'cells': '3 3\n4 2\n5 1', 'value': '1'}),
      ('AC SHIFT 1 4 2 =', {'result': '3'}),
      ('AC SHIFT 1 4 3 =', {'result': '1.154700538'}),
    ]);
    sequence('E-24.3', 'regressions', [
      ('SHIFT MODE ↓ 4 2 SHIFT MODE 6 3 MODE 3 2', {'ind': 'STAT FIX'}),
      ('2 0 = 1 1 0 = 2 0 0 = 2 9 0 = ↓ →', {}),
      ('3 1 5 0 = 7 3 1 0 = 8 8 0 0 = 9 3 1 0 =', {'cells': '200 8800\n290 9310'}),
      ('AC SHIFT 1 5', {'lines': '1:A     2:B\n3:r     4:x̂\n5:ŷ'}),
      ('3 =', {'expr': 'r', 'result': '0.923'}),
      ('AC SHIFT 1 1 4', {'header': 'X Y', 'cells': '20 3150\n110 7310\n200 8800'}),
      ('AC SHIFT 1 5 3 =', {'result': '0.998'}),
      ('AC SHIFT 1 5 1 =', {'result': '-3857.984'}),
      ('AC SHIFT 1 5 2 =', {'result': '2357.532'}),
      ('AC 1 6 0 SHIFT 1 5 5 =', {'expr': '160ŷ', 'result': '8106.898'}),
    ]);
    sequence('E-25.5', 'normal distribution', [
      ('SHIFT MODE ↓ 4 1 SHIFT MODE 6 3 MODE 3 1', {}),
      ('0 = 1 = 2 = 3 = 4 = 5 = 6 = 7 = 9 = 1 0 = ↓ →', {'cell': '0,1'}),
      ('1 = 2 = 1 = 2 = 2 = 2 = 3 = 4 = 2 = 1 =', {'cells': '9 2\n10 1', 'cell': '10,1'}),
      ('AC 3 SHIFT 1 5', {'lines': '1:P(    2:Q(\n3:R(    4:▸t'}),
      ('4 =', {'expr': '3▸t', 'result': '-0.762'}),
      ('SHIFT 1 5 1 Ans ) =', {'expr': 'P(Ans)', 'result': '0.223'}),
    ]);
  });

  group('Base-n', () {
    sequence('E-26', 'number modes', [
      ('MODE 4', {'base': 'Dec', 'result': '0'}),
      ('BIN', {'base': 'Bin', 'result': '0000000000000000'}),
      ('1 1 + 1 =', {'result': '0000000000000100'}),
      ('AC HEX 1 tan + 1 =', {'expr': '1F+1', 'result': '00000020'}),
      ('AC OCT 7 + 1 =', {'result': '00000000010'}),
    ]);
    sequence('E-27', 'prefixes', [
      ('MODE 4 SHIFT 3', {'lines': '1:and   2:or\n3:xor   4:xnor\n5:Not   6:Neg', 'ind': '▼'}),
      ('↓', {'lines': '1:d     2:h\n3:b     4:o', 'ind': '▲'}),
      ('1 1 0 + SHIFT 3 ↓ 2 1 0 + SHIFT 3 ↓ 3 1 0 + SHIFT 3 ↓ 4 1 0 =',
          {'expr': 'd10+h10+b10+o10', 'result': '36'}),
    ]);
    sequence('E-27', 'converting', [
      ('MODE 4 1 5 × 3 7 =', {'result': '555'}),
      ('HEX', {'result': '0000022B'}),
      ('BIN', {'result': '0000001000101011'}),
      ('OCT', {'result': '00000001053'}),
    ]);
    sequence('E-27', 'logic', [
      ('MODE 4 BIN 1 0 1 0 SHIFT 3 1 1 1 0 0 =', {'result': '0000000000001000'}),
      ('AC 1 0 1 1 SHIFT 3 2 1 1 0 1 0 =', {'result': '0000000000011011'}),
      ('AC 1 0 1 0 SHIFT 3 3 1 1 0 0 =', {'result': '0000000000000110'}),
      ('AC 1 1 1 1 SHIFT 3 4 1 0 1 =', {'result': '1111111111110101'}),
      ('AC SHIFT 3 5 1 0 1 0 ) =', {'result': '1111111111110101'}),
      ('AC SHIFT 3 6 1 0 1 1 0 1 ) =', {'result': '1111111111010011'}),
    ]);
  });

  group('Equations', () {
    sequence('E-29', 'two unknowns', [
      ('MODE 5 1 1 = 2 = 3 = 2 = 3 = 4 =', {'cells': '1 2 3\n2 3 4', 'cell': '1,2'}),
      ('=', {'label': 'X=', 'result': '-1'}),
      ('↓', {'label': 'Y=', 'result': '2'}),
    ]);
    sequence('E-29', 'three unknowns', [
      ('MODE 5 2 1 = (−) 1 = 1 = 2 = 1 = 1 = (−) 1 = 0 = (−) 1 = 1 = 1 = 4 =',
          {'header': 'b c d', 'cells': '-1 1 2\n1 -1 0\n1 1 4'}),
      ('=', {'label': 'X=', 'result': '1'}),
      ('↓', {'label': 'Y=', 'result': '2'}),
      ('↓', {'label': 'Z=', 'result': '3'}),
      ('AC', {'header': 'b c d'}),
    ]);
    sequence('E-29', 'complex roots', [
      ('MODE 5 3 1 = 1 = 3 frac 4 = =', {'label': 'X₁=', 'result': '-[1/2]+[√[2]/2]i'}),
      ('↓', {'label': 'X₂=', 'result': '-[1/2]-[√[2]/2]i'}),
    ]);
    sequence('E-29', 'repeated root', [
      ('MODE 5 3 1 = (−) 2 √ 2 ) = 2 = =', {'label': 'X=', 'result': '√[2]'}),
      ('=', {'header': 'a b c'}),
    ]);
    sequence('E-29', 'cubic order', [
      ('MODE 5 4 1 = (−) 2 = (−) 1 = 2 = =', {'label': 'X₁=', 'result': '-1'}),
      ('↓', {'label': 'X₂=', 'result': '2'}),
      ('↓', {'label': 'X₃=', 'result': '1'}),
    ]);
  });

  group('Matrices', () {
    const load = 'MODE 6 1 5 2 = 1 = 1 = 1 = SHIFT 4 2 2 5 2 = (−) 1 = (−) 1 = 2 = '
        'SHIFT 4 1 3 4 1 = 0 = (−) 1 = 0 = (−) 1 = 1 = AC ';
    sequence('E-30', 'arithmetic and answers', [
      ('$load SHIFT 4 3 × SHIFT 4 4', {'expr': 'MatA×MatB', 'result': '0'}),
      ('=', {'title': 'Ans', 'cells': '3 0\n1 1', 'value': '3'}),
      ('AC SHIFT 4 3 + SHIFT 4 4 =', {'cells': '4 0\n0 3'}),
      ('AC 3 × SHIFT 4 3 =', {'cells': '6 3\n3 3'}),
      ('AC SHIFT 4 7 SHIFT 4 3 ) =', {'result': '1'}),
      ('AC SHIFT 4 8 SHIFT 4 5 ) =', {'cells': '1 0\n0 -1\n-1 1'}),
      ('AC SHIFT 4 3 x⁻¹ =', {'cells': '1 -1\n-1 2'}),
      ('AC SHIFT hyp SHIFT 4 4 ) =', {'cells': '2 1\n1 2'}),
      ('AC SHIFT 4 3 x² =', {'cells': '5 3\n3 2'}),
      ('AC SHIFT 4 3 SHIFT x² =', {'cells': '13 8\n8 5'}),
      ('×', {'expr': 'MatAns×'}),
    ]);
    sequence('E-31', 'copy a matrix', [
      ('$load SHIFT 4 2 1', {'title': 'A', 'cells': '2 1\n1 1'}),
      ('SHIFT RCL hyp', {'title': 'C', 'cells': '2 1\n1 1'}),
      ('AC SHIFT 4 5 + SHIFT 4 3 = SHIFT RCL dms', {'title': 'B', 'cells': '4 2\n2 2'}),
    ]);
  });

  group('Tables and vectors', () {
    sequence('E-33', 'x^2 + 1/2', [
      ('MODE 7 ALPHA ) x² + 1 frac 2', {'expr': 'f(X)=X^[2]+[1/2]'}),
      ('= (−) 1 = 1 = 0 . 5 =', {'cells': '-1 1.5\n-0.5 0.75\n0 0.5', 'value': '-1'}),
      ('AC', {'expr': 'f(X)=X^[2]+[1/2]'}),
    ]);
    const load = 'MODE 8 1 2 1 = 2 = SHIFT 5 2 2 2 3 = 4 = SHIFT 5 1 3 1 2 = (−) 1 = 2 = AC ';
    sequence('E-33', 'vector arithmetic', [
      ('$load SHIFT 5 3 + SHIFT 5 4 =', {'title': 'Ans', 'cells': '4 6'}),
      ('AC 3 × SHIFT 5 3 =', {'cells': '3 6'}),
      ('− SHIFT 5 4 =', {'cells': '0 2'}),
      ('AC SHIFT 5 3 SHIFT 5 7 SHIFT 5 4 =', {'expr': 'VctA·VctB', 'result': '11'}),
      ('AC SHIFT 5 3 × SHIFT 5 4 =', {'cells': '0 0 -2'}),
      ('AC SHIFT hyp SHIFT 5 5 ) =', {'result': '3'}),
      ('SHIFT MODE 6 3 AC ( SHIFT 5 3 SHIFT 5 7 SHIFT 5 4 ) ÷ '
          '( SHIFT hyp SHIFT 5 3 ) SHIFT hyp SHIFT 5 4 ) ) =', {'result': '0.984'}),
      ('SHIFT cos Ans ) =', {'expr': 'cos⁻¹(Ans)', 'result': '10.305'}),
    ]);
  });

  group('Constants, conversions, errors', () {
    gives('E-36', 'frac 1 ↓ √ SHIFT 7 3 2 SHIFT 7 3 3 =', '299792458');
    gives('E-37', '${line}5 SHIFT 8 0 2 =', '1.968503937');
    gives('E-37', '${line}1 0 0 SHIFT 8 2 2 =', '3.527396584');
    gives('E-37', '$line(−) 3 1 SHIFT 8 3 8 =', '-23.8');
    sequence('E-40', 'locate the error', [
      ('1 4 ÷ 0 × 2 =', {'error': 'Math ERROR'}),
      ('→', {'expr': '14÷0×2', 'cursor': 'bar 4'}),
      ('← 1 =', {'expr': '14÷10×2', 'result': '[14/5]'}),
    ]);
  });
}
