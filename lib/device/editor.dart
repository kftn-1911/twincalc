/// Cursor-based editing of a structured expression.
library;

import '../engine/eval.dart';
import '../engine/nodes.dart';
import '../lcd/font.dart';
import '../lcd/layout.dart';
import 'keys.dart';

class Editor {
  Editor({this.math = false, Seq? root}) : root = root ?? Seq() {
    row = this.root;
    pos = row.length;
  }

  /// Natural Display input (templates) or Linear Display input.
  bool math;
  Seq root;
  late Seq row;
  late int pos;
  bool overwrite = false;

  /// SHIFT DEL in Natural Display: the next template takes what follows.
  bool wrap = false;

  static const int maxBytes = 99;
  int get free => maxBytes - root.bytes;
  bool get isEmpty => root.isEmpty;

  void clear() => load(Seq());
  void load(Seq s, {bool atStart = false}) {
    root = s;
    row = s;
    pos = atStart ? 0 : s.length;
    wrap = false;
  }

  bool _fits(int bytes) => bytes <= free;

  static const _powers = {'sq', 'cu', 'inv', '^('};
  bool _prevIsPower() {
    if (pos == 0) return false;
    final n = row.nodes[pos - 1];
    return n is Tpl ? n.kind == T.pow : _powers.contains((n as Sym).id);
  }

  void insert(String id) {
    wrap = false;
    if (_powers.contains(id)) {
      // Powers cannot be entered consecutively (guide E-14).
      if (_prevIsPower()) return;
      if (math) {
        final fill = switch (id) {
          'sq' => ['2'],
          'cu' => ['3'],
          _ => ['neg', '1'],
        };
        _place(Tpl(T.pow, [Seq.ids(fill)]), after: true);
        return;
      }
    }
    if (overwrite && !math && pos < row.length) {
      final old = row.nodes.removeAt(pos);
      if (!_fits(tokenBytes(id))) {
        row.insert(pos, old);
        return;
      }
      row.insert(pos, Sym(id));
      pos++;
      return;
    }
    if (!_fits(tokenBytes(id))) return;
    row.insert(pos, Sym(id));
    pos++;
  }

  bool _place(Tpl t, {bool after = false}) {
    final need = Seq([t.copy()]).bytes;
    if (!_fits(need)) return false;
    row.insert(pos, t);
    if (_tooTall()) {
      row.nodes.removeAt(pos);
      return false;
    }
    if (after) {
      pos++;
    } else {
      row = t.slots[0];
      pos = 0;
    }
    return true;
  }

  /// Two display screens of 31 lines, and a sane nesting depth.
  bool _tooTall() =>
      root.depth > 12 || layoutSeq(root, Sz.large).h > 62;

  void template(T k) {
    if (k == T.pow && _prevIsPower()) return;
    if (wrap) {
      _wrap(k);
      return;
    }
    if (k == T.frac) {
      final from = _termStart();
      if (from < pos) {
        final part = row.nodes.sublist(from, pos);
        final keepRow = row, keepPos = pos;
        row.nodes.removeRange(from, pos);
        pos = from;
        final t = Tpl(T.frac, [Seq(part), Seq()]);
        if (_place(t)) {
          row = t.slots[1];
          pos = 0;
        } else {
          for (var i = 0; i < part.length; i++) {
            keepRow.insert(from + i, part[i]);
          }
          row = keepRow;
          pos = keepPos;
        }
        return;
      }
    }
    _place(Tpl(k));
  }

  static const _stops = {
    '+', '-', '*', '/', ',', '=', ':', 'nPr', 'nCr', 'ang', 'dot', 'neg', //
    'topol', 'torect'
  };

  /// Start of the term immediately left of the cursor.
  int _termStart() {
    var i = pos, depth = 0;
    while (i > 0) {
      final id = row.idAt(i - 1);
      if (id == ')') {
        depth++;
      } else if (id == '(' || (id != null && kFuncLabels.containsKey(id))) {
        if (depth == 0) break;
        depth--;
      } else if (depth == 0 && id != null && _stops.contains(id)) {
        break;
      }
      i--;
    }
    return i;
  }

  void _wrap(T k) {
    wrap = false;
    bool opens(int i) {
      final id = row.idAt(i);
      return id == '(' || (id != null && kFuncLabels.containsKey(id));
    }

    var end = pos;
    if (end < row.length && opens(end)) {
      var d = 0;
      do {
        if (opens(end)) d++;
        if (row.idAt(end) == ')') d--;
        end++;
      } while (end < row.length && d > 0);
    } else {
      while (end < row.length && !opens(end)) {
        end++;
      }
    }
    final part = row.nodes.sublist(pos, end);
    final host = row, at = pos;
    row.nodes.removeRange(pos, end);
    final t = Tpl(k);
    final into = k == T.logb || k == T.xrt ? 1 : 0;
    final ok = _place(t);
    if (ok) {
      for (final n in part) {
        t.slots[into].add(n);
      }
      if (!_tooTall() && free >= 0) {
        row = t.slots[into];
        pos = 0;
        return;
      }
      host.nodes.removeAt(at);
    }
    for (var i = 0; i < part.length; i++) {
      host.insert(at + i, part[i]);
    }
    row = host;
    pos = at;
  }

