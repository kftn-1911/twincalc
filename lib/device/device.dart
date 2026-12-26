/// The calculator as a state machine: every input arrives through [Device.press].
library;

import 'dart:math' as math;
import '../engine/dec.dart';
import '../engine/equations.dart';
import '../engine/eval.dart';
import '../engine/format.dart';
import '../engine/functions.dart';
import '../engine/nodes.dart';
import '../engine/parser.dart';
import '../engine/stats.dart';
import '../engine/value.dart';
import '../lcd/font.dart';
import '../lcd/layout.dart';
import '../lcd/sheet.dart';
import 'editor.dart';
import 'keys.dart';

part 'calc_screen.dart';
part 'grid_screens.dart';
part 'menus.dart';

/// What the LCD shows: marks, status indicators and a readable description.
class Frame {
  final Sheet sheet = Sheet();

  /// Grid cells of the blinking cursor.
  final List<(int, int)> cursor = [];
  final Set<String> ind = {};

  /// Structured text used by tests and screen readers.
  final Map<String, String> text = {};

  /// Highlighted (row, column) in editors, zero based.
  (int, int)? cell;
}

/// Result of a job that may have run in another isolate.
class JobResult<R> {
  JobResult(this.env, this.value, [this.err, this.path]);
  final Env env;
  final R? value;
  final CalcErr? err;
  final List<int>? path;
}

typedef Job<R> = R Function(Env env);

/// Executes a job on [env] and converts engine errors to data.
JobResult<R> runJob<R>(Env env, Job<R> job) {
  try {
    return JobResult(env, job(env));
  } on CalcError catch (e) {
    final l = e.loc;
    return JobResult(env, null, e.kind,
        l is Loc ? Editor.pathOf(l.row, l.pos) : null);
  } on StackOverflowError {
    return JobResult(env, null, CalcErr.stack);
  }
}

/// Runs long jobs. The app supplies an isolate-backed one; tests run inline.
abstract class Runner {
  void start<R>(Env env, Job<R> job, void Function(JobResult<R>) done);
  void cancel();
}

class InlineRunner implements Runner {
  @override
  void start<R>(Env env, Job<R> job, void Function(JobResult<R>) done) =>
      done(runJob(env, job));
  @override
  void cancel() {}
}

abstract class Screen {
  Screen(this.d);
  final Device d;
  void key(Key k, Layer l);
  void draw(Frame f);

  /// Accepts typed input from keys and from menus.
  bool get accepts => false;
  void type(Typed t) {}

  /// Error handling: return with the cursor at [path], or cancel with AC.
  void gotoError(List<int>? path) {}
  void cancelError() {}
}

class HistoryEntry {
  HistoryEntry(this.expr, this.result, this.shownExpr);
  final Seq expr, shownExpr;
  final ResultView result;
  int get bytes => expr.bytes + 10;
}

class Device {
  Device({Runner? runner, int? seed}) : runner = runner ?? InlineRunner() {
    if (seed != null) env.seed = seed;
    calc = CalcScreen(this);
    screen = calc;
  }

  final Runner runner;
  Env env = Env();

  // --- setup menu ---
  bool natural = true; // MthIO rather than LineIO
  bool mathO = true;
  bool mixed = false;
  bool polar = false;
  bool freq = false;
  bool comma = false;

  /// 0 (lightest) to 15 (darkest).
  int contrast = 8;

  // --- live state ---
  bool on = true;
  bool busy = false;
  bool shift = false, alpha = false, sto = false, rcl = false;
  late CalcScreen calc;
  late Screen screen;
  final List<HistoryEntry> history = [];
  List<Num> eqnCoef = [];
  int eqnType = 0;
  List<Num> tableRange = [Num.i(1), Num.i(5), Num.i(1)];

  /// Called after every visible change.
  void Function()? onChange;

  Mode get mode => env.mode;
  bool get mathIn =>
      natural &&
      (mode == Mode.comp || mode == Mode.cmplx || mode == Mode.eqn || mode == Mode.table);
  bool get mathOut => mathIn && mathO;
  FmtOpts opts({bool? mix, bool? math}) => FmtOpts(
      fmt: env.fmt,
      digits: env.digits,
      mixed: mix ?? mixed,
      comma: comma,
      math: math ?? mathOut);

  void pressAll(String keys) => parseKeys(keys).forEach(press);

  void press(Key k) {
    _press(k);
    onChange?.call();
  }

