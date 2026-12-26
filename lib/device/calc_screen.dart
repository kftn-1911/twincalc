part of 'device.dart';

/// A result together with the form in which it is displayed.
class ResultView {
  ResultView(this.v, {this.second, this.pair, this.fmt, this.base = false,
      this.equation = false});
  final Value v;
  final Num? second;
  final String? pair, fmt;
  final bool base;
  final bool equation;
  Form form = Form.natural;
  bool surd = true;
  bool? mix;
  int? eng;

  static ResultView of(Outcome o, Device d, {bool decimal = false}) {
    final r = ResultView(o.value,
        second: o.second, pair: o.pair, fmt: o.fmt, base: d.mode == Mode.base);
    r.initial(d, decimal);
    return r;
  }

  void initial(Device d, bool decimal) {
    final x = v;
    if (x is Num && x.sexa && sexaSeq(x.v, d.opts()) != null) {
      form = Form.sexa;
    } else if (d.mathOut) {
      form = decimal ? Form.decimal : Form.natural;
      surd = !decimal;
    } else {
      final frac = x is Num
          ? x.k == K.fraction && second == null
          : x is Cx && (x.re.k == K.fraction || x.im.k == K.fraction) &&
              x.re.k != K.decimal && x.im.k != K.decimal;
      form = frac && !decimal ? Form.fraction : Form.decimal;
    }
  }

  bool _hasAlt(Device d) {
    bool one(Num n) => d.mathOut
        ? naturalSeq(n, d.opts(), surd: surd) != null
        : displayRat(n) != null && !n.isInt;
    final x = v;
    if (x is Num) return one(x) || (second != null && one(second!));
    if (x is Cx) {
      final (a, b) = _parts(d);
      return one(a) || one(b);
    }
    return false;
  }

  Form get _alt => Form.natural;

  void toggleSD(Device d) {
    if (base || v is Mat || v is Vct) return;
    if (eng != null) {
      eng = null;
      form = Form.decimal;
      return;
    }
    if (form == Form.decimal) {
      if (_hasAlt(d)) form = d.mathOut ? _alt : Form.fraction;
    } else {
      form = Form.decimal;
    }
  }

  void toggleMixed(Device d) {
    final x = v;
    if (base || x is! Num || second != null) return;
    final r = displayRat(x);
    if (r == null || r.isInt) return;
    final shown = eng == null && (form == Form.fraction ||
        (form == Form.natural && displayPi(x) == null));
    eng = null;
    if (shown) mix = !(mix ?? d.mixed);
    form = d.mathOut ? Form.natural : Form.fraction;
  }

  void toggleSexa(Device d) {
    final x = v;
    if (base || x is! Num || second != null) return;
    if (form == Form.sexa) {
      form = Form.decimal;
    } else if (sexaSeq(x.v, d.opts()) != null) {
      eng = null;
      form = Form.sexa;
    }
  }

  void engineer(Device d, int dir) {
    final x = v;
    if (base || equation || x is! Num || second != null) return;
    final e = x.v.round(10).e;
    final b = x.isZero ? 0 : (e / 3).floor() * 3;
    final next = eng == null ? (dir < 0 ? b : b + 3) : eng! + 3 * dir;
    if (engSeq(x.v, next, d.opts()) != null) eng = next;
  }

  Seq _one(Num n, Device d, {bool? forceDecimal}) {
    final o = d.opts(mix: mix);
    if (forceDecimal ?? false) return decimalSeq(n.v, o);
    switch (form) {
      case Form.sexa:
        return sexaSeq(n.v, o) ?? decimalSeq(n.v, o);
      case Form.natural:
        return naturalSeq(n, o, surd: surd) ?? decimalSeq(n.v, o);
      case Form.fraction:
        final r = displayRat(n);
        return r == null ? decimalSeq(n.v, o) : ratSeq(r, o);
      case Form.decimal:
        return decimalSeq(n.v, o);
    }
  }

  bool _isPolar(Device d) =>
      fmt == 'topol' || (fmt != 'torect' && d.polar);

