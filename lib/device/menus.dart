part of 'device.dart';

class MenuPage {
  MenuPage(this.lines, this.act);
  final List<String> lines;
  final Map<int, void Function()> act;
}

typedef Item = (String, void Function());

/// A numbered menu drawn inside the LCD.
class Menu extends Screen {
  Menu(super.d, this.under, this.pages, {this.onCancel, this.sticky = false});
  final Screen under;
  final List<MenuPage> pages;
  final void Function()? onCancel;

  /// AC does not close the menu because nothing lies beneath it.
  final bool sticky;
  int page = 0;

  /// The non-menu screen below a chain of nested menus.
  Screen get root {
    final u = under;
    return u is Menu ? u.root : u;
  }

  @override
  void key(Key k, Layer l) {
    switch (k) {
      case Key.ac:
        if (sticky) return;
        if (onCancel != null) {
          onCancel!();
        } else {
          d.screen = root;
        }
      case Key.up:
        if (page > 0) page--;
      case Key.down:
        if (page + 1 < pages.length) page++;
      default:
        final n = digitOf(k);
        if (n == null || l != Layer.none) return;
        final a = pages[page].act[n];
        if (a != null) a();
    }
  }

  @override
  void draw(Frame f) {
    final p = pages[page];
    for (var i = 0; i < p.lines.length; i++) {
      f.sheet.text(p.lines[i], Sz.medium, 0, 1 + 8 * i);
    }
    if (page > 0) f.ind.add('▲');
    if (page + 1 < pages.length) f.ind.add('▼');
    f.text['lines'] = plainText(p.lines.map((s) => s.trimRight()).join('\n'));
  }
}

/// Lays numbered items out in [cols] columns of eight characters.
MenuPage _page(List<Item> items, {String? head, int cols = 2}) {
  final lines = [?head];
  for (var i = 0; i < items.length; i += cols) {
    final b = StringBuffer();
    for (var j = i; j < math.min(i + cols, items.length); j++) {
      final t = '${j + 1}:${items[j].$1}';
      b.write(j < i + cols - 1 ? t.padRight(8) : t);
    }
    lines.add(b.toString());
  }
  return MenuPage(lines, {
    for (var i = 0; i < items.length; i++) i + 1: items[i].$2,
  });
}

void Function() _to(Device d, Screen under, void Function() f) => () {
      d.screen = under;
      f();
    };

Item _tok(Device d, Screen under, String label, String id) =>
    (label, _to(d, under, () => _insertInto(d, under, id)));

/// Inserts a token chosen in a menu into the screen below it.
void _insertInto(Device d, Screen s, String id) {
  final target = s.accepts ? s : d.calc;
  d.screen = target;
  target.type(d.mathIn && target == d.calc && id == 'Abs('
      ? const Typed.tem(T.abs)
      : Typed.tok(id));
}

Menu modeMenu(Device d, Screen under) {
  Item m(String t, Mode x) => (t, () => d.setMode(x));
  return Menu(d, under, [
    _page([
      m('COMP', Mode.comp), m('CMPLX', Mode.cmplx), //
      m('STAT', Mode.stat), m('BASE-N', Mode.base),
      m('EQN', Mode.eqn), m('MATRIX', Mode.matrix),
      m('TABLE', Mode.table), m('VECTOR', Mode.vector),
    ])
  ], sticky: under == d.calc && d.mode == Mode.eqn);
}

Menu setupMenu(Device d, Screen under) {
  // Screens that depend on the display format are rebuilt afterwards.
  void back() => d.screen = under;
  void display(bool natural, [bool? mathO]) {
    d.setDisplay(natural: natural, mathO: mathO);
    d.screen = under is CalcScreen || under is PromptScreen || under is SolveScreen ||
            under is ErrorScreen || under is EqnSolution || under is TableGrid
        ? (d.mode == Mode.eqn ? EqnGrid(d) : d.calc)
        : under;
  }

  Item angle(String t, Angle a) => (t, () {
        d.env.angle = a;
        back();
      });
  Menu sub(MenuPage p) => Menu(d, under, [p]);
  void ask(String head, DispFmt fmt, int lo, int hi) => d.screen = sub(MenuPage([
        head
      ], {
        for (var i = lo; i <= hi; i++)
          i: () {
            d.env.fmt = fmt;
            d.env.digits = i;
            back();
          }
      }));

  return Menu(d, under, [
    _page([
      ('MthIO', () => d.screen = sub(_page([
            ('MathO', () => display(true, true)),
            ('LineO', () => display(true, false)),
          ]))),
      ('LineIO', () => display(false)),
      angle('Deg', Angle.deg),
      angle('Rad', Angle.rad),
      angle('Gra', Angle.gra),
      ('Fix', () => ask('Fix 0~9?', DispFmt.fix, 0, 9)),
      ('Sci', () => ask('Sci 0~9?', DispFmt.sci, 0, 9)),
      ('Norm', () => ask('Norm 1~2?', DispFmt.norm, 1, 2)),
    ]),
    _page([
      ('ab/c', () {
        d.mixed = true;
        back();
      }),
      ('d/c', () {
        d.mixed = false;
        back();
      }),
      ('CMPLX', () => d.screen = sub(_page([
            ('a+b\uE003', () {
              d.polar = false;
              back();
            }),
            ('r∠θ', () {
              d.polar = true;
              back();
            }),
          ]))),
      ('STAT', () => d.screen = sub(_page([
            ('ON', () => _setFreq(d, under, true)),
            ('OFF', () => _setFreq(d, under, false)),
          ], head: 'Frequency?'))),
      ('Disp', () => d.screen = sub(_page([
            ('Dot', () {
              d.comma = false;
              back();
            }),
            ('Comma', () {
              d.comma = true;
              back();
            }),
          ]))),
      ('◀CONT▶', () => d.screen = ContrastScreen(d, under)),
    ]),
  ]);
}

