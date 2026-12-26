part of 'device.dart';

/// Text of at most six characters for an editor cell.
String cellText(Num n, Device d) {
  final o = d.opts(math: false);
  if (n.k == K.fraction) {
    final r = displayRat(n);
    if (r != null && !r.isInt) {
      final t = seqText(ratSeq(r, o));
      if (t.length <= 6) return t;
    }
  }
  final (full, e) = decimalParts(n.v, FmtOpts(digits: 2, comma: d.comma));
  if (e == null && full.length <= 6) return full;
  for (var k = 6; k > 0; k--) {
    final v = n.v.round(k);
    final (t, x) = decimalParts(v, FmtOpts(digits: 2, comma: d.comma));
    if (x == null && t.length <= 6 && v.e >= -3) return t;
    final (m, y) = decimalParts(v, FmtOpts(fmt: DispFmt.sci, digits: k));
    final s = '${m.contains('.') ? m.replaceFirst(RegExp(r'\.?0+$'), '') : m}E$y';
    if ((n.v.e >= 6 || n.v.e < -3) && s.length <= 6) return s;
  }
  return n.isNeg ? '-0' : '0';
}

/// Common behaviour of the statistics, coefficient, matrix, vector and
/// table editors: a cell cursor plus a linear entry line.
abstract class GridScreen extends Screen {
  GridScreen(super.d);
  int r = 0, c = 0;
  final Editor ed = Editor();

  int get rows;
  int get cols;
  int get lastRow => rows - 1;
  bool get readOnly => false;
  Num? cell(int i, int j);
  void set(int i, int j, Num v);
  void advance();
  void leave();
  void enterEmpty() => advance();

  @override
  bool get accepts => !readOnly;