  /// (a, b) of a+bi or (r, theta).
  (Num, Num) _parts(Device d) {
    final c = Cx.of(v);
    if (!_isPolar(d)) return (c.re, c.im);
    final ev = Evaluator(d.env);
    return (ev.magnitude(c), atan2N(c.im, c.re, d.env.angle));
  }

  /// Display rows: one in Natural output, up to two in linear output.
  List<(String, Seq)> rows(Device d) {
    final x = v;
    if (base) {
      final s = baseText((x as Num).v.toInt(), d.env.radix);
      return [('', Seq([for (final c in s.split('')) Sym(c == '-' ? 'neg' : 'ABCDEF'.contains(c) ? 'h$c' : c)]))];
    }
    if (pair != null) {
      final l = pair == 'Pol(' ? const ['r=', 'θ='] : const ['X=', 'Y='];
      final a = _one(x as Num, d), b = _one(second!, d);
      if (!d.mathOut) return [(l[0], a), (l[1], b)];
      return [
        ('', Seq([Sym(l[0]), ...a.nodes, Sym(d.comma ? ';' : ','), Sym(l[1]), ...b.nodes]))
      ];
    }
    final polarReal = d.mode == Mode.cmplx && x is Num && _isPolar(d) && !x.isZero && fmt == 'topol';
    if (x is Num && !polarReal) {
      if (eng != null) return [('', engSeq(x.v, eng!, d.opts())!)];
      return [('', _one(x, d))];
    }
    final (a, b) = _parts(d);
    // One part without an exact form makes the whole result decimal.
    final o = d.opts(mix: mix);
    var dec = false;
    if (form == Form.natural) {
      for (final n in [a, b]) {
        if (!n.isInt && naturalSeq(n, o, surd: surd) == null) dec = true;
      }
    }
    Seq s(Num n) => _one(n, d, forceDecimal: dec);
    if (_isPolar(d)) {
      if (!d.mathOut) return [('', s(a)), ('', Seq([Sym('ang'), ...s(b).nodes]))];
      return [('', Seq([...s(a).nodes, Sym('ang'), ...s(b).nodes]))];
    }
    final neg = b.isNeg;
    final mag = neg ? -b : b;
    final unit = mag.v == Dec.one && (d.env.fmt == DispFmt.norm || (form == Form.natural && !dec));
    final im = [if (!unit) ...s(mag).nodes, Sym('i')];
    if (a.isZero) {
      return [('', Seq([if (neg) Sym('neg'), ...im]))];
    }
    if (!d.mathOut) {
      return [('', s(a)), ('', Seq([Sym(neg ? '-' : '+'), ...im]))];
    }
    return [('', Seq([...s(a).nodes, Sym(neg ? '-' : '+'), ...im]))];
  }

  /// Draws at the bottom right. Returns true if the value must be scrolled.
  bool draw(Frame f, Device d, {int scroll = 0, bool label = false}) {
    final rs = rows(d);
    f.text['result'] = rs.map((r) => r.$1 + seqText(r.$2)).join('\n');
    if (rs.length == 2) {
      for (var i = 0; i < 2; i++) {
        final b = layoutSeq(rs[i].$2, Sz.large);
        final y = i == 0 ? 16 : 26;
        f.sheet.clear(0, y - 4, Sheet.w, 9);
        f.sheet.text(rs[i].$1, Sz.large, 0, y - 4);
        b.paint(Pen(f.sheet), math.max(0, Sheet.w - b.w), y);
      }
      return false;
    }
    final b = layoutSeq(rs[0].$2, Sz.large);
    final axis = Sheet.h - 1 - b.dn;
    if (b.w <= Sheet.w) {
      final x = Sheet.w - b.w;
      f.sheet.clear(x - 1, axis - b.up, b.w + 1, b.h);
      b.paint(Pen(f.sheet), x, axis);
      return false;
    }
    f.sheet.clear(0, axis - b.up, Sheet.w, b.h);
    final max = b.w - Sheet.w + 6;
    final off = math.min(scroll, max);
    b.paint(Pen(f.sheet), -off + (off > 0 ? 6 : 0), axis);
    if (off > 0) {
      f.sheet.clear(0, axis - b.up, 6, b.h);
      f.sheet.text('\uE00D', Sz.large, 0, axis - 4);
    }
    if (off < max) {
      f.sheet.clear(Sheet.w - 6, axis - b.up, 6, b.h);
      f.sheet.text('▸', Sz.large, Sheet.w - 5, axis - 4);
    }
    f.text['more'] = off < max ? 'right' : 'left';
    return true;
  }
}