void _setFreq(Device d, Screen under, bool on) {
  // Changing the statistical format deletes the data (guide E-23).
  if (d.freq != on) {
    d.freq = on;
    d.env.stat.rows.clear();
    if (under is StatGrid) {
      d.screen = StatGrid(d);
      return;
    }
  }
  d.screen = under;
}

class ContrastScreen extends Menu {
  ContrastScreen(Device d, Screen under) : super(d, under, [MenuPage(const [], const {})]);

  @override
  void key(Key k, Layer l) {
    if (k == Key.left && d.contrast > 0) d.contrast--;
    if (k == Key.right && d.contrast < 15) d.contrast++;
    if (k == Key.ac) d.screen = root;
  }

  @override
  void draw(Frame f) {
    f.sheet.text('CONTRAST', Sz.medium, 24, 1);
    f.sheet.text('LIGHT', Sz.medium, 0, 13);
    f.sheet.textRight('DARK', Sz.medium, 95, 13);
    f.sheet.text('[◀]', Sz.medium, 3, 23);
    f.sheet.textRight('[▶]', Sz.medium, 92, 23);
    f.text['lines'] = 'CONTRAST\nLIGHT DARK\n[◀] [▶]';
  }
}

Menu hypMenu(Device d, Screen u) => Menu(d, u, [
      _page([
        _tok(d, u, 'sinh', 'sinh('), _tok(d, u, 'cosh', 'cosh('), //
        _tok(d, u, 'tanh', 'tanh('), _tok(d, u, 'sinh\uE001', 'asinh('),
        _tok(d, u, 'cosh\uE001', 'acosh('), _tok(d, u, 'tanh\uE001', 'atanh('),
      ])
    ]);

Menu drgMenu(Device d, Screen u) => Menu(d, u, [
      _page([
        _tok(d, u, '°', 'deg'), _tok(d, u, 'ʳ', 'rad'), _tok(d, u, 'ᵍ', 'gra'), //
      ])
    ]);

Menu complexMenu(Device d, Screen u) => Menu(d, u, [
      _page([
        _tok(d, u, 'arg', 'arg('), _tok(d, u, 'Conjg', 'Conjg('), //
        _tok(d, u, '▸r∠θ', 'topol'), _tok(d, u, '▸a+b\uE003', 'torect'),
      ])
    ]);

Menu baseMenu(Device d, Screen u) => Menu(d, u, [
      _page([
        _tok(d, u, 'and', 'and'), _tok(d, u, 'or', 'or'), //
        _tok(d, u, 'xor', 'xor'), _tok(d, u, 'xnor', 'xnor'),
        _tok(d, u, 'Not', 'Not('), _tok(d, u, 'Neg', 'Neg('),
      ]),
      _page([
        _tok(d, u, 'd', 'bd'), _tok(d, u, 'h', 'bh'), //
        _tok(d, u, 'b', 'bb'), _tok(d, u, 'o', 'bo'),
      ]),
    ]);

// --- STAT ---

const List<String> _statTypes = [
  '1-VAR', 'A+BX', '_+CX²', 'ln X', '\uE002^X', 'A·B^X', 'A·X^B', '1/X', //
];

Menu statTypeMenu(Device d, Screen u) => Menu(d, u, [
      _page([
        for (var i = 0; i < 8; i++)
          (_statTypes[i], () {
            final s = d.env.stat;
            final was = s.single;
            s.type = i + 1;
            if (was != s.single) s.rows.clear();
            d.calc.reset();
            d.screen = StatGrid(d);
          })
      ])
    ]);