  @override
  void type(Typed t) {
    if (readOnly || t.tpl != null) return;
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
          leave();
        }
        return;
      case Key.del:
        if (ed.isEmpty) {
          if (l == Layer.none) deleteCell();
        } else {
          l == Layer.shift ? ed.toggleInsert() : ed.delete();
        }
        return;
      case Key.eq:
        if (readOnly) return;
        if (ed.isEmpty) {
          enterEmpty();
          return;
        }
        final v = evaluateCell(d, this, ed.root);
        if (v == null) return;
        set(r, c, v as Num);
        ed.clear();
        advance();
        return;
      case Key.left || Key.right || Key.up || Key.down:
        if (!ed.isEmpty) {
          switch (k) {
            case Key.left:
              ed.left();
            case Key.right:
              ed.right();
            default:
              ed.vertical(k == Key.up ? -1 : 1);
          }
        } else {
          move(k);
        }
        return;
      default:
    }
    if (readOnly) return;
    final t = typedFor(k, l, d.mode, math: false, cell: true);
    if (t != null) type(t);
  }

  void deleteCell() {}

  void move(Key k) {
    switch (k) {
      case Key.left:
        if (c > 0) c--;
      case Key.right:
        if (c < cols - 1) c++;
      case Key.up:
        if (r > 0) r--;
      default:
        if (r < lastRow) r++;
    }
  }

  @override
  void gotoError(List<int>? path) {
    if (path != null && !ed.isEmpty) ed.goto(path);
  }

  @override
  void cancelError() => ed.clear();

  // --- drawing helpers; geometry measured from guide pages E-23 to E-35 ---

  static const int x0 = 11, colW = 28, cellW = 24;
  int firstCol() => c < 3 ? 0 : c - 2;
  int topRow() => r < 3 ? 0 : r - 2;

  void drawCells(Frame f, {required int x, required int y, int shownRows = 3}) {
    final c0 = firstCol(), r0 = topRow();
    final out = StringBuffer();
    for (var i = r0; i < math.min(rows, r0 + shownRows); i++) {
      for (var j = c0; j < math.min(cols, c0 + 3); j++) {
        final v = cell(i, j);
        final cx = x + (j - c0) * colW, cy = y + (i - r0) * 6;
        final t = v == null ? blankText(i, j) : cellText(v, d);
        if (t.isNotEmpty) f.sheet.textRight(t, Sz.tiny, cx + cellW, cy);
        if (i == r && j == c) f.sheet.invert(cx, cy - 1, cellW + 1, 6);
        out.write('$t${j == math.min(cols, c0 + 3) - 1 ? '\n' : ' '}');
      }
    }
    f.cell = (r, c);
    f.text['cells'] = out.toString().trimRight();
    if (r0 > 0) f.ind.add('▲');
    if (r0 + shownRows < rows) f.ind.add('▼');
  }

  String blankText(int i, int j) => '';

  void drawEntry(Frame f) {
    if (!ed.isEmpty) {
      drawExpression(f, ed.root, ed: ed, size: Sz.medium, y: 25);
      return;
    }
    final v = cell(r, c);
    if (v == null) {
      final t = blankText(r, c);
      if (t.isNotEmpty) f.sheet.textRight(t, Sz.medium, 95, 25);
      f.text['value'] = t;
      return;
    }
    final o = d.opts(math: false);
    final q = v.k == K.fraction ? displayRat(v) : null;
    final s = q != null ? ratSeq(q, o) : decimalSeq(v.v, o);
    final b = layoutSeq(s, Sz.medium);
    b.paint(Pen(f.sheet), Sheet.w - b.w, 28);
    f.text['value'] = seqText(s);
  }

  void header(Frame f, List<String> h) {
    final c0 = firstCol();
    final out = <String>[];
    for (var j = c0; j < math.min(cols, c0 + 3); j++) {
      final t = h[j];
      f.sheet.text(t, Sz.tiny, x0 + (j - c0) * colW + (cellW - t.length * 4) ~/ 2, 1);
      out.add(t);
    }
    f.text['header'] = out.join(' ');
  }

  void rowNumbers(Frame f) {
    final r0 = topRow();
    for (var i = r0; i < math.min(rows, r0 + 3); i++) {
      f.sheet.textRight('${i + 1}', Sz.tiny, 8, 7 + (i - r0) * 6);
    }
  }

  void rules(Frame f, int n) {
    for (var j = 0; j <= n; j++) {
      f.sheet.rect(9 + j * colW, 0, 1, 24);
    }
  }

  void brackets(Frame f, int y, int n, int colsShown) {
    final h = n * 6;
    final top = y - .5, bot = y + h - 1.5, x = 9.5 + colsShown * colW;
    f.sheet.stroke([11, top, 9.5, top, 9.5, bot, 11, bot]);
    f.sheet.stroke([x - 1.5, top, x, top, x, bot, x - 1.5, bot]);
  }
}

class StatGrid extends GridScreen {
  StatGrid(super.d);
  List<StatRow> get data => d.env.stat.rows;
  bool get paired => !d.env.stat.single;
  int get limit => switch (cols) { 1 => 80, 2 => 40, _ => 26 };

  @override
  int get cols => 1 + (paired ? 1 : 0) + (d.freq ? 1 : 0);
  @override
  int get rows => math.max(3, math.min(limit, data.length + 1));
  @override
  int get lastRow => math.min(limit - 1, data.length);

  int _kind(int j) => j == 0 ? 0 : (paired && j == 1 ? 1 : 2);

  @override
  Num? cell(int i, int j) {
    if (i >= data.length) return null;
    final x = data[i];
    return switch (_kind(j)) { 0 => x.x, 1 => x.y, _ => x.f };
  }

  @override
  void set(int i, int j, Num v) {
    if (i >= data.length) data.add(StatRow(Num.zero, Num.zero, Num.one));
    final x = data[i];
    switch (_kind(j)) {
      case 0:
        x.x = v;
      case 1:
        x.y = v;
      default:
        if (v.isNeg) {
          d.screen = ErrorScreen(d, this, CalcErr.argument, null);
          return;
        }
        x.f = v;
    }
  }