/// Draws an editable or read-only expression, scrolled so the cursor shows.
void drawExpression(Frame f, Seq root, {Editor? ed, String prefix = '',
    bool truncate = false, Sz size = Sz.large, int y = 1, int height = Sheet.h}) {
  f.text['expr'] = prefix + seqText(root);
  final content = layoutSeq(root, size);
  final pre = prefix.runes.length * size.adv;
  final probe = Pen(null);
  content.paint(probe, pre, 0);
  int x = 0;
  CursorSpot? spot;
  if (ed != null) {
    final l = probe.spots[ed.row];
    if (l != null) spot = l[math.min(ed.pos, l.length - 1)];
  }
  final width = pre + content.w;
  if (spot != null) {
    final cx = spot.x;
    // Whole characters scroll away, so none is cut beside the arrow.
    if (width + 2 > Sheet.w && cx > Sheet.w - 8) x = -((cx - Sheet.w + 8 + 5) ~/ 6) * 6;
  }
  int axis = y + math.max<int>(content.up, size.axis);
  if (spot != null && content.h + y > height) {
    final top = axis + spot.axis - spot.sz.axis;
    final bot = top + spot.sz.h - 1;
    if (bot > height - 1) axis -= bot - (height - 1);
  }
  final pen = Pen(f.sheet);
  if (prefix.isNotEmpty) {
    f.sheet.text(prefix, size, x, axis - size.axis);
  }
  content.paint(pen, pre + x, axis);
  if (x < 0) {
    f.sheet.clear(0, 0, 6, height);
    f.sheet.text('\uE00D', Sz.large, 0, math.max(0, math.min(axis - 4, Sheet.h - 9)));
    f.text['scrolled'] = 'left';
  }
  if (truncate && width + x > Sheet.w) {
    f.sheet.clear(Sheet.w - 6, 0, 6, Sheet.h);
    f.sheet.text('\uE00C', Sz.large, Sheet.w - 5, axis - 4);
    f.text['truncated'] = 'right';
  }
  if (ed == null || spot == null) return;
  final cx = spot.x + x, cy = axis + spot.axis - spot.sz.axis, ch = spot.sz.h;
  void dot(int i, int j) {
    if (i >= 0 && j >= 0 && i < Sheet.w && j < Sheet.h) f.cursor.add((i, j));
  }

  var shape = 'bar';
  if (ed.wrap) {
    shape = 'wrap';
    for (var j = 0; j < ch; j++) {
      final n = math.min(j, ch - 1 - j) + 1;
      for (var i = 0; i < math.min(n, 5); i++) {
        dot(cx + i, cy + j);
      }
    }
  } else if (ed.free <= 10) {
    shape = 'block';
    for (var j = 0; j < ch; j++) {
      for (var i = 0; i < 5; i++) {
        dot(cx + i, cy + j);
      }
    }
  } else if (ed.overwrite && !ed.math) {
    shape = 'under';
    for (var i = 0; i < 5; i++) {
      dot(cx + i, cy + ch);
      dot(cx + i, cy + ch - 1);
    }
  } else {
    for (var j = 0; j < ch; j++) {
      dot(cx, cy + j);
      if (size != Sz.medium) dot(cx + 1, cy + j);
    }
  }
  f.text['cursor'] = '$shape ${Editor.pathOf(ed.row, ed.pos).join('.')}';
}

bool _isHeavy(Ast a) => a.any((k) =>
    k.op == 'fn' && const {'int(', 'diff(', 'sum('}.contains(k.str));

/// The expression/result screen shared by most modes.
class CalcScreen extends Screen {
  CalcScreen(super.d) : ed = Editor(math: d.mathIn);