Menu statMenu(Device d, Screen u) {
  final inGrid = u is StatGrid;
  final s = d.env.stat;
  Item sub(String t, List<(String, String)> l) => (
        t,
        () => d.screen = Menu(d, u, [
              _page([for (final (a, b) in l) _tok(d, u, a, b)])
            ])
      );
  final Item type = ('Type', () => d.screen = statTypeMenu(d, u));
  final Item data = ('Data', () => d.screen = inGrid ? u : StatGrid(d));
  if (inGrid) {
    return Menu(d, u, [
      _page([
        type,
        data,
        ('Edit', () => d.screen = Menu(d, u, [
              _page([
                ('Ins', _to(d, u, u.insertLine)),
                ('Del-A', _to(d, u, u.clearAll)),
              ])
            ])),
      ])
    ]);
  }
  const x = '\uE014', y = '\uE015';
  if (s.single) {
    return Menu(d, u, [
      _page([
        type,
        data,
        sub('Sum', [('Σx²', 's:Sx2'), ('Σx', 's:Sx')]),
        sub('Var', [('n', 's:n'), ('\uE010', 's:mx'), ('σ$x', 's:ox'), ('s$x', 's:sx')]),
        sub('Distr', [('P(', 'P('), ('Q(', 'Q('), ('R(', 'R('), ('▸t', 'toT')]),
        sub('MinMax', [('minX', 's:minX'), ('maxX', 's:maxX')]),
      ])
    ]);
  }
  return Menu(d, u, [
    _page([
      type,
      data,
      sub('Sum', [
        ('Σx²', 's:Sx2'), ('Σx', 's:Sx'), ('Σy²', 's:Sy2'), ('Σy', 's:Sy'), //
        ('Σxy', 's:Sxy'), ('Σx³', 's:Sx3'), ('Σx²y', 's:Sx2y'), ('Σx⁴', 's:Sx4'),
      ]),
      sub('Var', [
        ('n', 's:n'), ('\uE010', 's:mx'), ('σ$x', 's:ox'), ('s$x', 's:sx'), //
        ('\uE011', 's:my'), ('σ$y', 's:oy'), ('s$y', 's:sy'),
      ]),
      s.type == 3
          ? sub('Reg', [
              ('A', 's:A'), ('B', 's:B'), ('C', 's:C'), //
              ('\uE012₁', 'xh1'), ('\uE012₂', 'xh2'), ('\uE013', 'yh'),
            ])
          : sub('Reg', [
              ('A', 's:A'), ('B', 's:B'), ('r', 's:r'), //
              ('\uE012', 'xh'), ('\uE013', 'yh'),
            ]),
      sub('MinMax', [
        ('minX', 's:minX'), ('maxX', 's:maxX'), //
        ('minY', 's:minY'), ('maxY', 's:maxY'),
      ]),
    ])
  ]);
}

// --- EQN ---

Menu eqnTypeMenu(Device d) {
  Item t(String s, int n) => (s, () {
        d.eqnType = n;
        d.eqnCoef = [];
        d.screen = EqnGrid(d);
      });
  return Menu(d, d.calc, [
    _page([
      t('a\uE021X+b\uE021Y=c\uE021', 1),
      t('a\uE021X+b\uE021Y+c\uE021Z=d\uE021', 2),
      t('aX²+bX+c=0', 3),
      t('aX³+bX²+cX+d=0', 4),
    ], cols: 1)
  ], sticky: true);
}

// --- MATRIX and VECTOR ---

Menu matrixNameMenu(Device d, Screen u, {required bool forData}) {
  final mat = d.mode == Mode.matrix;
  final p = mat ? 'Mat' : 'Vct';
  Item it(String c) => ('$p$c', () {
        final has = mat ? d.env.mats['$p$c'] != null : d.env.vcts['$p$c'] != null;
        d.screen = forData && has ? MatrixGrid(d, '$p$c') : _dimMenu(d, u, '$p$c');
      });
  return Menu(d, u, [
    _page([it('A'), it('B'), it('C')], head: mat ? 'Matrix?' : 'Vector?')
  ]);
}

Menu _dimMenu(Device d, Screen u, String name) {
  if (name.startsWith('Vct')) {
    Item v(int n) => ('$n', () {
          d.env.vcts[name] = Vct(List.filled(n, Num.zero, growable: true));
          d.screen = MatrixGrid(d, name);
        });
    return Menu(d, u, [_page([v(3), v(2)], head: '$name(m)  m?')]);
  }
  Item m(int r, int c) => ('$r×$c', () {
        d.env.mats[name] = Mat.zero(r, c);
        d.screen = MatrixGrid(d, name);
      });
  final head = '$name(m×n) m×n?';
  return Menu(d, u, [
    _page([m(3, 3), m(3, 2), m(3, 1), m(2, 3), m(2, 2), m(2, 1)], head: head),
    _page([m(1, 3), m(1, 2), m(1, 1)], head: head),
  ]);
}