  void _press(Key k) {
    if (!on) {
      if (k == Key.on) powerOn();
      return;
    }
    if (busy) {
      if (k == Key.ac || k == Key.on) {
        runner.cancel();
        busy = false;
        calc.reset();
        screen = calc;
      }
      return;
    }
    if (k == Key.on) {
      powerOn();
      return;
    }
    if (k == Key.shift) {
      shift = !shift;
      alpha = false;
      return;
    }
    if (k == Key.alpha) {
      alpha = !alpha;
      shift = false;
      return;
    }
    final l = shift ? Layer.shift : alpha ? Layer.alpha : Layer.none;
    shift = alpha = false;
    if (l == Layer.shift && k == Key.ac) {
      powerOff();
      return;
    }
    if (sto || rcl) {
      final store = sto;
      sto = rcl = false;
      final v = kVarKeys[k];
      if (v != null) {
        store ? _store(v) : _recall(v);
      }
      return;
    }
    if (k == Key.mode && l != Layer.alpha) {
      final s = screen;
      final under = s is Menu ? s.root : s;
      screen = l == Layer.shift ? setupMenu(this, under) : modeMenu(this, under);
      return;
    }
    if (screen is! Menu && _global(k, l)) return;
    screen.key(k, l);
  }

  bool _global(Key k, Layer l) {
    if (k == Key.rcl && l != Layer.alpha) {
      if (l == Layer.shift) {
        if (screen == calc ? mode != Mode.table : screen is MatrixGrid) sto = true;
      } else if (screen.accepts) {
        rcl = true;
      }
      return true;
    }
    if (k == Key.hyp && l == Layer.none) {
      if (mode == Mode.base) return false;
      if (screen.accepts) screen = hypMenu(this, screen);
      return true;
    }
    if (l != Layer.shift) return false;
    if (k == Key.ans) {
      if (mode != Mode.base && screen.accepts) screen = drgMenu(this, screen);
      return true;
    }
    final n = digitOf(k);
    if (n == null || n == 0) return false;
    if (n == 9) {
      screen = clearMenu(this, screen);
    } else if (n == 7) {
      if (mode != Mode.base && screen.accepts) screen = CodePrompt(this, screen, true);
    } else if (n == 8) {
      if (mode != Mode.base && mode != Mode.table && screen.accepts) {
        screen = CodePrompt(this, screen, false);
      }
    } else if (n == 1 && mode == Mode.stat) {
      screen = statMenu(this, screen);
    } else if (n == 2 && mode == Mode.cmplx && screen.accepts) {
      screen = complexMenu(this, screen);
    } else if (n == 3 && mode == Mode.base && screen.accepts) {
      screen = baseMenu(this, screen);
    } else if (n == 4 && mode == Mode.matrix) {
      screen = matrixMenu(this, screen);
    } else if (n == 5 && mode == Mode.vector) {
      screen = vectorMenu(this, screen);
    }
    return true;
  }

  void _store(String v) {
    final s = screen;
    if (s is MatrixGrid) {
      s.copyTo(v);
    } else if (s == calc) {
      calc.execute(store: v);
    }
  }

  void _recall(String v) {
    final s = screen;
    if (s == calc) {
      calc.recall(v);
    } else {
      s.type(Typed.tok(v));
    }
  }

  // --- power, modes and resets ---

  void powerOn() {
    on = true;
    shift = alpha = sto = rcl = false;
    history.clear();
    calc = CalcScreen(this);
    screen = calc;
  }

  void powerOff() {
    if (busy) {
      runner.cancel();
      busy = false;
    }
    on = false;
    shift = alpha = sto = rcl = false;
    history.clear();
    calc = CalcScreen(this);
    screen = calc;
  }

  void setMode(Mode m) {
    if (env.mode == Mode.stat) env.stat = StatData();
    env.mode = m;
    env.radix = 10;
    history.clear();
    calc = CalcScreen(this);
    screen = switch (m) {
      Mode.stat => statTypeMenu(this, calc),
      Mode.eqn => eqnTypeMenu(this),
      Mode.matrix => matrixNameMenu(this, calc, forData: false),
      Mode.vector => matrixNameMenu(this, calc, forData: false),
      _ => calc,
    };
  }

  /// Changing the display format discards input and history (guide E-12).
  void setDisplay({required bool natural, bool? mathO}) {
    this.natural = natural;
    if (mathO != null) this.mathO = mathO;
    history.clear();
    calc = CalcScreen(this);
  }

  void resetSetup() {
    env.angle = Angle.deg;
    env.fmt = DispFmt.norm;
    env.digits = 1;
    natural = mathO = true;
    mixed = polar = freq = comma = false;
    setMode(Mode.comp);
  }

  void resetMemory() {
    for (final v in env.vars.keys.toList()) {
      env.vars[v] = Num.zero;
    }
    env.ans = Num.zero;
    env.mats.updateAll((_, _) => null);
    env.vcts.updateAll((_, _) => null);
    history.clear();
    calc = CalcScreen(this);
  }