  final Editor ed;
  ResultView? res;

  /// Expression shown above a result (with a store suffix if any).
  Seq shown = Seq();
  Seq? last;
  int browse = -1;
  int scroll = 0;
  bool _wide = false;

  List<Statement> stmts = [];
  int stmt = 0;
  bool calcActive = false;
  String? _storeTo;
  bool _decimal = false;

  bool get showing => res != null;
  bool get pendingStatements => showing && stmt + 1 < stmts.length;

  @override
  bool get accepts => true;

  void reset() {
    ed.clear();
    res = null;
    stmts = [];
    stmt = 0;
    calcActive = false;
    browse = -1;
    scroll = 0;
  }

  @override
  void type(Typed t) {
    if (showing) {
      final cont = t.takesAns && !(t.id == 'frac' && d.mathIn);
      _leaveResult();
      ed.load(cont ? Seq.ids(['Ans']) : Seq());
    }
    if (t.tpl != null) {
      ed.template(t.tpl!);
    } else {
      ed.insert(t.id!);
    }
  }

  void _leaveResult() {
    res = null;
    stmts = [];
    calcActive = false;
    browse = -1;
    scroll = 0;
    ed.overwrite = ed.overwrite && !ed.math;
  }

  void _edit(Seq s, bool atStart) {
    _leaveResult();
    ed.load(s.copy(), atStart: atStart);
  }

  void recall(String v) {
    if (d.mode == Mode.table || (!showing && !ed.isEmpty)) {
      type(Typed.tok(v));
      return;
    }
    if (showing) _leaveResult();
    ed.load(Seq.ids([v]));
    execute();
  }

  @override
  void key(Key k, Layer l) {
    if (d.mode == Mode.base && l == Layer.none) {
      final r = const {Key.sq: 10, Key.pow: 16, Key.log: 2, Key.ln: 8}[k];
      if (r != null) {
        _setRadix(r);
        return;
      }
    }
    switch (k) {
      case Key.ac:
        reset();
        return;
      case Key.del:
        if (l == Layer.shift) {
          if (!showing) ed.toggleInsert();
        } else if (!showing) {
          ed.delete();
        }
        return;
      case Key.eq:
        _equals(l == Layer.shift);
        return;
      case Key.left || Key.right || Key.up || Key.down:
        _arrow(k);
        return;
      case Key.calc when l != Layer.alpha:
        if (l == Layer.shift) {
          if (d.mode == Mode.comp) _solve();
        } else if (d.mode == Mode.comp || d.mode == Mode.cmplx) {
          _calc();
        }
        return;
      case Key.mplus when l != Layer.alpha:
        if (d.mode != Mode.table) {
          execute(store: l == Layer.shift ? 'M−' : 'M+');
        }
        return;
      case Key.sd when l != Layer.alpha:
        if (l == Layer.shift) {
          res?.toggleMixed(d);
        } else {
          res?.toggleSD(d);
        }
        scroll = 0;
        return;
      case Key.eng when l == Layer.shift || d.mode != Mode.cmplx:
        res?.engineer(d, l == Layer.shift ? 1 : -1);
        return;
      case Key.dms when l != Layer.alpha && d.mode != Mode.base:
        if (showing) {
          res!.toggleSexa(d);
        } else if (l == Layer.none) {
          type(const Typed.tok('dms'));
        }
        return;
      default:
    }
    final t = typedFor(k, l, d.mode, math: d.mathIn, radix: _keyRadix());
    if (t != null) type(t);
  }

  void _setRadix(int r) {
    final x = res?.v;
    if (r == 2 && x is Num) {
      final v = x.v.toInt();
      if (v < -32768 || v > 32767) {
        d.env.radix = r;
        d.screen = ErrorScreen(d, this, CalcErr.math, null);
        return;
      }
    }
    d.env.radix = r;
  }

