/// Token rows -> syntax tree, following the 13-level priority of guide E-8.
library;

import 'dec.dart';
import 'nodes.dart';

class Loc {
  Loc(this.row, this.pos);
  final Seq row;
  final int pos;
}

class Ast {
  Ast(this.op, this.kids, this.row, this.end, {this.lit, this.str});
  final String op;
  final List<Ast> kids;
  final Seq row;
  final int end;

  /// Literal text (numbers) or payload (names).
  final String? str;
  final Dec? lit;

  bool any(bool Function(Ast) f) => f(this) || kids.any((k) => k.any(f));
}

class Statement {
  Statement(this.expr, {this.lhs, this.solveVar, this.fmt});
  final Ast expr;

  /// Left side when the statement is an equality.
  final Ast? lhs;
  final String? solveVar;

  /// 'topol' / 'torect' override.
  final String? fmt;
}

const Set<String> kVars = {'A', 'B', 'C', 'D', 'E_', 'F', 'X', 'Y', 'M'};
const Set<String> _postfix = {'sq', 'cu', 'inv', '!', '%', 'deg', 'rad', 'gra', 'toT'};
const Set<String> _est = {'xh', 'xh1', 'xh2', 'yh'};
const Map<String, (int, int)> _arity = {
  'log(': (1, 2), 'int(': (3, 4), 'diff(': (2, 3), 'sum(': (3, 3),
  'Pol(': (2, 2), 'Rec(': (2, 2), 'RanInt(': (2, 2), //
};

class Parser {
  Parser(this.root, {this.base = 0, this.strictClose = false});
  final Seq root;

  /// 0 for ordinary modes, otherwise the BASE-N radix.
  final int base;

  /// SOLVE does not allow omitted closing parentheses before '='.
  final bool strictClose;
  int _num = 0, _cmd = 0;
  late Seq _r;
  int _p = 0;

  Never _syn([int? at]) =>
      throw CalcError(CalcErr.syntax, Loc(_r, at ?? _p));

  String? get _t => _r.idAt(_p);
  Node? get _n => _p < _r.length ? _r.nodes[_p] : null;

  void _push(int num, int cmd) {
    _num += num;
    _cmd += cmd;
    if (_num > 10 || _cmd > 24) {
      throw CalcError(CalcErr.stack, Loc(_r, _p));
    }
  }

  void _pop(int num, int cmd) {
    _num -= num;
    _cmd -= cmd;
  }

  /// Splits at ':' and parses every statement.
  List<Statement> statements() {
    final out = <Statement>[];
    _r = root;
    _p = 0;
    if (root.isEmpty) _syn();
    while (true) {
      out.add(_statement());
      if (_n == null) break;
      if (_t != ':') _syn();
      _p++;
      if (_n == null) _syn();
    }
    return out;
  }

  Statement _statement() {
    var e = _expr();
    Ast? lhs;
    String? v, fmt;
    if (_t == '=') {
      _p++;
      lhs = e;
      e = _expr();
    }
    if (_t == ',') {
      _p++;
      final id = _t;
      if (id == null || !kVars.contains(id)) _syn();
      v = id;
      _p++;
    }
    if (_t == 'topol' || _t == 'torect') {
      fmt = _t;
      _p++;
    }
    return Statement(e, lhs: lhs, solveVar: v, fmt: fmt);
  }

  Ast _slot(Seq s) {
    final sr = _r, sp = _p;
    _push(0, 1);
    _r = s;
    _p = 0;
    if (s.isEmpty) _syn(0);
    final a = _expr();
    if (_n != null) _syn();
    _pop(0, 1);
    _r = sr;
    _p = sp;
    return a;
  }

  Ast _mk(String op, List<Ast> k, {Dec? lit, String? str}) =>
      Ast(op, k, _r, _p, lit: lit, str: str);

  Ast _bin(Ast Function() next, Set<String> ops) {
    var a = next();
    while (_t != null && ops.contains(_t)) {
      final op = _t!;
      _p++;
      _push(1, 1);
      final b = next();
      _pop(1, 1);
      a = _mk(op, [a, b]);
    }
    return a;
  }

