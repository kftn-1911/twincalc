// The sixteen independent checks of section 6 of the specification.
import 'package:flutter_test/flutter_test.dart';
import 'harness.dart';

void main() {
  group('Specification checks', () {
    sequence('S6.1', 'fraction and S-D', [
      ('1 ÷ 2 + 1 ÷ 3 =', {'result': '[5/6]', 'ind': 'D Math'}),
      ('S⇔D', {'result': '0.8333333333'}),
      ('S⇔D', {'result': '[5/6]'}),
    ]);
    gives('S6.2', '(−) 3 x² =', '-9');
    gives('S6.2', '( (−) 3 ) x² =', '9');
    sequence('S6.3', 'radians', [
      ('SHIFT', {'ind': 'S'}),
      ('MODE', {'lines': '1:MthIO 2:LineIO\n3:Deg   4:Rad\n5:Gra   6:Fix\n7:Sci   8:Norm', 'ind': '▼'}),
      ('4', {'ind': 'R', 'no': 'D'}),
      ('sin SHIFT ×10ˣ ÷ 2 ) =', {'expr': 'sin(π÷2)', 'result': '1'}),
    ]);
    sequence('S6.4', 'LineIO Fix 2', [
      ('SHIFT MODE 2', {'no': 'Math'}),
      ('SHIFT MODE 6', {'lines': 'Fix 0~9?'}),
      ('2', {'ind': 'FIX'}),
      ('1 ÷ 3 =', {'result': '0.33'}),
    ]);
    sequence('S6.5', 'FREQ column', [
      ('SHIFT MODE ↓', {'lines': '1:ab/c  2:d/c\n3:CMPLX 4:STAT\n5:Disp  6:◀CONT▶', 'ind': '▲'}),
      ('4', {'lines': 'Frequency?\n1:ON    2:OFF'}),
      ('1', {}),
      ('MODE 3', {'lines': '1:1-VAR 2:A+BX\n3:_+CX² 4:ln X\n5:e^X   6:A·B^X\n7:A·X^B 8:1/X'}),
      ('1', {'header': 'X FREQ', 'ind': 'STAT', 'cell': '0,0'}),
    ]);
    sequence('S6.6', 'complex square', [
      ('MODE 2', {'ind': 'CMPLX'}),
      ('( 1 + ENG ) x² =', {'result': '2i'}),
    ]);
    sequence('S6.7', 'mean', [
      ('MODE 3 1 2 = 4 = 6 =', {'cell': '3,0', 'cells': '4\n6'}),
      ('AC', {'expr': ''}),
      ('SHIFT 1', {'lines': '1:Type  2:Data\n3:Sum   4:Var\n5:Distr 6:MinMax'}),
      ('4', {'lines': '1:n     2:x̄\n3:σx    4:sx'}),
      ('2 =', {'result': '4'}),
    ]);
    sequence('S6.8', 'base conversion', [
      ('MODE 4', {'base': 'Dec', 'result': '0'}),
      ('2 5 5 =', {'result': '255'}),
      ('HEX', {'base': 'Hex', 'result': '000000FF'}),
      ('BIN', {'base': 'Bin', 'result': '0000000011111111'}),
    ]);
    sequence('S6.9', 'quadratic', [
      ('MODE 5', {'lines': '1:anX+bnY=cn\n2:anX+bnY+cnZ=dn\n3:aX²+bX+c=0\n4:aX³+bX²+cX+d=0'}),
      ('3', {'header': 'a b c', 'cells': '0 0 0', 'cell': '0,0'}),
      ('1 = (−) 5 = 6 =', {'cells': '1 -5 6', 'cell': '0,2', 'value': '6'}),
      ('=', {'label': 'X₁=', 'result': '3', 'ind': '▼'}),
      ('=', {'label': 'X₂=', 'result': '2', 'ind': '▲'}),
      ('=', {'cells': '1 -5 6'}),
    ]);
    sequence('S6.10', 'determinant', [
      ('MODE 6', {'lines': 'Matrix?\n1:MatA  2:MatB\n3:MatC'}),
      ('1', {'lines': 'MatA(m×n) m×n?\n1:3×3   2:3×2\n3:3×1   4:2×3\n5:2×2   6:2×1', 'ind': '▼'}),
      ('5', {'title': 'A', 'cells': '0 0\n0 0'}),
      ('1 = 2 = 3 = 4 =', {'cells': '1 2\n3 4', 'cell': '1,1'}),
      ('AC SHIFT 4', {'lines': '1:Dim   2:Data\n3:MatA  4:MatB\n5:MatC  6:MatAns\n7:det   8:Trn'}),
      ('7 SHIFT 4 3 ) =', {'expr': 'det(MatA)', 'result': '-2'}),
    ]);
    sequence('S6.11', 'table', [
      ('MODE 7', {'expr': 'f(X)='}),
      ('ALPHA ) x² =', {'prompt': 'Start?', 'result': '1'}),
      ('(−) 1 =', {'prompt': 'End?', 'result': '5'}),
      ('1 =', {'prompt': 'Step?', 'result': '1'}),
      ('1 =', {'header': 'X F(X)', 'cells': '-1 1\n0 0\n1 1', 'value': '-1'}),
    ]);
    sequence('S6.12', 'vector magnitude', [
      ('MODE 8', {'lines': 'Vector?\n1:VctA  2:VctB\n3:VctC'}),
      ('1', {'lines': 'VctA(m)  m?\n1:3     2:2'}),
      ('2 3 = 4 =', {'cells': '3 4'}),
      ('AC SHIFT hyp SHIFT 5', {'lines': '1:Dim   2:Data\n3:VctA  4:VctB\n5:VctC  6:VctAns\n7:Dot'}),
      ('3 ) =', {'expr': 'Abs(VctA)', 'result': '5'}),
    ]);
    sequence('S6.13', 'speed of light', [
      ('SHIFT 7', {'lines': 'CONSTANT\nNumber 01~40?\n[__]'}),
      ('2', {'lines': 'CONSTANT\nNumber 01~40?\n[2_]'}),
      ('8', {'expr': 'C₀'}),
      ('=', {'result': '299792458'}),
    ]);
    sequence('S6.14', 'inch to cm', [
      ('SHIFT MODE 2 1 SHIFT 8', {'lines': 'CONVERSION\nNumber 01~40?\n[__]'}),
      ('0 1 =', {'expr': '1in▸cm', 'result': '2.54'}),
    ]);
    sequence('S6.15', 'store and recall', [
      ('7 SHIFT RCL', {'ind': 'STO'}),
      ('(−)', {'expr': '7→A', 'result': '7', 'no': 'STO'}),
      ('AC RCL', {'ind': 'RCL'}),
      ('(−)', {'expr': 'A', 'result': '7'}),
    ]);
    sequence('S6.16', 'error recovery', [
      ('1 ÷ 0 =', {'error': 'Math ERROR', 'lines': 'Math ERROR\n[AC]  :Cancel\n[◀][▶]:Goto'}),
      ('←', {'expr': '1÷0', 'cursor': 'bar 3'}),
      ('2 =', {'expr': '1÷02', 'result': '[1/2]'}),
    ]);
  });
}