  void _arrow(Key k) {
    if (showing) {
      if (k == Key.left || k == Key.right) {
        if (_wide) {
          scroll = math.max(0, scroll + (k == Key.right ? 6 : -6));
          return;
        }
        final s = browse >= 0 && browse < d.history.length
            ? d.history[browse].expr
            : last ?? shown;
        _edit(s, k == Key.right);
        return;
      }
      if (d.history.isEmpty) return;
      final cur = browse < 0 ? d.history.length - 1 : browse;
      final n = cur + (k == Key.up ? -1 : 1);
      if (n >= 0 && n < d.history.length) _browse(n);
      return;
    }
    if (ed.isEmpty) {
      if (k == Key.up && d.history.isNotEmpty) {
        _browse(d.history.length - 1);
      } else if ((k == Key.left || k == Key.right) && last != null) {
        ed.load(last!.copy(), atStart: k == Key.right);
      }
      return;
    }
    switch (k) {
      case Key.left:
        ed.left();
      case Key.right:
        ed.right();
      case Key.up:
        ed.vertical(-1);
      default:
        ed.vertical(1);
    }
  }

  void _browse(int i) {
    final h = d.history[i];
    stmts = [];
    stmt = 0;
    calcActive = false;
    browse = i;
    scroll = 0;
    res = h.result;
    shown = h.shownExpr;
  }

  void _fail(CalcErr e, [List<int>? path]) =>
      d.screen = ErrorScreen(d, this, e, path);

  List<Statement>? _parse(Seq s, {bool strict = false}) {
    try {
      return Parser(s,
              base: d.mode == Mode.base ? d.env.radix : 0, strictClose: strict)
          .statements();
    } on CalcError catch (e) {
      final l = e.loc;
      _fail(e.kind, l is Loc ? Editor.pathOf(l.row, l.pos) : null);
      return null;
    }
  }

  void _equals(bool decimal) {
    if (d.mode == Mode.table) {
      _table();
      return;
    }
    if (pendingStatements) {
      stmt++;
      _runStatement();
      return;
    }
    if (calcActive) {
      _calc();
      return;
    }
    execute(decimal: decimal);
  }

  /// Evaluates the input; [store] is a variable name, 'M+' or 'M−'.
  void execute({String? store, bool decimal = false}) {
    if (showing) {
      if (store != null) {
        _leaveResult();
        ed.load(Seq.ids(['Ans']));
      } else {
        // Repeat the calculation that is on the screen.
        final s = browse >= 0 && browse < d.history.length
            ? d.history[browse].expr
            : last ?? shown;
        _leaveResult();
        ed.load(s.copy());
      }
    }
    if (ed.isEmpty) {
      if (store == null) return;
      ed.load(Seq.ids(['Ans']));
    }
    final p = _parse(ed.root);
    if (p == null) return;
    for (final s in p) {
      if (s.lhs != null || s.solveVar != null ||
          (s.fmt != null && d.mode != Mode.cmplx)) {
        _fail(CalcErr.syntax, Editor.pathOf(s.expr.row, s.expr.end));
        return;
      }
    }
    _start(p, store: store, decimal: decimal);
  }

  void _start(List<Statement> p, {String? store, bool decimal = false}) {
    stmts = p;
    stmt = 0;
    _storeTo = store;
    _decimal = decimal;
    last = ed.root.copy();
    _runStatement();
  }

  /// Letter keys enter hex digits in HEX and behind an h prefix.
  int _keyRadix() {
    final n = ed.row.nodes;
    for (var i = ed.pos - 1; i >= 0; i--) {
      final e = n[i];
      if (e is! Sym) break;
      if (e.id == 'bh') return 16;
      if (!RegExp(r'^(\d|h[A-F])$').hasMatch(e.id)) break;
    }
    return d.env.radix;
  }

  static Job<Outcome> _job(Statement s) => (env) => Evaluator(env).run(s);

  void _runStatement() {
    final s = stmts[stmt];
    d.run<Outcome>(_job(s), _isHeavy(s.expr), this, _finish);
  }