  Ast _expr() => _bin(_and, const {'or', 'xor', 'xnor'});
  Ast _and() => _bin(_add, const {'and'});
  Ast _add() => _bin(_mul, const {'+', '-'});
  Ast _mul() => _bin(_dot, const {'*', '/'});
  Ast _dot() => _bin(_perm, const {'dot'});
  Ast _perm() => _bin(_impl, const {'nPr', 'nCr', 'ang'});

  bool get _startsFactor {
    final n = _n;
    if (n == null) return false;
    if (n is Tpl) return n.kind != T.pow;
    final id = (n as Sym).id;
    if (id == '(' || kFuncLabels.containsKey(id)) return true;
    if (kVars.contains(id) || _names.contains(id)) return true;
    if (id.startsWith('s:') || _isConst(id)) return true;
    if (base != 0 && _isPrefix(id)) return true;
    return false;
  }

  static const _names = {
    'Ans', 'pi', 'e', 'i', 'Ran#', 'MatA', 'MatB', 'MatC', 'MatAns', //
    'VctA', 'VctB', 'VctC', 'VctAns'
  };
  static bool _isConst(String id) =>
      id.length == 3 && id[0] == 'c' && int.tryParse(id.substring(1)) != null;
  static bool _isConv(String id) =>
      id.length == 3 && id[0] == 'v' && int.tryParse(id.substring(1)) != null;
  static bool _isPrefix(String id) =>
      id == 'bd' || id == 'bh' || id == 'bb' || id == 'bo';

  Ast _impl() {
    var a = _conv();
    while (_startsFactor) {
      _push(1, 1);
      final b = _conv();
      _pop(1, 1);
      a = _mk('*', [a, b], str: 'implied');
    }
    return a;
  }

  Ast _conv() {
    var a = _neg();
    while (_t != null && (_isConv(_t!) || _est.contains(_t))) {
      final op = _t!;
      _p++;
      a = _mk('post', [a], str: op);
    }
    return a;
  }

  Ast _neg() {
    final t = _t;
    if (t == 'neg' || t == '-' || t == '+') {
      _p++;
      _push(0, 1);
      final a = _neg();
      _pop(0, 1);
      return t == '+' ? a : _mk('neg', [a]);
    }
    return _frac();
  }

  Ast _frac() {
    final a = _post();
    if (_t != 'frac') return a;
    _p++;
    _push(1, 1);
    final b = _post();
    _pop(1, 1);
    if (_t != 'frac') return _mk('frac', [a, b]);
    _p++;
    _push(2, 2);
    final c = _post();
    _pop(2, 2);
    if (_t == 'frac') _syn();
    return _mk('mix', [a, b, c]);
  }

  Ast _post() {
    var a = _primary();
    while (true) {
      final n = _n;
      if (n is Tpl && n.kind == T.pow) {
        final e = _slot(n.slots[0]);
        _p++;
        a = _mk('pow', [a, e]);
        continue;
      }
      final t = _t;
      if (t == null) return a;
      if (_postfix.contains(t)) {
        _p++;
        a = _mk('post', [a], str: t);
      } else if (t == '^(') {
        _p++;
        final args = _args(1, 1);
        a = _mk('pow', [a, args[0]]);
      } else if (t == 'xrt(') {
        _p++;
        final args = _args(1, 1);
        a = _mk('xrt', [a, args[0]]);
      } else if (t == 'dms') {
        final parts = [a];
        _p++;
        while (parts.length < 3 && _isDigit(_t)) {
          parts.add(_number());
          if (_t != 'dms') _syn();
          _p++;
        }
        a = _mk('dms', parts);
      } else {
        return a;
      }
    }
  }

  static bool _isDigit(String? t) =>
      t != null && t.length == 1 && (t == '.' || (t.compareTo('0') >= 0 && t.compareTo('9') <= 0));

  List<Ast> _args(int lo, int hi) {
    _push(0, 1);
    final l = [_expr()];
    while (_t == ',' && l.length < hi) {
      _p++;
      l.add(_expr());
    }
    if (l.length < lo) _syn();
    _close();
    _pop(0, 1);
    return l;
  }