  void toggleInsert() {
    if (math) {
      wrap = !wrap;
    } else {
      overwrite = !overwrite;
    }
  }

  void delete() {
    wrap = false;
    if (overwrite && !math) {
      if (pos < row.length) {
        row.nodes.removeAt(pos);
      } else if (pos > 0) {
        row.nodes.removeAt(--pos);
      }
      return;
    }
    if (pos > 0) {
      row.nodes.removeAt(--pos);
      return;
    }
    // At the start of a slot: remove the template, keep its contents.
    final t = row.owner;
    if (t == null) return;
    final p = t.row!;
    var at = p.nodes.indexOf(t);
    p.nodes.removeAt(at);
    var cur = at;
    for (final s in t.slots) {
      if (identical(s, row)) cur = at;
      for (final n in List.of(s.nodes)) {
        p.insert(at++, n);
      }
    }
    row = p;
    pos = cur;
  }

  void left() {
    wrap = false;
    if (pos > 0) {
      final n = row.nodes[pos - 1];
      if (n is Tpl) {
        row = n.slots.last;
        pos = row.length;
      } else {
        pos--;
      }
      return;
    }
    final t = row.owner;
    if (t == null) {
      // Wraps to the end in Natural Display (guide E-7).
      if (math) pos = row.length;
      return;
    }
    if (row.slot > 0) {
      row = t.slots[row.slot - 1];
      pos = row.length;
    } else {
      row = t.row!;
      pos = row.nodes.indexOf(t);
    }
  }

  void right() {
    wrap = false;
    if (pos < row.length) {
      final n = row.nodes[pos];
      if (n is Tpl) {
        row = n.slots.first;
        pos = 0;
      } else {
        pos++;
      }
      return;
    }
    final t = row.owner;
    if (t == null) {
      if (math) pos = 0;
      return;
    }
    if (row.slot + 1 < t.slots.length) {
      row = t.slots[row.slot + 1];
      pos = 0;
    } else {
      row = t.row!;
      pos = row.nodes.indexOf(t) + 1;
    }
  }

  // (from slot, direction) -> slot, for vertical movement.
  static const Map<T, List<(int, int, int)>> _vert = {
    T.frac: [(0, 1, 1), (1, -1, 0)],
    T.mix: [(1, 1, 2), (2, -1, 1)],
    T.integ: [(0, -1, 2), (0, 1, 1), (1, -1, 0), (2, 1, 0)],
    T.sum: [(0, -1, 2), (0, 1, 1), (1, -1, 2), (2, 1, 1)],
    T.diff: [(0, 1, 1), (1, -1, 0)],
    T.logb: [(1, 1, 0), (0, -1, 1)],
    T.xrt: [(1, -1, 0), (0, 1, 1)],
  };

  /// dir is -1 for up and 1 for down. Returns false if nothing moved.
  bool vertical(int dir) {
    wrap = false;
    if (!math) {
      pos = dir < 0 ? 0 : row.length;
      return true;
    }
    Seq? s = row;
    while (s != null && s.owner != null) {
      for (final (f, d, to) in _vert[s.owner!.kind] ?? const <(int, int, int)>[]) {
        if (f == s.slot && d == dir) {
          row = s.owner!.slots[to];
          pos = row.length;
          return true;
        }
      }
      s = s.owner!.row;
    }
    return false;
  }

  /// Position as a path, stable across copies of the expression.
  static List<int> pathOf(Seq r, int pos) {
    final out = [pos];
    Seq? s = r;
    while (s?.owner != null) {
      final t = s!.owner!;
      out.insert(0, s.slot);
      out.insert(0, t.row!.nodes.indexOf(t));
      s = t.row;
    }
    return out;
  }

  void goto(List<int> path) {
    var r = root;
    for (var i = 0; i + 1 < path.length; i += 2) {
      final n = path[i] < r.length ? r.nodes[path[i]] : null;
      if (n is! Tpl) return;
      r = n.slots[path[i + 1]];
    }
    row = r;
    pos = path.last.clamp(0, r.length);
    wrap = false;
  }
}

/// What a key types: a token, a template, or nothing.
class Typed {
  const Typed.tok(this.id) : tpl = null;
  const Typed.tem(T this.tpl) : id = null;
  final String? id;
  final T? tpl;