  void _finish(Outcome o) {
    final v = o.value;
    if (v is Mat || v is Vct) {
      final name = v is Mat ? 'MatAns' : 'VctAns';
      if (_storeTo != null) {
        _fail(CalcErr.syntax);
        return;
      }
      if (v is Mat) d.env.mats[name] = v;
      if (v is Vct) d.env.vcts[name] = v;
      reset();
      d.screen = MatrixGrid(d, name);
      return;
    }
    d.env.ans = v;
    final lastOne = stmt + 1 >= stmts.length;
    shown = ed.root.copy();
    if (lastOne && _storeTo != null) {
      final to = _storeTo!;
      if (to == 'M+' || to == 'M−') {
        final m = Cx.of(d.env.vars['M']!), x = Cx.of(v);
        try {
          d.env.vars['M'] = (to == 'M+' ? m + x : m - x).simple;
        } on CalcError catch (e) {
          _fail(e.kind);
          return;
        }
        shown.add(Sym(to));
      } else {
        d.env.vars[to] = v;
        shown.add(Sym('sto'));
        shown.add(Sym(to));
      }
      _storeTo = null;
    }
    res = ResultView.of(o, d, decimal: _decimal);
    browse = -1;
    scroll = 0;
    d.screen = this;
    if (lastOne) {
      d.pushHistory(HistoryEntry(ed.root.copy(), res!, shown));
    }
  }

  // --- CALC ---

  static void _collect(Ast a, List<String> out) {
    if (a.op == 'var' && !out.contains(a.str)) out.add(a.str!);
    for (final k in a.kids) {
      _collect(k, out);
    }
  }

  void _calc() {
    if (showing && !calcActive) {
      final s = browse >= 0 && browse < d.history.length ? d.history[browse].expr : last;
      if (s == null) return;
      _edit(s, false);
    }
    if (ed.isEmpty) {
      if (last == null) return;
      ed.load(last!.copy());
    }
    final p = _parse(ed.root);
    if (p == null) return;
    final vars = <String>[];
    for (final s in p) {
      if (s.solveVar != null || (s.lhs != null && s.lhs!.op != 'var')) {
        _fail(CalcErr.syntax, Editor.pathOf(s.expr.row, s.expr.end));
        return;
      }
      _collect(s.expr, vars);
    }
    last = ed.root.copy();
    res = null;
    void go() {
      d.screen = this;
      calcActive = true;
      _start(p);
    }

    if (vars.isEmpty) {
      go();
      return;
    }
    d.screen = PromptScreen(d, this, [
      for (final v in vars)
        Ask('${tokenLabel(v)}?', () => d.env.vars[v]!, (x) => d.env.vars[v] = x)
    ], go);
  }

  // --- SOLVE ---

  void _solve() {
    if (showing) {
      final s = browse >= 0 && browse < d.history.length ? d.history[browse].expr : last;
      if (s == null) return;
      _edit(s, false);
    }
    if (ed.isEmpty) {
      if (last == null) return;
      ed.load(last!.copy());
    }
    final p = _parse(ed.root, strict: true);
    if (p == null) return;
    const bad = {'int(', 'diff(', 'sum(', 'Pol(', 'Rec('};
    bool banned(Ast a) => a.any((k) => k.op == 'fn' && bad.contains(k.str));
    final s = p.first;
    if (p.length > 1 || s.fmt != null || banned(s.expr) ||
        (s.lhs != null && banned(s.lhs!))) {
      _fail(CalcErr.syntax, Editor.pathOf(s.expr.row, s.expr.end));
      return;
    }
    final vars = <String>[];
    if (s.lhs != null) _collect(s.lhs!, vars);
    _collect(s.expr, vars);
    final target = s.solveVar ?? 'X';
    if (!vars.contains(target)) {
      _fail(CalcErr.variable);
      return;
    }
    vars.remove(target);
    last = ed.root.copy();
    late void Function() ask;
    ask = () {
      Value guess = d.env.vars[target]!;
      d.screen = PromptScreen(d, this, [
        for (final v in vars)
          Ask('${tokenLabel(v)}?', () => d.env.vars[v]!, (x) => d.env.vars[v] = x),
        Ask('Solve for ${tokenLabel(target)}', () => guess, (x) {
          guess = x;
        }),
      ], () => _runSolve(s, target, Cx.of(guess).re, ask));
    };
    ask();
  }