  @override
  void advance() {
    if (r < lastRow) r++;
  }

  @override
  void move(Key k) {
    // Moving down from the empty line returns to the first line.
    if (k == Key.down && r == lastRow) {
      r = 0;
      return;
    }
    super.move(k);
  }

  @override
  void deleteCell() {
    if (r < data.length) data.removeAt(r);
  }

  void insertLine() {
    if (data.length < limit && r <= data.length) {
      data.insert(r, StatRow(Num.zero, Num.zero, Num.one));
    }
  }

  void clearAll() {
    data.clear();
    r = c = 0;
  }

  @override
  void leave() {
    d.calc.reset();
    d.screen = d.calc;
  }

  @override
  void draw(Frame f) {
    header(f, ['X', if (paired) 'Y', if (d.freq) 'FREQ']);
    rules(f, cols);
    if (cols == 1) f.sheet.rect(9 + GridScreen.colW, 0, 1, 24);
    rowNumbers(f);
    drawCells(f, x: GridScreen.x0, y: 7);
    drawEntry(f);
  }
}

/// Coefficients of the equation chosen in EQN mode.
class EqnGrid extends GridScreen {
  EqnGrid(super.d) {
    if (d.eqnCoef.length != rows * cols) {
      d.eqnCoef = List.filled(rows * cols, Num.zero, growable: true);
    }
  }
  int get kind => d.eqnType;

  @override
  int get rows => kind == 1 ? 2 : kind == 2 ? 3 : 1;
  @override
  int get cols => kind == 1 || kind == 3 ? 3 : 4;
  @override
  Num? cell(int i, int j) => d.eqnCoef[i * cols + j];
  @override
  void set(int i, int j, Num v) => d.eqnCoef[i * cols + j] = v;

  @override
  void advance() {
    if (c < cols - 1) {
      c++;
    } else if (r < rows - 1) {
      r++;
      c = 0;
    }
  }

  @override
  void leave() {
    d.eqnCoef.fillRange(0, d.eqnCoef.length, Num.zero);
    r = c = 0;
  }

  static Job<List<Value>> _job(int type, List<Num> k) => (env) => switch (type) {
        1 => solveLinear(2, k),
        2 => solveLinear(3, k),
        3 => solveQuadratic(k[0], k[1], k[2]),
        _ => solveCubic(k[0], k[1], k[2], k[3]),
      };

  @override
  void enterEmpty() {
    d.run<List<Value>>(_job(kind, List.of(d.eqnCoef)), false, this,
        (s) => d.screen = EqnSolution(d, this, s));
  }

  @override
  void draw(Frame f) {
    header(f, const ['a', 'b', 'c', 'd']);
    if (rows > 1) rowNumbers(f);
    brackets(f, 7, rows, 3);
    drawCells(f, x: GridScreen.x0, y: 7);
    drawEntry(f);
  }
}

class EqnSolution extends Screen {
  EqnSolution(super.d, this.grid, List<Value> s) {
    for (final v in s) {
      views.add(ResultView(v, equation: true)..initial(d, false));
    }
  }
  final EqnGrid grid;
  final List<ResultView> views = [];
  int i = 0, scroll = 0;
  bool _wide = false;

  String get label {
    if (grid.kind <= 2) return '${'XYZ'[i]}=';
    if (views.length == 1) return 'X=';
    return 'X${'₁₂₃'[i]}=';
  }

  @override
  void key(Key k, Layer l) {
    switch (k) {
      case Key.ac:
        d.screen = grid;
      case Key.eq:
        if (i + 1 < views.length) {
          i++;
          scroll = 0;
        } else {
          d.screen = grid;
        }
      case Key.down:
        if (i + 1 < views.length) i++;
        scroll = 0;
      case Key.up:
        if (i > 0) i--;
        scroll = 0;
      case Key.left || Key.right:
        if (_wide) scroll = math.max(0, scroll + (k == Key.right ? 6 : -6));
      case Key.sd when l == Layer.none:
        views[i].toggleSD(d);
        scroll = 0;
      case Key.sd when l == Layer.shift:
        views[i].toggleMixed(d);
      case Key.dms when l != Layer.alpha:
        views[i].toggleSexa(d);
      default:
    }
  }