Menu matrixMenu(Device d, Screen u) => Menu(d, u, [
      _page([
        ('Dim', () => d.screen = matrixNameMenu(d, u, forData: false)),
        ('Data', () => d.screen = matrixNameMenu(d, u, forData: true)),
        _tok(d, d.calc, 'MatA', 'MatA'), _tok(d, d.calc, 'MatB', 'MatB'), //
        _tok(d, d.calc, 'MatC', 'MatC'), _tok(d, d.calc, 'MatAns', 'MatAns'),
        _tok(d, d.calc, 'det', 'det('), _tok(d, d.calc, 'Trn', 'Trn('),
      ])
    ]);

Menu vectorMenu(Device d, Screen u) => Menu(d, u, [
      _page([
        ('Dim', () => d.screen = matrixNameMenu(d, u, forData: false)),
        ('Data', () => d.screen = matrixNameMenu(d, u, forData: true)),
        _tok(d, d.calc, 'VctA', 'VctA'), _tok(d, d.calc, 'VctB', 'VctB'), //
        _tok(d, d.calc, 'VctC', 'VctC'), _tok(d, d.calc, 'VctAns', 'VctAns'),
        _tok(d, d.calc, 'Dot', 'dot'),
      ])
    ]);

// --- constants, conversions and resets ---

/// "Number 01~40?" prompt taking exactly two digits.
class CodePrompt extends Screen {
  CodePrompt(super.d, this.under, this.constant);
  final Screen under;
  final bool constant;
  String typed = '';

  @override
  void key(Key k, Layer l) {
    if (k == Key.ac) {
      d.screen = under;
      return;
    }
    if (k == Key.del) {
      typed = '';
      return;
    }
    final n = digitOf(k);
    if (n == null || l != Layer.none) return;
    typed += '$n';
    if (typed.length < 2) return;
    final code = int.parse(typed);
    if (code < 1 || code > 40) {
      typed = '';
      return;
    }
    d.screen = under;
    under.type(Typed.tok('${constant ? 'c' : 'v'}$typed'));
  }

  @override
  void draw(Frame f) {
    final head = constant ? 'CONSTANT' : 'CONVERSION';
    f.sheet.text(head, Sz.medium, 0, 1);
    f.sheet.text('Number 01~40?', Sz.medium, 0, 9);
    final box = '[${typed.padRight(2, '_')}]';
    f.sheet.text(box, Sz.large, Sheet.w - 24, 21);
    f.text['lines'] = '$head\nNumber 01~40?\n$box';
  }
}

Menu clearMenu(Device d, Screen u) {
  Item it(String t, String q, void Function() act) => (
        t,
        () => d.screen = ResetScreen(d, u, q, act)
      );
  return Menu(d, u, [
    _page([
      it('Setup', 'Reset Setup?', d.resetSetup),
      it('Memory', 'Clear Memory?', d.resetMemory),
      it('All', 'Reset All?', () {
        d.resetMemory();
        d.resetSetup();
      }),
    ], head: 'Clear?')
  ]);
}

/// Confirmation, then a completion message that waits for AC.
class ResetScreen extends Menu {
  ResetScreen(Device d, Screen under, this.question, this.act)
      : super(d, under, [MenuPage(const [], const {})]);
  final String question;
  final void Function() act;
  bool done = false;

  @override
  void key(Key k, Layer l) {
    if (done) {
      if (k == Key.ac) d.screen = _after!;
      return;
    }
    if (k == Key.ac) d.screen = root;
    if (k == Key.eq) {
      act();
      // resetMemory keeps the mode; its calculation screen is rebuilt.
      final s = d.screen;
      _after = s is ResetScreen ? _fallback() : s;
      done = true;
      d.screen = this;
    }
  }

  Screen? _after;
  Screen _fallback() {
    if (d.mode == Mode.eqn) {
      final r = root;
      return r is EqnGrid ? r : eqnTypeMenu(d);
    }
    return d.calc;
  }

  @override
  void draw(Frame f) {
    final l = done
        ? ['${question.replaceAll('?', '')}!'.replaceFirst('Clear Memory!', 'Memory Clear!'), 'Press [AC] key']
        : [question, '[=]   :Yes', '[AC]  :Cancel'];
    final y = done ? const [1, 17] : const [1, 17, 25];
    for (var i = 0; i < l.length; i++) {
      f.sheet.text(l[i], Sz.medium, 0, y[i]);
    }
    f.text['lines'] = l.join('\n');
  }
}