  static Job<(Num, Num, bool)> _solveJob(Statement s, String v, Num g) =>
      (env) => Evaluator(env).solve(s, v, g);

  void _runSolve(Statement s, String v, Num guess, void Function() again) {
    d.run<(Num, Num, bool)>(_solveJob(s, v, guess), true, this, (r) {
      d.screen = SolveScreen(d, this, v, r.$1, r.$2, r.$3, again,
          () => _runSolve(s, v, r.$1, again));
    });
  }

  // --- TABLE ---

  static Job<List<(Num, Num?)>> _tableJob(Ast f, Num a, Num b, Num c) =>
      (env) => Evaluator(env).table(f, a, b, c);

  void _table() {
    if (ed.isEmpty) return;
    final p = _parse(ed.root);
    if (p == null) return;
    final s = p.first;
    if (p.length > 1 || s.lhs != null || s.solveVar != null || s.fmt != null) {
      _fail(CalcErr.syntax, Editor.pathOf(s.expr.row, s.expr.end));
      return;
    }
    const names = ['Start?', 'End?', 'Step?'];
    late PromptScreen ps;
    ps = PromptScreen(d, this, [
      for (var i = 0; i < 3; i++)
        Ask(names[i], () => d.tableRange[i], (x) => d.tableRange[i] = Cx.of(x).re)
    ], () {
      final r = d.tableRange;
      d.run<List<(Num, Num?)>>(_tableJob(s.expr, r[0], r[1], r[2]), true, ps,
          (t) => d.screen = TableGrid(d, t));
    });
    d.screen = ps;
  }

  // --- errors and drawing ---

  @override
  void gotoError(List<int>? path) {
    res = null;
    stmts = [];
    if (path != null) ed.goto(path);
  }

  @override
  void cancelError() => reset();

  @override
  void draw(Frame f) {
    final base = d.mode == Mode.base;
    if (!showing) {
      drawExpression(f, ed.root, ed: ed, prefix: d.mode == Mode.table ? 'f(X)=' : '',
          height: d.mathIn ? Sheet.h : 11);
      if (d.history.isNotEmpty) f.ind.add('▲');
      if (!d.mathIn) {
        if (base) {
          ResultView(Num.zero, base: true).draw(f, d);
        } else {
          f.sheet.textRight('0', Sz.large, 95, 22);
          f.text['result'] = '0';
        }
      }
    } else {
      drawExpression(f, shown, truncate: true);
      _wide = res!.draw(f, d, scroll: scroll);
      if (pendingStatements) f.ind.add('Disp');
      final n = d.history.length;
      if (browse < 0) {
        if (n > 0) f.ind.add('▲');
      } else {
        if (browse > 0) f.ind.add('▲');
        if (browse < n - 1) f.ind.add('▼');
      }
    }
    if (base) {
      final t = const {10: 'Dec', 16: 'Hex', 2: 'Bin', 8: 'Oct'}[d.env.radix]!;
      f.sheet.clear(0, 11, Sheet.w, 10);
      f.sheet.textRight(t, Sz.large, 95, 12);
      f.text['base'] = t;
    }
  }
}

/// One question of a value prompt.
class Ask {
  Ask(this.label, this.get, this.set);
  final String label;
  final Value Function() get;
  final void Function(Value) set;
}

/// "A?" style prompts for CALC, SOLVE and TABLE. Input is always linear.
class PromptScreen extends Screen {
  PromptScreen(super.d, this.back, this.asks, this.done);
  final CalcScreen back;
  final List<Ask> asks;
  final void Function() done;
  int i = 0;
  final Editor ed = Editor();

  @override
  bool get accepts => true;

  @override
  void type(Typed t) {
    if (t.tpl != null) return;
    if (ed.isEmpty && t.takesAns) ed.insert('Ans');
    ed.insert(t.id!);
  }

