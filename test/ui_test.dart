// The face: real pointer and keyboard events, layout, and screenshots.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide Key;
import 'package:flutter_test/flutter_test.dart';
import 'package:twincalc/ui/ink.dart';
import 'package:twincalc/engine/nodes.dart';
import 'package:twincalc/device/device.dart';
import 'package:twincalc/device/keys.dart';
import 'package:twincalc/ui/app.dart';
import 'package:twincalc/ui/face.dart';
import 'package:twincalc/ui/isolate_runner.dart';
import 'package:twincalc/ui/layout.dart';
import 'package:twincalc/ui/lcd.dart';
import 'package:twincalc/ui/shortcuts.dart';
import 'package:twincalc/ui/store.dart';

/// Letter edges are smoothed a little differently on each system, so small
/// differences in shade are ignored; anything moved, missing or recoloured
/// changes many pixels strongly.
class _Tolerant extends LocalFileComparator {
  _Tolerant(super.testFile);

  static Future<(int, int, ByteData)> _pixels(List<int> png) async {
    final codec = await ui.instantiateImageCodec(Uint8List.fromList(png));
    final image = (await codec.getNextFrame()).image;
    return (image.width, image.height, (await image.toByteData())!);
  }

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final want = await getGoldenBytes(golden);
    final (w, h, a) = await _pixels(imageBytes);
    final (w2, h2, b) = await _pixels(want);
    var strong = 0;
    if (w == w2 && h == h2) {
      for (var i = 0; i < w * h * 4; i += 4) {
        for (var k = 0; k < 3; k++) {
          if ((a.getUint8(i + k) - b.getUint8(i + k)).abs() > 80) {
            strong++;
            break;
          }
        }
      }
      final share = strong / (w * h);
      if (share < 0.004) return true;
      // ignore: avoid_print
      print('$golden: ${(share * 100).toStringAsFixed(3)}% of pixels differ strongly');
    }
    final r = await GoldenFileComparator.compareLists(imageBytes, want);
    throw FlutterError(await generateFailureOutput(r, golden, basedir));
  }
}

const Map<String, Size> kSizes = {
  'phone': Size(360, 800),
  'desktop': Size(430, 860),
  'large_phone': Size(480, 1040),
  'tablet': Size(820, 1180),
  'short_window': Size(900, 480),
  'full_hd': Size(1920, 1000),
};

Future<Device> open(WidgetTester t, {Size size = const Size(430, 860), Store? store, Device? device}) async {
  t.view.devicePixelRatio = 2;
  t.view.physicalSize = size * 2;
  addTearDown(t.view.reset);
  final d = device ?? Device(seed: 3);
  await t.pumpWidget(CalculatorApp(device: d, store: store ?? MemoryStore()));
  await t.pump();
  return d;
}

Finder cap(Key k) => find.byWidgetPredicate((w) => w is CustomPaint && w.painter is KeyPainter && (w.painter! as KeyPainter).spec.key == k);
Finder get lcd => find.byWidgetPredicate((w) => w is CustomPaint && w.painter is LcdPainter);

