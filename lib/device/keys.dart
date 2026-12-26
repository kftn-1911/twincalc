/// The 50 physical keys, their legends and bindings.
library;

enum Key {
  shift, alpha, up, down, left, right, mode, on, //
  calc, integ, inv, logb,
  frac, sqrt, sq, pow, log, ln,
  neg, dms, hyp, sin, cos, tan,
  rcl, eng, lp, rp, sd, mplus,
  d7, d8, d9, del, ac,
  d4, d5, d6, mul, div,
  d1, d2, d3, add, sub,
  d0, dot, exp, ans, eq,
}

enum Layer { none, shift, alpha }

int? digitOf(Key k) => switch (k) {
      Key.d0 => 0, Key.d1 => 1, Key.d2 => 2, Key.d3 => 3, Key.d4 => 4, //
      Key.d5 => 5, Key.d6 => 6, Key.d7 => 7, Key.d8 => 8, Key.d9 => 9,
      _ => null,
    };

/// Variable selected by a key after STO, RCL or ALPHA.
const Map<Key, String> kVarKeys = {
  Key.neg: 'A', Key.dms: 'B', Key.hyp: 'C', Key.sin: 'D', Key.cos: 'E_', //
  Key.tan: 'F', Key.rp: 'X', Key.sd: 'Y', Key.mplus: 'M',
};

/// Spoken/README names of the three layers of each key.
class KeyInfo {
  const KeyInfo(this.main, [this.shift, this.alpha, this.shortcut]);
  final String main;
  final String? shift, alpha, shortcut;
}

const Map<Key, KeyInfo> kKeyInfo = {
  Key.shift: KeyInfo('SHIFT', null, null, 'F1 or Tab'),
  Key.alpha: KeyInfo('ALPHA', null, null, 'F2 or `'),
  Key.up: KeyInfo('Up', null, null, 'Up'),
  Key.down: KeyInfo('Down', null, null, 'Down'),
  Key.left: KeyInfo('Left', null, null, 'Left'),
  Key.right: KeyInfo('Right', null, null, 'Right'),
  Key.mode: KeyInfo('MODE', 'SETUP', null, 'F3 or m'),
  Key.on: KeyInfo('ON', null, null, 'F4 or Home'),
  Key.calc: KeyInfo('CALC', 'SOLVE', '=', 'F5 or k'),
  Key.integ: KeyInfo('Integral', 'Derivative', ':', 'F6 or i'),
  Key.inv: KeyInfo('Reciprocal', 'Factorial', null, 'F7 or v'),
  Key.logb: KeyInfo('Log base', 'Summation', null, 'F8 or b'),
  Key.frac: KeyInfo('Fraction', 'Mixed fraction', null, 'f or \\'),
  Key.sqrt: KeyInfo('Square root', 'Cube root', null, 'r'),
  Key.sq: KeyInfo('Square', 'Cube', 'DEC', 'q'),
  Key.pow: KeyInfo('Power', 'Indexed root', 'HEX', '^'),
  Key.log: KeyInfo('log', '10 to a power', 'BIN', 'l'),
  Key.ln: KeyInfo('ln', 'e to a power', 'OCT', 'n'),
  Key.neg: KeyInfo('Negative', 'Polar angle', 'A', '_'),
  Key.dms: KeyInfo('Degrees minutes seconds', 'Arrow', 'B', "' or \""),
  Key.hyp: KeyInfo('hyp', 'Abs', 'C', 'h'),
  Key.sin: KeyInfo('sin', 'Inverse sin', 'D', 's'),
  Key.cos: KeyInfo('cos', 'Inverse cos', 'E', 'c'),
  Key.tan: KeyInfo('tan', 'Inverse tan', 'F', 't'),
  Key.rcl: KeyInfo('RCL', 'STO', null, 'F9 or o'),
  Key.eng: KeyInfo('ENG', 'ENG left', 'i', 'g'),
  Key.lp: KeyInfo('(', '%', null, '('),
  Key.rp: KeyInfo(')', ',', 'X', ')'),
  Key.sd: KeyInfo('S to D', 'Mixed to improper', 'Y', 'd'),
  Key.mplus: KeyInfo('M+', 'M minus', 'M', 'p'),
  Key.d7: KeyInfo('7', 'CONST', null, '7'),
  Key.d8: KeyInfo('8', 'CONV', null, '8'),
  Key.d9: KeyInfo('9', 'CLR', null, '9'),
  Key.del: KeyInfo('DEL', 'INS', null, 'Backspace or Delete'),
  Key.ac: KeyInfo('AC', 'OFF', null, 'Escape'),
  Key.d4: KeyInfo('4', 'MATRIX', null, '4'),
  Key.d5: KeyInfo('5', 'VECTOR', null, '5'),
  Key.d6: KeyInfo('6', null, null, '6'),
  Key.mul: KeyInfo('Multiply', 'nPr', null, '* or x'),
  Key.div: KeyInfo('Divide', 'nCr', null, '/'),
  Key.d1: KeyInfo('1', 'STAT', null, '1'),
  Key.d2: KeyInfo('2', 'CMPLX', null, '2'),
  Key.d3: KeyInfo('3', 'BASE', null, '3'),
  Key.add: KeyInfo('Plus', 'Pol', null, '+'),
  Key.sub: KeyInfo('Minus', 'Rec', null, '-'),
  Key.d0: KeyInfo('0', 'Rnd', null, '0'),
  Key.dot: KeyInfo('Decimal point', 'Ran#', 'RanInt', '.'),
  Key.exp: KeyInfo('Times ten to the power', 'Pi', 'e', 'e'),
  Key.ans: KeyInfo('Ans', 'DRG', null, 'a'),
  Key.eq: KeyInfo('Equals', 'Decimal result', null, 'Enter or ='),
};

/// Parses the notation used in tests and docs, e.g. "SHIFT MODE 4 sin".
const Map<String, Key> kKeyNames = {
  'SHIFT': Key.shift, 'ALPHA': Key.alpha, '↑': Key.up, '↓': Key.down, //
  '←': Key.left, '→': Key.right, 'MODE': Key.mode, 'ON': Key.on,
  'CALC': Key.calc, '∫': Key.integ, 'x⁻¹': Key.inv, 'logb': Key.logb,
  'frac': Key.frac, '√': Key.sqrt, 'x²': Key.sq, 'x^': Key.pow,
  'log': Key.log, 'ln': Key.ln, 'DEC': Key.sq, 'HEX': Key.pow,
  'BIN': Key.log, 'OCT': Key.ln, '(−)': Key.neg, 'dms': Key.dms,
  'hyp': Key.hyp, 'sin': Key.sin, 'cos': Key.cos, 'tan': Key.tan,
  'RCL': Key.rcl, 'ENG': Key.eng, '(': Key.lp, ')': Key.rp,
  'S⇔D': Key.sd, 'M+': Key.mplus, '7': Key.d7, '8': Key.d8, '9': Key.d9,
  'DEL': Key.del, 'AC': Key.ac, '4': Key.d4, '5': Key.d5, '6': Key.d6,
  '×': Key.mul, '÷': Key.div, '1': Key.d1, '2': Key.d2, '3': Key.d3,
  '+': Key.add, '−': Key.sub, '-': Key.sub, '0': Key.d0, '.': Key.dot,
  '×10ˣ': Key.exp, 'Ans': Key.ans, '=': Key.eq,
};

List<Key> parseKeys(String s) => [
      for (final t in s.trim().split(RegExp(r'\s+')))
        kKeyNames[t] ?? (throw ArgumentError('Unknown key "$t"'))
    ];