  @override
  void key(Key k, Layer l) {
    switch (k) {
      case Key.ac:
        if (!ed.isEmpty) {
          ed.clear();
        } else {
          d.screen = back;
          if (d.mode == Mode.table) return;
          back.reset();
        }
        return;
      case Key.del:
        l == Layer.shift ? ed.toggleInsert() : ed.delete();
        return;
      case Key.left:
        ed.left();
        return;
      case Key.right:
        ed.right();
        return;
      case Key.up || Key.down:
        ed.vertical(k == Key.up ? -1 : 1);
        return;
      case Key.eq:
        _enter();
        return;
      default:
    }
    final t = typedFor(k, l, d.mode, math: false, cell: true);
    if (t != null) type(t);
  }

  void _enter() {
    if (!ed.isEmpty) {
      final v = evaluateCell(d, this, ed.root, complex: d.mode == Mode.cmplx);
      if (v == null) return;
      asks[i].set(v);
      ed.clear();
    }
    if (i + 1 < asks.length) {
      i++;
    } else {
      i = 0;
      done();
    }
  }

  @override
  void gotoError(List<int>? path) {
    if (path != null && !ed.isEmpty) ed.goto(path);
  }

  @override
  void cancelError() => ed.clear();

  @override
  void draw(Frame f) {
    f.sheet.text(asks[i].label, Sz.large, 0, 1);
    if (d.history.isNotEmpty) f.ind.add('▲');
    if (ed.isEmpty) {
      final r = ResultView(asks[i].get())..form = Form.decimal;
      final rows = r.rows(d);
      if (rows.length == 1) {
        r.draw(f, d);
      } else {
        r.draw(f, d);
      }
    } else {
      drawExpression(f, ed.root, ed: ed, y: 22);
    }
    f.text['prompt'] = asks[i].label;
  }
}

/// Evaluates one typed value; shows the error screen and returns null if bad.
Value? evaluateCell(Device d, Screen origin, Seq s, {bool complex = false}) {
  Value? out;
  d.run<Value>(_cellJob(s, d.mode == Mode.base ? d.env.radix : 0, complex), false,
      origin, (v) => out = v);
  return out;
}

Job<Value> _cellJob(Seq s, int base, bool complex) => (env) {
      final p = Parser(s, base: base).statements();
      final st = p.first;
      if (p.length > 1 || st.lhs != null || st.solveVar != null || st.fmt != null) {
        throw CalcError(CalcErr.syntax, Loc(st.expr.row, st.expr.end));
      }
      final e = Evaluator(env);
      return complex ? e.eval(st.expr) : e.real(st.expr);
    };

class SolveScreen extends Screen {
  SolveScreen(super.d, this.back, this.v, this.x, this.lr, this.ok, this.again, this.more);
  final CalcScreen back;
  final String v;
  final Num x, lr;
  final bool ok;
  final void Function() again, more;

  @override
  void key(Key k, Layer l) {
    if (k == Key.eq) {
      ok ? again() : more();
    } else if (k == Key.ac) {
      d.screen = back;
      back.reset();
    } else if (ok && (k == Key.left || k == Key.right)) {
      d.screen = back;
      back._edit(back.last!, k == Key.right);
    }
  }

  @override
  void draw(Frame f) {
    if (ok) {
      drawExpression(f, back.ed.root, truncate: true, y: 0);
    } else {
      f.sheet.text('Continue:[=]', Sz.large, 0, 1);
      f.text['prompt'] = 'Continue:[=]';
    }
    final o = d.opts();
    void row(String label, Num n, int axis, String tag) {
      f.sheet.clear(0, axis - 4, Sheet.w, 9);
      f.sheet.text(label, Sz.large, 0, axis - 4);
      final s = decimalSeq(n.v, o);
      final b = layoutSeq(s, Sz.large);
      f.sheet.clear(Sheet.w - b.w, axis - 4, b.w, 9);
      b.paint(Pen(f.sheet), Sheet.w - b.w, axis);
      f.text[tag] = '$label${seqText(s)}';
    }

    row('${tokenLabel(v)}=', x, 16, 'solution');
    row('L−R=', lr, 26, 'residual');
    if (d.history.isNotEmpty) f.ind.add('▲');
  }
}