Future<void> tap(WidgetTester t, String keys) async {
  for (final k in parseKeys(keys)) {
    await t.tapAt(t.getCenter(cap(k)));
    await t.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  setUpAll(() async {
    goldenFileComparator = _Tolerant(Uri.file('${Directory.current.path}/test/ui_test.dart'));
    for (final (f, a) in const [('Legend', 'NunitoSans'), ('MathItalic', 'CrimsonText-SemiBoldItalic')]) {
      final bytes = File('assets/fonts/$a.ttf').readAsBytesSync();
      await (FontLoader(f)..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
    }
  });

  test('every character the display can show has a shape', () {
    // Reads the code points of the bundled text font (cmap format 4).
    final b = ByteData.sublistView(File('assets/fonts/NunitoSans.ttf').readAsBytesSync());
    final has = <int>{};
    for (var i = 0; i < b.getUint16(4); i++) {
      final e = 12 + 16 * i;
      if (b.getUint32(e) != 0x636d6170) continue; // 'cmap'
      final cmap = b.getUint32(e + 8);
      for (var j = 0; j < b.getUint16(cmap + 2); j++) {
        final o = cmap + b.getUint32(cmap + 4 + 8 * j + 4);
        if (b.getUint16(o) != 4) continue;
        final n = b.getUint16(o + 6);
        for (var k = 0; k < n; k += 2) {
          final end = b.getUint16(o + 14 + k), start = b.getUint16(o + 16 + n + k);
          for (var c = start; c <= end && c < 0xffff; c++) {
            has.add(c);
          }
        }
      }
    }
    expect(has.length, greaterThan(500));
    final shown = [
      ...kConstLabels, ...kConvLabels, ...kStatLabels.values, ...kFuncLabels.values,
      '0123456789ABCDEFMXY+−-×÷=.,:;()[]_?!°\'"→∠▸▶◀⌟√∛πθ\uE00C\uE00D',
    ].join();
    for (final r in shown.runes) {
      final h = kShapes[String.fromCharCode(r)];
      final text = h == null ? [r] : h.sketch != null || h.italic ? <int>[] : h.text.runes;
      for (final c in text) {
        expect(has, contains(c), reason: 'U+${c.toRadixString(16)}');
      }
    }
  });

  testWidgets('every key is on the face once and reaches the device', (t) async {
    final keys = keysFor(FaceLayout(const Size(360, 800)));
    expect(keys.map((k) => k.key).toSet(), Key.values.toSet());
    expect(keys.length, Key.values.length);
    final d = await open(t);
    await tap(t, '1 ÷ 2 + 1 ÷ 3 =');
    expect(d.render().text['result'], '[5/6]');
    await tap(t, 'SHIFT MODE ↓ 4 1 MODE 3 1');
    expect(d.render().text['header'], 'X FREQ');
  });

  test('any window is filled, with keys apart from each other', () {
    final views = [
      ...kSizes.values,
      for (final w in [240.0, 320.0, 412.0, 600.0, 1000.0, 1920.0, 3440.0])
        for (final h in [320.0, 480.0, 730.0, 915.0, 1440.0]) Size(w, h),
    ];
    for (final v in views) {
      final l = FaceLayout(v), keys = keysFor(l), all = Offset.zero & l.size;
      expect(l.size.width * l.scale, closeTo(v.width, .01));
      expect(l.size.height * l.scale, closeTo(v.height, .01));
      expect(l.grow, greaterThanOrEqualTo(.99), reason: '$v');
      expect(l.numberGrow, greaterThan(.9), reason: '$v');
      // Display and keys reach close to both sides and the bottom.
      final right = keys.map((k) => k.rect.right).reduce(math.max);
      final left = keys.map((k) => k.rect.left).reduce(math.min);
      final bottom = keys.map((k) => k.rect.bottom).reduce(math.max);
      expect(left, lessThan(45), reason: '$v');
      expect(l.size.width - right, lessThan(45), reason: '$v');
      expect(l.size.height - bottom, lessThan(45), reason: '$v');
      final arrows = {Key.up, Key.down, Key.left, Key.right};
      for (final a in keys) {
        expect(all.contains(a.rect.topLeft) && all.contains(a.rect.bottomRight), isTrue, reason: '$v ${a.key}');
        expect(a.rect.overlaps(l.lcd), isFalse, reason: '$v ${a.key}');
        for (final b in keys) {
          if (a.key != b.key) expect(a.rect.overlaps(b.rect), isFalse, reason: '$v ${a.key} ${b.key}');
        }
        if (!arrows.contains(a.key)) {
          expect(a.rect.height * l.scale, greaterThan(v.shortestSide * .03), reason: '$v ${a.key}');
        }
      }
    }
  });

  testWidgets('the face covers the whole window', (t) async {
    for (final s in kSizes.values) {
      await open(t, size: s);
      final r = t.getRect(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is ShellPainter));
      expect((r.topLeft - Offset.zero).distance, lessThan(.5));
      expect((r.bottomRight - s.bottomRight(Offset.zero)).distance, lessThan(.5));
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('safe areas are respected', (t) async {
    t.view.padding = const FakeViewPadding(top: 96, bottom: 64);
    await open(t, size: const Size(360, 700));
    final r = t.getRect(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is ShellPainter));
    expect(r.top, greaterThanOrEqualTo(48));
    expect(r.bottom, lessThanOrEqualTo(700 - 32));
  });

  testWidgets('keyboard shortcuts', (t) async {
    final d = await open(t);
    for (final k in [LogicalKeyboardKey.digit1, LogicalKeyboardKey.numpad2, LogicalKeyboardKey.numpadAdd, LogicalKeyboardKey.digit3]) {
      await t.sendKeyEvent(k);
    }
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(d.render().text['result'], '15');
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.sendKeyEvent(LogicalKeyboardKey.keyS);
    await t.sendKeyEvent(LogicalKeyboardKey.digit3);
    await t.sendKeyEvent(LogicalKeyboardKey.backspace);
    expect(d.render().text['expr'], 'sin(');
    await t.sendKeyEvent(LogicalKeyboardKey.f1);
    expect(d.render().ind, contains('S'));
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('every documented shortcut presses its key', (t) async {
    final d = await open(t);
    const chars = {'`': LogicalKeyboardKey.backquote, "'": LogicalKeyboardKey.quoteSingle, r'\\': LogicalKeyboardKey.backslash};
    for (final e in kKeyInfo.entries) {
      for (final name in e.value.shortcut!.split(' or ')) {
        d.powerOn();
        await t.sendKeyEvent(LogicalKeyboardKey.digit1);
        final logical = chars[name] ??
            LogicalKeyboardKey.knownLogicalKeys.firstWhere(
                (k) => k.keyLabel == const {'Up': 'Arrow Up', 'Down': 'Arrow Down', 'Left': 'Arrow Left', 'Right': 'Arrow Right'}[name] || k.keyLabel.toLowerCase() == name.toLowerCase(),
                orElse: () => LogicalKeyboardKey.f24);
        final want = keyForEvent(KeyDownEvent(
            physicalKey: PhysicalKeyboardKey.f24, logicalKey: logical, timeStamp: Duration.zero,
            character: name.length == 1 ? name : null));
        expect(want, e.key, reason: name);
      }
    }
    d.powerOn();
    d.pressAll('7 SHIFT RCL (−) AC');
    await t.sendKeyEvent(LogicalKeyboardKey.f9);
    expect(d.render().ind, contains('RCL'));
    await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.minus, character: '_');
    await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(d.render().text['result'], '7');
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('held digit enters once, held arrow repeats', (t) async {
    final d = await open(t);
    await tap(t, '1 2 3 4 5 6');
    var g = await t.startGesture(t.getCenter(cap(Key.d7)));
    await t.pump(const Duration(seconds: 2));
    await g.up();
    expect(d.render().text['expr'], '1234567');
    g = await t.startGesture(t.getCenter(cap(Key.left)));
    await t.pump(const Duration(milliseconds: 100));
    expect(d.render().text['cursor'], 'bar 6');
    await t.pump(const Duration(milliseconds: 360));
    await t.pump(const Duration(milliseconds: 95));
    await t.pump(const Duration(milliseconds: 95));
    await g.up();
    final at = d.render().text['cursor'];
    expect(at, 'bar 4');
    await t.pump(const Duration(seconds: 1));
    expect(d.render().text['cursor'], at);
  });

  testWidgets('two overlapping fingers type both keys once', (t) async {
    final d = await open(t);
    final a = await t.startGesture(t.getCenter(cap(Key.d4)), pointer: 11);
    final b = await t.startGesture(t.getCenter(cap(Key.d2)), pointer: 12);
    await a.up();
    await b.up();
    await t.pump();
    expect(d.render().text['expr'], '42');
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('double tap on the display magnifies; drags pan without typing', (t) async {
    final d = await open(t, size: kSizes['phone']!);
    final w = t.getRect(lcd).width;
    Future<void> twice() async {
      await t.tapAt(t.getCenter(lcd));
      await t.pump(const Duration(milliseconds: 60));
      await t.tapAt(t.getCenter(lcd));
      await t.pump(const Duration(milliseconds: 400));
    }

    await twice();
    expect(t.getRect(lcd).width, closeTo(w * 1.7, 1));
    final before = t.getRect(cap(Key.sq));
    await t.dragFrom(const Offset(180, 600), const Offset(0, -200), kind: PointerDeviceKind.touch);
    await t.pump();
    expect(t.getRect(cap(Key.sq)).top, lessThan(before.top - 100));
    expect(d.render().text['expr'], '');
    await t.tapAt(t.getCenter(cap(Key.d8)), kind: PointerDeviceKind.touch);
    await t.pump(const Duration(milliseconds: 100));
    expect(d.render().text['expr'], '8');
    await t.dragFrom(const Offset(180, 200), const Offset(0, 500), kind: PointerDeviceKind.touch);
    await t.pump();
    await twice();
    expect(t.getRect(lcd).width, closeTo(w, 1));
  });

  testWidgets('switches off after ten idle minutes and saves state', (t) async {
    final store = MemoryStore();
    final d = await open(t, store: store);
    await tap(t, '7 SHIFT RCL (−)');
    await t.pump(const Duration(minutes: 9, seconds: 50));
    expect(d.on, isTrue);
    await tap(t, '1');
    await t.pump(const Duration(minutes: 9, seconds: 50));
    expect(d.on, isTrue);
    await t.pump(const Duration(seconds: 20));
    expect(d.on, isFalse);
    await t.pump(const Duration(seconds: 1));
    final again = Device()..restore(store.state!);
    again.pressAll('RCL (−)');
    expect(again.render().text['result'], '7');
  });

  testWidgets('pausing saves at once', (t) async {
    final store = MemoryStore();
    await open(t, store: store);
    await t.tapAt(t.getCenter(cap(Key.d1)));
    store.state = null;
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    expect(store.state, isNotNull);
    for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await t.pump(const Duration(seconds: 1));
  });

  void leave(WidgetTester t) => [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]
      .forEach(t.binding.handleAppLifecycleStateChanged);
  void comeBack(WidgetTester t) => [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]
      .forEach(t.binding.handleAppLifecycleStateChanged);

  testWidgets('keys work after a long time in the background', (t) async {
    final d = await open(t);
    await tap(t, '7 +');
    leave(t);
    await t.pump(const Duration(hours: 5));
    comeBack(t);
    await t.pump();
    expect(d.on, isTrue);
    await tap(t, '1 =');
    expect(d.render().text['result'], '8');
    await t.pump(const Duration(minutes: 10, seconds: 1));
    expect(d.on, isFalse, reason: 'idle time counts again after returning');
  });

  testWidgets('returning to the app switches a calculator that is off on', (t) async {
    final d = await open(t);
    await tap(t, 'SHIFT AC');
    expect(d.on, isFalse);
    leave(t);
    comeBack(t);
    await t.pump();
    await tap(t, '8');
    expect(d.render().text['expr'], '8');
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('a touch cut off by leaving does not block its key', (t) async {
    final d = await open(t);
    await t.startGesture(t.getCenter(cap(Key.d8)), pointer: 71);
    leave(t);
    comeBack(t);
    await t.pump();
    await t.tapAt(t.getCenter(cap(Key.d8)), pointer: 72);
    await t.pump(const Duration(milliseconds: 100));
    expect(d.render().text['expr'], '88');
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('each touched key vibrates once on a phone', (t) async {
    final ticks = <Object?>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'HapticFeedback.vibrate') ticks.add(c.arguments);
      return null;
    });
    await open(t);
    Future<void> hit(PointerDeviceKind kind) async {
      await t.tapAt(t.getCenter(cap(Key.d8)), kind: kind);
      await t.pump(const Duration(milliseconds: 100));
    }

    await hit(PointerDeviceKind.touch);
    expect(ticks, hasLength(1));
    await hit(PointerDeviceKind.touch);
    expect(ticks, hasLength(2));
    await hit(PointerDeviceKind.mouse);
    expect(ticks, hasLength(2));
    await t.pump(const Duration(seconds: 1));
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('screen readers get named buttons and the display text', (t) async {
    final h = t.ensureSemantics();
    final d = await open(t);
    expect(find.bySemanticsLabel('Square root'), findsOneWidget);
    t.semantics.tap(find.semantics.byLabel('9'));
    await t.pump(const Duration(milliseconds: 100));
    expect(d.render().text['expr'], '9');
    expect(t.getSemantics(find.bySemanticsLabel('Display')).value, contains('9'));
    await t.pump(const Duration(seconds: 1));
    h.dispose();
  });

  test('heavy work runs in an isolate; AC interrupts it', () async {
    final d = Device(runner: IsolateRunner());
    Future<void> settle() async {
      final end = DateTime.now().add(const Duration(seconds: 20));
      while (d.busy && DateTime.now().isBefore(end)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    }

    d.pressAll('∫ ALPHA ) x² → 0 → 3 =');
    expect(d.busy, isTrue);
    await settle();
    expect(d.render().text['result'], '9');
    d.pressAll('AC SHIFT logb SHIFT sin sin ALPHA ) ) ) → 1 → 9 9 9 9 9 9 9 9 9 =');
    expect(d.busy, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    d.pressAll('AC');
    expect(d.busy, isFalse);
    d.pressAll('1 + 1 =');
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(d.render().text['result'], '2');
  });

  test('state file round trip and damaged file', () {
    final dir = Directory.systemTemp.createTempSync('twincalc');
    final s = FileStore(File('${dir.path}/x/state.json'));
    expect(s.load(), isNull);
    s.save({'version': 1});
    s.save({'version': 1, 'on': true});
    expect(s.load(), {'version': 1, 'on': true});
    s.file.writeAsStringSync('{broken');
    expect(s.load(), isNull);
    dir.deleteSync(recursive: true);
  });

  const shots = {
    'idle': '',
    'mode': 'MODE',
    'setup1': 'SHIFT MODE',
    'setup2': 'SHIFT MODE ↓',
    'fraction': 'frac 1 + frac 2 ↓ 3 → ↓ √ 5 → → + 4 =',
    'editor': 'SHIFT MODE ↓ 4 1 MODE 3 1 1 2 = 4 = 6 = ↑',
    'matrix': 'MODE 6 1 1 1 = 2 = 3 = (−) 4 =',
    'solution': 'MODE 5 3 1 = (−) 5 = 6 = =',
    'error': '1 ÷ 0 =',
    'integral': '∫ sin ALPHA ) ) → 0 → SHIFT ×10ˣ',
    'table': 'MODE 7 ALPHA ) x² = (−) 1 = 1 = 1 =',
  };
  for (final size in ['phone', 'desktop']) {
    shots.forEach((name, keys) {
      testWidgets('screenshot $size $name', (t) async {
        await open(t, size: kSizes[size]!);
        if (keys.isNotEmpty) await tap(t, keys);
        await t.pump(const Duration(milliseconds: 100));
        // Known cursor phase: visible right after a press.
        await expectLater(find.byType(CalculatorApp), matchesGoldenFile('goldens/${size}_$name.png'));
        await t.pumpWidget(const SizedBox());
      });
    });
  }
  for (final size in ['large_phone', 'tablet', 'short_window', 'full_hd']) {
    testWidgets('screenshot $size', (t) async {
      await open(t, size: kSizes[size]!);
      await tap(t, '1 ÷ 2 + 1 ÷ 3 =');
      await expectLater(find.byType(CalculatorApp), matchesGoldenFile('goldens/$size.png'));
      await t.pumpWidget(const SizedBox());
    });
  }
}