  /// Runs [job]; [heavy] ones go to the runner so that AC can interrupt them.
  void run<R>(Job<R> job, bool heavy, Screen origin, void Function(R) ok) {
    void done(JobResult<R> r) {
      busy = false;
      env = r.env;
      if (r.err != null) {
        screen = ErrorScreen(this, origin, r.err!, r.path);
      } else {
        ok(r.value as R);
      }
    }

    if (!heavy) {
      done(runJob(env, job));
      return;
    }
    busy = true;
    runner.start<R>(env, job, (r) {
      done(r);
      onChange?.call();
    });
  }

  void pushHistory(HistoryEntry h) {
    if (mode != Mode.comp && mode != Mode.cmplx && mode != Mode.base) return;
    history.add(h);
    var total = history.fold(0, (a, e) => a + e.bytes);
    while (total > 200 && history.length > 1) {
      total -= history.removeAt(0).bytes;
    }
  }

  Frame render() {
    final f = Frame();
    if (!on) return f;
    final s = screen;
    if (shift) f.ind.add('S');
    if (alpha) f.ind.add('A');
    if (s is! Menu && s is! CodePrompt) {
      final m = env.vars['M'];
      if (!(m is Num && m.isZero)) f.ind.add('M');
      if (sto) f.ind.add('STO');
      if (rcl) f.ind.add('RCL');
      final label = switch (mode) {
        Mode.stat => 'STAT',
        Mode.cmplx => 'CMPLX',
        Mode.matrix => 'MAT',
        Mode.vector => 'VCT',
        _ => null,
      };
      if (label != null) f.ind.add(label);
      f.ind.add(switch (env.angle) { Angle.deg => 'D', Angle.rad => 'R', Angle.gra => 'G' });
      if (env.fmt == DispFmt.fix) f.ind.add('FIX');
      if (env.fmt == DispFmt.sci) f.ind.add('SCI');
      if (mathIn) f.ind.add('Math');
    }
    if (!busy) s.draw(f);
    return f;
  }

  // --- persistence ---

  Map<String, Object?> toJson() => {
        'version': 1,
        'on': on,
        'mode': env.mode.name,
        'angle': env.angle.name,
        'fmt': env.fmt.name,
        'digits': env.digits,
        'natural': natural,
        'mathO': mathO,
        'mixed': mixed,
        'polar': polar,
        'freq': freq,
        'comma': comma,
        'contrast': contrast,
        'seed': env.seed,
        'ans': env.ans.toJson(),
        'vars': {for (final e in env.vars.entries) e.key: e.value.toJson()},
        'mats': {for (final e in env.mats.entries) e.key: e.value?.toJson()},
        'vcts': {for (final e in env.vcts.entries) e.key: e.value?.toJson()},
        'stat': env.stat.toJson(),
      };

  void restore(Map<String, Object?> j) {
    if (j['version'] != 1) return;
    final m = Mode.values.byName(j['mode'] as String);
    env
      ..angle = Angle.values.byName(j['angle'] as String)
      ..fmt = DispFmt.values.byName(j['fmt'] as String)
      ..digits = j['digits'] as int
      ..seed = j['seed'] as int
      ..ans = Value.fromJson(j['ans']);
    (j['vars'] as Map).forEach((k, v) => env.vars[k as String] = Value.fromJson(v));
    (j['mats'] as Map).forEach((k, v) =>
        env.mats[k as String] = v == null ? null : Value.fromJson(v) as Mat);
    (j['vcts'] as Map).forEach((k, v) =>
        env.vcts[k as String] = v == null ? null : Value.fromJson(v) as Vct);
    natural = j['natural'] as bool;
    mathO = j['mathO'] as bool;
    mixed = j['mixed'] as bool;
    polar = j['polar'] as bool;
    freq = j['freq'] as bool;
    comma = j['comma'] as bool;
    contrast = j['contrast'] as int;
    // Statistical data survives power-off but not leaving STAT mode.
    env.mode = m;
    env.stat = StatData.fromJson(j['stat'] as Map);
    calc = CalcScreen(this);
    screen = m == Mode.eqn ? eqnTypeMenu(this) : calc;
    on = true;
  }
}

/// Error message with AC to cancel and the arrows to find the mistake.
class ErrorScreen extends Screen {
  ErrorScreen(super.d, this.from, this.err, this.path);
  final Screen from;
  final CalcErr err;
  final List<int>? path;

  @override
  void key(Key k, Layer l) {
    if (k == Key.ac) {
      d.screen = from;
      from.cancelError();
    } else if (k == Key.left || k == Key.right) {
      d.screen = from;
      from.gotoError(path);
    }
  }

  @override
  void draw(Frame f) {
    f.sheet.text(err.text, Sz.medium, 0, 1);
    f.sheet.text('[AC]  :Cancel', Sz.medium, 0, 17);
    f.sheet.text('[◀][▶]:Goto', Sz.medium, 0, 25);
    f.text['error'] = err.text;
    f.text['lines'] = '${err.text}\n[AC]  :Cancel\n[◀][▶]:Goto';
  }
}
