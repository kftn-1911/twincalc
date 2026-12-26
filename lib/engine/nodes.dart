/// Structured expression model: rows of symbols and templates with slots.
library;

abstract class Node {
  Seq? row;
  Node copy();
}

/// A single calculator token (one cursor step).
class Sym extends Node {
  Sym(this.id);
  final String id;
  @override
  Sym copy() => Sym(id);
}

/// Natural Display template kinds with their number of slots.
enum T {
  frac(2, 8),
  mix(3, 12),
  sqrt(1, 4),
  cbrt(1, 5),
  xrt(2, 8),
  pow(1, 4),
  ten(1, 5),
  exp(1, 5),
  logb(2, 7),
  abs(1, 4),
  integ(3, 13),
  diff(2, 10),
  sum(3, 13);

  const T(this.slots, this.bytes);
  final int slots;

  /// Input-buffer cost in bytes (the guide only says "three to 13 bytes").
  final int bytes;
}

class Tpl extends Node {
  Tpl(this.kind, [List<Seq>? s])
      : slots = s ?? List.generate(kind.slots, (_) => Seq()) {
    for (var i = 0; i < slots.length; i++) {
      slots[i].owner = this;
      slots[i].slot = i;
    }
  }
  final T kind;
  final List<Seq> slots;
  @override
  Tpl copy() => Tpl(kind, [for (final s in slots) s.copy()]);
}

class Seq {
  Seq([List<Node>? n]) : nodes = [] {
    for (final x in n ?? const <Node>[]) {
      add(x);
    }
  }
  factory Seq.ids(List<String> ids) => Seq([for (final i in ids) Sym(i)]);
  final List<Node> nodes;
  Tpl? owner;
  int slot = 0;

  int get length => nodes.length;
  bool get isEmpty => nodes.isEmpty;
  void add(Node n) => insert(nodes.length, n);
  void insert(int i, Node n) {
    n.row = this;
    nodes.insert(i, n);
  }

  String? idAt(int i) {
    if (i < 0 || i >= nodes.length) return null;
    final n = nodes[i];
    return n is Sym ? n.id : null;
  }

  Seq copy() => Seq([for (final n in nodes) n.copy()]);

  int get bytes => nodes.fold<int>(
      0,
      (a, n) => n is Tpl
          ? a + n.kind.bytes + n.slots.fold<int>(0, (b, s) => b + s.bytes)
          : a + tokenBytes((n as Sym).id));

  int get depth => nodes.fold<int>(0, (a, n) {
        if (n is! Tpl) return a;
        final d = 1 + n.slots.fold<int>(0, (b, s) => s.depth > b ? s.depth : b);
        return d > a ? d : a;
      });

  bool any(bool Function(Node) f) => nodes.any((n) =>
      f(n) || (n is Tpl && n.slots.any((s) => s.any(f))));

  /// Compact text used for persistence and assertions.
  String encode() => nodes
      .map((n) => n is Sym
          ? '{${n.id}}'
          : '[${(n as Tpl).kind.name}|${n.slots.map((s) => s.encode()).join('|')}]')
      .join();
}

int tokenBytes(String id) => switch (id) {
      'int(' || 'diff(' || 'sum(' => 3,
      _ => 1,
    };

/// Function tokens carrying their opening parenthesis.
const Map<String, String> kFuncLabels = {
  'sin(': 'sin(', 'cos(': 'cos(', 'tan(': 'tan(',
  'asin(': 'sin\uE001(', 'acos(': 'cos\uE001(', 'atan(': 'tan\uE001(',
  'sinh(': 'sinh(', 'cosh(': 'cosh(', 'tanh(': 'tanh(',
  'asinh(': 'sinh\uE001(', 'acosh(': 'cosh\uE001(', 'atanh(': 'tanh\uE001(',
  'log(': 'log(', 'ln(': 'ln(', 'sqrt(': '√(', 'cbrt(': '∛(',
  'Abs(': 'Abs(', 'Pol(': 'Pol(', 'Rec(': 'Rec(', 'RanInt(': 'RanInt#(',
  'Rnd(': 'Rnd(', 'int(': '∫(', 'diff(': 'd/dx(', 'sum(': 'Σ(',
  '10^(': '10^(', 'e^(': '\uE002^(', 'arg(': 'arg(', 'Conjg(': 'Conjg(',
  'P(': 'P(', 'Q(': 'Q(', 'R(': 'R(', 'Not(': 'Not(', 'Neg(': 'Neg(',
  'det(': 'det(', 'Trn(': 'Trn(', //
};

const List<String> kConstLabels = [
  'm\uE020', 'm\uE021', 'm\uE022', 'm\uE023', 'a₀', 'h', 'μ\uE024', 'μ\uE025',
  'ħ', 'α', 'r\uE022', 'λ\uE026', 'γ\uE020', 'λ\uE026\uE020', 'λ\uE026\uE021',
  'R\uE028', 'u', 'μ\uE020', 'μ\uE022', 'μ\uE021', 'μ\uE023', 'F',
  '\uE007', 'N\uE027', 'k', 'V\uE029', 'R', 'C₀', 'C₁', 'C₂', 'σ', 'ε₀', 'μ₀',
  'Φ₀', 'g', 'G₀', 'Z₀', 't', 'G', 'atm', //
];