  /// Tokens that continue from the previous answer.
  bool get takesAns {
    if (tpl != null) return tpl == T.pow;
    final i = id!;
    return const {
          '+', '-', '*', '/', 'nPr', 'nCr', 'sq', 'cu', 'inv', '!', '%', //
          '^(', 'xrt(', 'frac', 'ang', 'dot', 'and', 'or', 'xor', 'xnor',
          'deg', 'rad', 'gra', 'toT', 'xh', 'xh1', 'xh2', 'yh', 'topol',
          'torect'
        }.contains(i) ||
        (i.length == 3 && i[0] == 'v' && int.tryParse(i.substring(1)) != null);
  }
}

/// Maps a key to input for the current mode. [cell] is true in editors,
/// where Pol, Rec and multi-statements are not accepted.
Typed? typedFor(Key k, Layer l, Mode m, {required bool math, int radix = 10, bool cell = false}) {
  Typed t(String id) => Typed.tok(id);
  final base = m == Mode.base;
  final d = digitOf(k);
  if (l == Layer.none && d != null) return t('$d');
  if (l == Layer.alpha) {
    final v = kVarKeys[k];
    if (v != null) return t(v);
    return switch (k) {
      Key.calc => (m == Mode.comp || m == Mode.cmplx) && !cell ? t('=') : null,
      Key.integ => cell || m == Mode.table ? null : t(':'),
      Key.dot => base ? null : t('RanInt('),
      Key.exp => base ? null : t('e'),
      _ => null,
    };
  }
  if (base) {
    if (l == Layer.shift) return null;
    if (radix == 16) {
      final h = const {
        Key.neg: 'hA', Key.dms: 'hB', Key.hyp: 'hC', Key.sin: 'hD', //
        Key.cos: 'hE', Key.tan: 'hF'
      }[k];
      if (h != null) return t(h);
    }
    return switch (k) {
      Key.neg => t('neg'),
      Key.lp => t('('),
      Key.rp => t(')'),
      Key.add => t('+'),
      Key.sub => t('-'),
      Key.mul => t('*'),
      Key.div => t('/'),
      Key.ans => t('Ans'),
      _ => null,
    };
  }
  final calculus = m == Mode.comp && !cell;
  if (l == Layer.shift) {
    return switch (k) {
      Key.integ => !calculus ? null : math ? const Typed.tem(T.diff) : t('diff('),
      Key.logb => !calculus ? null : math ? const Typed.tem(T.sum) : t('sum('),
      Key.inv => t('!'),
      Key.frac => math ? const Typed.tem(T.mix) : t('frac'),
      Key.sqrt => math ? const Typed.tem(T.cbrt) : t('cbrt('),
      Key.sq => t('cu'),
      Key.pow => math ? const Typed.tem(T.xrt) : t('xrt('),
      Key.log => math ? const Typed.tem(T.ten) : t('10^('),
      Key.ln => math ? const Typed.tem(T.exp) : t('e^('),
      Key.neg => m == Mode.cmplx ? t('ang') : null,
      Key.hyp => math ? const Typed.tem(T.abs) : t('Abs('),
      Key.sin => t('asin('),
      Key.cos => t('acos('),
      Key.tan => t('atan('),
      Key.lp => t('%'),
      Key.rp => t(','),
      Key.mul => t('nPr'),
      Key.div => t('nCr'),
      Key.add => cell || m == Mode.cmplx || m == Mode.table ? null : t('Pol('),
      Key.sub => cell || m == Mode.cmplx || m == Mode.table ? null : t('Rec('),
      Key.d0 => t('Rnd('),
      Key.dot => t('Ran#'),
      Key.exp => t('pi'),
      _ => null,
    };
  }
  return switch (k) {
    Key.integ => !calculus ? null : math ? const Typed.tem(T.integ) : t('int('),
    Key.inv => t('inv'),
    Key.logb => math ? const Typed.tem(T.logb) : null,
    Key.frac => math ? const Typed.tem(T.frac) : t('frac'),
    Key.sqrt => math ? const Typed.tem(T.sqrt) : t('sqrt('),
    Key.sq => t('sq'),
    Key.pow => math ? const Typed.tem(T.pow) : t('^('),
    Key.log => t('log('),
    Key.ln => t('ln('),
    Key.neg => t('neg'),
    Key.dms => t('dms'),
    Key.sin => t('sin('),
    Key.cos => t('cos('),
    Key.tan => t('tan('),
    Key.eng => m == Mode.cmplx ? t('i') : null,
    Key.lp => t('('),
    Key.rp => t(')'),
    Key.add => t('+'),
    Key.sub => t('-'),
    Key.mul => t('*'),
    Key.div => t('/'),
    Key.dot => t('.'),
    Key.exp => t('E'),
    Key.ans => t('Ans'),
    _ => null,
  };
}