  @override
  void draw(Frame f) {
    f.sheet.text(label, Sz.large, 0, 1);
    f.text['label'] = label;
    _wide = views[i].draw(f, d, scroll: scroll);
    if (i > 0) f.ind.add('▲');
    if (i + 1 < views.length) f.ind.add('▼');
  }
}

/// Editor for MatA-C / VctA-C and viewer for MatAns / VctAns.
class MatrixGrid extends GridScreen {
  MatrixGrid(super.d, this.name);
  final String name;
  bool get isMat => name.startsWith('Mat');
  List<Num> get _a => isMat ? d.env.mats[name]!.a : d.env.vcts[name]!.a;

  @override
  bool get readOnly => name.endsWith('Ans');
  @override
  int get rows => isMat ? d.env.mats[name]!.r : 1;
  @override
  int get cols => isMat ? d.env.mats[name]!.c : d.env.vcts[name]!.n;
  @override
  Num? cell(int i, int j) => _a[i * cols + j];
  @override
  void set(int i, int j, Num v) => _a[i * cols + j] = v;

  @override
  void advance() {
    if (c < cols - 1) {
      c++;
    } else if (r < rows - 1) {
      r++;
      c = 0;
    }
  }

  @override
  void leave() {
    d.calc.reset();
    d.screen = d.calc;
  }

  void copyTo(String v) {
    final to = '${name.substring(0, 3)}$v';
    if (isMat && d.env.mats.containsKey(to)) {
      final m = d.env.mats[name]!;
      d.env.mats[to] = Mat(m.r, m.c, List.of(m.a));
    } else if (!isMat && d.env.vcts.containsKey(to)) {
      d.env.vcts[to] = Vct(List.of(d.env.vcts[name]!.a));
    } else {
      return;
    }
    d.screen = MatrixGrid(d, to);
  }

  @override
  void key(Key k, Layer l) {
    if (readOnly) {
      final t = typedFor(k, l, d.mode, math: false);
      const ops = {'+', '-', '*', '/', 'sq', 'cu', 'inv'};
      if (t?.id != null && ops.contains(t!.id) &&
          (isMat || !const {'sq', 'cu', 'inv'}.contains(t.id))) {
        d.calc.reset();
        d.calc.ed.load(Seq.ids([name]));
        d.calc.ed.insert(t.id!);
        d.screen = d.calc;
        return;
      }
    }
    super.key(k, l);
  }

  @override
  void draw(Frame f) {
    final t = name.substring(3);
    f.sheet.text(t, Sz.tiny, 1, 1);
    f.text['title'] = t;
    brackets(f, 7, rows, cols);
    drawCells(f, x: GridScreen.x0, y: 7);
    drawEntry(f);
  }
}

class TableGrid extends GridScreen {
  TableGrid(super.d, this.data);
  final List<(Num, Num?)> data;
  @override
  bool get readOnly => true;
  @override
  int get rows => data.length;
  @override
  int get cols => 2;
  @override
  Num? cell(int i, int j) {
    // Tables show decimals even for fractional results (guide E-33).
    final v = j == 0 ? data[i].$1 : data[i].$2;
    return v == null ? null : Num.dec(v.v);
  }
  @override
  String blankText(int i, int j) => 'ERROR';
  @override
  void set(int i, int j, Num v) {}
  @override
  void advance() {}
  @override
  void leave() => d.screen = d.calc;

  @override
  void draw(Frame f) {
    header(f, const ['X', 'F(X)']);
    rules(f, 2);
    rowNumbers(f);
    drawCells(f, x: GridScreen.x0, y: 7);
    drawEntry(f);
  }
}