const List<String> kConvLabels = [
  'in▸cm', 'cm▸in', 'ft▸m', 'm▸ft', 'yd▸m', 'm▸yd', 'mile▸km', 'km▸mile',
  'n mile▸m', 'm▸n mile', 'acre▸m²', 'm²▸acre', 'gal(US)▸ℓ', 'ℓ▸gal(US)',
  'gal(UK)▸ℓ', 'ℓ▸gal(UK)', 'pc▸km', 'km▸pc', 'km/h▸m/s', 'm/s▸km/h',
  'oz▸g', 'g▸oz', 'lb▸kg', 'kg▸lb', 'atm▸Pa', 'Pa▸atm', 'mmHg▸Pa',
  'Pa▸mmHg', 'hp▸kW', 'kW▸hp', 'kgf/cm²▸Pa', 'Pa▸kgf/cm²', 'kgf·m▸J',
  'J▸kgf·m', 'lbf/in²▸kPa', 'kPa▸lbf/in²', '°F▸°C', '°C▸°F', 'J▸cal',
  'cal▸J', //
];

const Map<String, String> kStatLabels = {
  's:Sx2': 'Σx²', 's:Sx': 'Σx', 's:Sy2': 'Σy²', 's:Sy': 'Σy', 's:Sxy': 'Σxy',
  's:Sx3': 'Σx³', 's:Sx2y': 'Σx²y', 's:Sx4': 'Σx⁴', 's:n': 'n',
  's:mx': '\uE010', 's:ox': 'σ\uE014', 's:sx': 's\uE014', 's:my': '\uE011',
  's:oy': 'σ\uE015', 's:sy': 's\uE015', 's:A': 'A', 's:B': 'B', 's:C': 'C',
  's:r': 'r', 's:minX': 'minX', 's:maxX': 'maxX', 's:minY': 'minY',
  's:maxY': 'maxY', //
};

const Map<String, String> _labels = {
  'E': '\uE004\uE005', '*': '×', '/': '÷', 'neg': '\uE008', 'pi': 'π',
  'e': '\uE002', 'i': '\uE003', 'frac': '⌟', 'nPr': '\uE00A', 'nCr': '\uE00B',
  'ang': '∠', 'dot': '·', 'and': ' and ', 'or': ' or ', 'xor': ' xor ',
  'xnor': ' xnor ', 'sq': '²', 'cu': '³', 'inv': '\uE001', '!': '!', '%': '%',
  'dms': '°', 'deg': '°', 'rad': 'ʳ', 'gra': 'ᵍ', '^(': '^(',
  'xrt(': 'ˣ√(', 'toT': '▸t', 'xh': '\uE012', 'xh1': '\uE012₁',
  'xh2': '\uE012₂', 'yh': '\uE013', 'topol': '▸r∠θ', 'torect': '▸a+b\uE003',
  'E_': 'E', 'bd': 'd', 'bh': 'h', 'bb': 'b', 'bo': 'o', '-': '−', 'min': "'",
  'sec': '"', 'sto': '→', //
};

String tokenLabel(String id) {
  final l = kFuncLabels[id] ?? _labels[id] ?? kStatLabels[id];
  if (l != null) return l;
  if (id.length == 3 && id[0] == 'c' && _isNum(id, 1)) {
    return kConstLabels[int.parse(id.substring(1)) - 1];
  }
  if (id.length == 3 && id[0] == 'v' && _isNum(id, 1)) {
    return kConvLabels[int.parse(id.substring(1)) - 1];
  }
  if (id.length == 2 && id[0] == 'h') return id[1];
  return id;
}

bool _isNum(String s, int from) => int.tryParse(s.substring(from)) != null;

const Map<String, String> _plain = {
  '\uE001': '⁻¹', '\uE002': 'e', '\uE003': 'i', '\uE004': '×', '\uE005': '10',
  '\uE006': '', '\uE007': 'e', '\uE008': '-', '\uE00A': 'P', '\uE00B': 'C',
  '\uE010': 'x̄', '\uE011': 'ȳ', '\uE012': 'x̂', '\uE013': 'ŷ', '\uE014': 'x',
  '\uE015': 'y', '\uE020': 'p', '\uE021': 'n', '\uE022': 'e', '\uE023': 'μ',
  '\uE024': 'N', '\uE025': 'B', '\uE026': 'c', '\uE027': 'A', '\uE028': '∞',
  '\uE029': 'm', '−': '-', //
};

/// Replaces private glyph codes with ordinary text (tests, accessibility).
String plainText(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    final c = String.fromCharCode(r);
    b.write(_plain[c] ?? c);
  }
  return b.toString();
}

/// Readable one-line form of a row.
String seqText(Seq s) => s.nodes.map((n) {
      if (n is Sym) return plainText(tokenLabel(n.id));
      final t = n as Tpl;
      final a = [for (final x in t.slots) seqText(x)];
      return switch (t.kind) {
        T.frac => '[${a[0]}/${a[1]}]',
        T.mix => '[${a[0]} ${a[1]}/${a[2]}]',
        T.sqrt => '√[${a[0]}]',
        T.cbrt => '∛[${a[0]}]',
        T.xrt => '${a[0]}√[${a[1]}]',
        T.pow => '^[${a[0]}]',
        T.ten => '10^[${a[0]}]',
        T.exp => 'e^[${a[0]}]',
        T.logb => 'log_[${a[0]}]([${a[1]}])',
        T.abs => '|${a[0]}|',
        T.integ => '∫[${a[1]},${a[2]}](${a[0]})dx',
        T.diff => 'd/dx(${a[0]})|x=${a[1]}',
        T.sum => 'Σ[x=${a[1]},${a[2]}](${a[0]})',
      };
    }).join();