  /// A closing parenthesis may be omitted at the very end of the input.
  void _close() {
    if (_t == ')') {
      _p++;
    } else if (_n != null && _t != ':' && _t != 'topol' && _t != 'torect') {
      _syn();
    } else if (strictClose) {
      _syn();
    }
  }

  Ast _number() {
    if (!_isDigit(_t)) _syn();
    final b = StringBuffer();
    var dot = false;
    while (_isDigit(_t)) {
      if (_t == '.') {
        if (dot) _syn();
        dot = true;
      }
      b.write(_t);
      _p++;
    }
    if (b.toString() == '.') _syn();
    if (_t == 'E') {
      _p++;
      b.write('e');
      if (_t == 'neg' || _t == '-') {
        b.write('-');
        _p++;
      } else if (_t == '+') {
        _p++;
      }
      var n = 0;
      while (_isDigit(_t) && _t != '.') {
        b.write(_t);
        _p++;
        n++;
      }
      if (n == 0 || n > 2) _syn();
    }
    final s = b.toString();
    Dec d;
    try {
      d = Dec.parse(s);
    } on CalcError catch (e) {
      e.loc ??= Loc(_r, _p);
      rethrow;
    }
    return _mk('num', const [], lit: d, str: s);
  }

  Ast _baseNumber(int radix, {bool prefixed = false}) {
    final b = StringBuffer();
    while (_t != null) {
      final t = _t!;
      String? d;
      if (t.length == 1 && t.compareTo('0') >= 0 && t.compareTo('9') <= 0) {
        d = t;
      } else if (t.length == 2 && t[0] == 'h') {
        d = t[1];
      } else if (prefixed && radix == 16) {
        if (t == 'E_') {
          d = 'E';
        } else if ('ABCDF'.contains(t)) {
          d = t;
        }
      }
      if (d == null) break;
      if (int.parse(d, radix: 16) >= radix) _syn();
      b.write(d);
      _p++;
    }
    if (b.isEmpty) _syn();
    return _mk('bnum', const [], str: '$radix:$b');
  }

  Ast _primary() {
    final n = _n;
    if (n == null) _syn();
    if (n is Tpl) return _template(n);
    final id = (n as Sym).id;
    if (base != 0) {
      if (_isPrefix(id)) {
        _p++;
        return _baseNumber(const {'bd': 10, 'bh': 16, 'bb': 2, 'bo': 8}[id]!,
            prefixed: true);
      }
      if ((_isDigit(id) && id != '.') || (id.length == 2 && id[0] == 'h')) {
        return _baseNumber(base);
      }
    } else if (_isDigit(id)) {
      return _number();
    }
    if (id == '(') {
      _p++;
      _push(0, 1);
      final a = _expr();
      _close();
      _pop(0, 1);
      return _mk('par', [a]);
    }
    if (kFuncLabels.containsKey(id)) {
      _p++;
      final (lo, hi) = _arity[id] ?? (1, 1);
      final a = _args(lo, hi);
      return _mk('fn', a, str: id);
    }
    if (kVars.contains(id)) {
      _p++;
      return _mk('var', const [], str: id);
    }
    if (_names.contains(id) || id.startsWith('s:') || _isConst(id)) {
      _p++;
      return _mk('name', const [], str: id);
    }
    _syn();
  }

  Ast _template(Tpl t) {
    if (t.kind == T.pow) _syn();
    final k = [for (final s in t.slots) _slot(s)];
    _p++;
    return switch (t.kind) {
      T.frac => _mk('frac', k, str: 'tpl'),
      T.mix => _mk('mix', k, str: 'tpl'),
      T.sqrt => _mk('fn', k, str: 'sqrt('),
      T.cbrt => _mk('fn', k, str: 'cbrt('),
      T.xrt => _mk('xrt', k),
      T.ten => _mk('fn', k, str: '10^('),
      T.exp => _mk('fn', k, str: 'e^('),
      T.logb => _mk('fn', k, str: 'log('),
      T.abs => _mk('fn', k, str: 'Abs('),
      T.integ => _mk('fn', k, str: 'int('),
      T.diff => _mk('fn', k, str: 'diff('),
      T.sum => _mk('fn', k, str: 'sum('),
      T.pow => _syn(),
    };
  }
}
