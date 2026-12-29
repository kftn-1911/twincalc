/// The calculator on screen: one face, one key-event path.
library;

import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide Key;
import '../device/device.dart';
import '../device/keys.dart';
import 'face.dart';
import 'layout.dart';
import 'lcd.dart';
import 'shortcuts.dart';
import 'store.dart';

const Duration kAutoOff = Duration(minutes: 10);
const Duration _repeatDelay = Duration(milliseconds: 450);
const Duration _repeatEvery = Duration(milliseconds: 90);
const Set<Key> _repeating = {Key.up, Key.down, Key.left, Key.right};

class CalculatorApp extends StatefulWidget {
  const CalculatorApp({super.key, required this.device, required this.store});
  final Device device;
  final Store store;

  @override
  State<CalculatorApp> createState() => CalculatorAppState();
}

class CalculatorAppState extends State<CalculatorApp> with WidgetsBindingObserver {
  Device get device => widget.device;
  late Frame _frame;

  /// Keys held by pointer or keyboard, with the number of holders.
  final Map<Key, int> _held = {};
  final Map<PhysicalKeyboardKey, Key> _keyboard = {};
  Timer? _repeat, _blink, _off, _save;
  bool _cursorOn = true;
  bool _away = false;

  /// Grows whenever all keys are let go at once; older touches then no longer count.
  int _released = 0;

  double _zoom = 1;
  Offset _pan = Offset.zero;
  double _startZoom = 1;
  Offset _startFocal = Offset.zero;
  bool _gestureOnKey = false;
  Size _view = Size.zero;
  late FaceLayout _layout;
  late List<KeySpec> _keys;

  @override
  void initState() {
    super.initState();
    _frame = device.render();
    device.onChange = _changed;
    WidgetsBinding.instance.addObserver(this);
    _blink = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (_frame.cursor.isNotEmpty) setState(() => _cursorOn = !_cursorOn);
    });
    _armAutoOff();
  }

  @override
  void dispose() {
    for (final t in [_repeat, _blink, _off, _save]) {
      t?.cancel();
    }
    device.onChange = null;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    setState(() {
      _frame = device.render();
      _cursorOn = true;
    });
    _save?.cancel();
    _save = Timer(const Duration(milliseconds: 400), _saveNow);
  }

  void _saveNow() {
    _save?.cancel();
    widget.store.save(device.toJson());
  }

  void _armAutoOff() {
    _off?.cancel();
    _off = Timer(kAutoOff, _autoOff);
  }

  void _autoOff() {
    if (device.busy) {
      _armAutoOff();
    } else if (device.on) {
      device.powerOff();
      _changed();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!_away) return;
      _away = false;
      // Opening the app is switching the calculator on.
      if (!device.on) {
        device.powerOn();
        _changed();
      }
      _armAutoOff();
      return;
    }
    if (state != AppLifecycleState.inactive) {
      // Only time spent in front of the calculator counts as idle.
      _away = true;
      _off?.cancel();
    }
    _saveNow();
    _releaseAll();
  }

  // --- the key-event path ---

  /// Every press arrives here, whatever produced it.
  void press(Key k) {
    _armAutoOff();
    device.press(k);
  }

  void _down(Key k, {bool touch = false}) {
    setState(() => _held[k] = (_held[k] ?? 0) + 1);
    if (_held[k]! > 1) return; // already held by another finger or key
    // The same short tick as the phone's own keyboard; needs no permission.
    if (touch && defaultTargetPlatform == TargetPlatform.android) HapticFeedback.mediumImpact();
    _repeat?.cancel();
    press(k);
    if (_repeating.contains(k)) {
      _repeat = Timer(_repeatDelay, () {
        _repeat = Timer.periodic(_repeatEvery, (_) => press(k));
      });
    }
  }

  void _up(Key k) {
    final n = (_held[k] ?? 1) - 1;
    setState(() => n > 0 ? _held[k] = n : _held.remove(k));
    if (n <= 0 && _repeating.contains(k)) _repeat?.cancel();
  }

  void _releaseAll() {
    _repeat?.cancel();
    _keyboard.clear();
    _released++;
    if (_held.isNotEmpty) setState(_held.clear);
  }

  KeyEventResult _onKeyboard(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent) {
      final k = _keyboard.remove(e.physicalKey);
      if (k == null) return KeyEventResult.ignored;
      _up(k);
      return KeyEventResult.handled;
    }
    // The arrows repeat on our own timer, so system repeats are swallowed.
    if (e is KeyRepeatEvent) {
      return _keyboard.containsKey(e.physicalKey) ? KeyEventResult.handled : KeyEventResult.ignored;
    }
    final hw = HardwareKeyboard.instance;
    if (hw.isControlPressed && !hw.isAltPressed) {
      final z = switch (e.logicalKey) {
        LogicalKeyboardKey.equal || LogicalKeyboardKey.add || LogicalKeyboardKey.numpadAdd => _zoom * 1.25,
        LogicalKeyboardKey.minus || LogicalKeyboardKey.numpadSubtract => _zoom / 1.25,
        LogicalKeyboardKey.digit0 || LogicalKeyboardKey.numpad0 => 1.0,
        _ => null,
      };
      if (z == null) return KeyEventResult.ignored;
      _zoomTo(z, _view.center(Offset.zero));
      return KeyEventResult.handled;
    }
    if (hw.isMetaPressed || (hw.isAltPressed && !hw.isControlPressed)) return KeyEventResult.ignored;
    final k = keyForEvent(e);
    if (k == null) return KeyEventResult.ignored;
    _keyboard[e.physicalKey] = k;
    _down(k);
    return KeyEventResult.handled;
  }

  // --- magnification ---

  double get _fit => _layout.scale;
  Size get _size => _layout.size;

  void _zoomTo(double z, Offset focal) {
    final next = z.clamp(1.0, 4.0);
    // Keep the point of the face under [focal] where it is.
    final p = (focal - _origin(_zoom, _pan)) / (_fit * _zoom);
    setState(() {
      _pan = _clampPan(focal - p * (_fit * next) - _origin(next, Offset.zero), next);
      _zoom = next;
    });
  }

  Offset _origin(double z, Offset pan) => Offset(
      (_view.width - _size.width * _fit * z) / 2 + pan.dx,
      (_view.height - _size.height * _fit * z) / 2 + pan.dy);

  Offset _clampPan(Offset p, double z) {
    final x = math.max(0.0, (_size.width * _fit * z - _view.width) / 2);
    final y = math.max(0.0, (_size.height * _fit * z - _view.height) / 2);
    return Offset(p.dx.clamp(-x, x), p.dy.clamp(-y, y));
  }

  void _scaleStart(ScaleStartDetails d) {
    _startZoom = _zoom;
    _startFocal = d.localFocalPoint;
    // Two thumbs typing quickly on an unmagnified face are not a pinch.
    _gestureOnKey = _zoom == 1 && _held.isNotEmpty;
  }

  void _scaleUpdate(ScaleUpdateDetails d) {
    if (_gestureOnKey) return;
    if (d.pointerCount > 1) _zoomTo(_startZoom * d.scale, d.localFocalPoint);
    if (_zoom > 1) {
      setState(() => _pan = _clampPan(_pan + d.localFocalPoint - _startFocal, _zoom));
    }
    _startFocal = d.localFocalPoint;
  }

  // --- widgets ---

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.ltr,
        child: Focus(
          autofocus: true,
          onKeyEvent: _onKeyboard,
          onFocusChange: (f) {
            if (!f) _releaseAll();
          },
          child: ColoredBox(
            color: kBackground,
            child: SafeArea(
              child: LayoutBuilder(builder: (context, box) {
                if (box.biggest.isEmpty) return const SizedBox();
                if (box.biggest != _view) {
                  _view = box.biggest;
                  _layout = FaceLayout(_view);
                  _keys = keysFor(_layout);
                  _pan = _clampPan(_pan, _zoom);
                }
                final s = _fit * _zoom, o = _origin(_zoom, _pan);
                return Listener(
                  onPointerSignal: (e) {
                    if (e is PointerScrollEvent) {
                      if (HardwareKeyboard.instance.isControlPressed) {
                        _zoomTo(_zoom * math.exp(-e.scrollDelta.dy / 400), e.localPosition);
                      } else if (_zoom > 1) {
                        setState(() => _pan = _clampPan(_pan - e.scrollDelta, _zoom));
                      }
                    }
                  },
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onScaleStart: _scaleStart,
                    onScaleUpdate: _scaleUpdate,
                    child: ClipRect(
                      child: Stack(clipBehavior: Clip.none, children: [
                        Positioned(
                          left: o.dx,
                          top: o.dy,
                          width: _size.width * s,
                          height: _size.height * s,
                          child: FittedBox(
                              fit: BoxFit.fill, child: SizedBox.fromSize(size: _size, child: _face())),
                        ),
                      ]),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      );

  Widget _face() => Stack(children: [
        Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: ShellPainter(_layout, _keys)))),
        Positioned.fromRect(
          rect: _layout.lcd,
          child: Semantics(
            container: true,
            liveRegion: true,
            label: 'Display',
            value: describe(_frame, device.on),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onDoubleTapDown: (d) => _lastTap = d.localPosition,
              onDoubleTap: _toggleZoom,
              child: RepaintBoundary(
                child: CustomPaint(
                    painter: LcdPainter(_frame, device.contrast, on: device.on, blink: _cursorOn)),
              ),
            ),
          ),
        ),
        for (final k in _keys)
          Positioned.fromRect(
            rect: k.rect.inflate(KeyPainter.margin),
            child: _KeyCap(this, k),
          ),
      ]);

  Offset _lastTap = Offset.zero;

  /// Double tap on the display: magnify there, or show the whole face again.
  void _toggleZoom() {
    final at = _origin(_zoom, _pan) + (_layout.lcd.topLeft + _lastTap) * (_fit * _zoom);
    _zoomTo(_zoom > 1 ? 1 : 1.7, at);
  }
}

class _KeyCap extends StatefulWidget {
  const _KeyCap(this.app, this.spec);
  final CalculatorAppState app;
  final KeySpec spec;

  @override
  State<_KeyCap> createState() => _KeyCapState();
}

class _KeyCapState extends State<_KeyCap> {
  int? _pointer;
  int _touch = 0;
  Offset _start = Offset.zero;
  bool _pending = false, _finger = false;

  CalculatorAppState get app => widget.app;
  Key get key => widget.spec.key;

  void _pointerDown(PointerDownEvent e) {
    if ((e.buttons & kPrimaryButton) == 0) return;
    if (_pointer != null && _touch == app._released) return;
    _pointer = e.pointer;
    _touch = app._released;
    _start = e.position;
    // While magnified, a touch may be the start of a drag: wait and see.
    _finger = e.kind == PointerDeviceKind.touch;
    _pending = app._zoom > 1 && _finger;
    if (!_pending) app._down(key, touch: _finger);
  }

  void _pointerMove(PointerMoveEvent e) {
    if (e.pointer == _pointer && _pending && (e.position - _start).distance > kTouchSlop) {
      _pointer = null;
      _pending = false;
    }
  }

  void _pointerEnd(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    if (_touch != app._released) return; // already let go
    if (_pending) {
      _pending = false;
      if (e is! PointerUpEvent) return;
      app._down(key, touch: _finger);
    }
    app._up(key);
  }

  void _activate() {
    app._down(key);
    app._up(key);
  }

  @override
  Widget build(BuildContext context) {
    final i = kKeyInfo[key]!;
    return Semantics(
      container: true,
      button: true,
      label: i.main,
      hint: [if (i.shift != null) 'Shift: ${i.shift}', if (i.alpha != null) 'Alpha: ${i.alpha}'].join(', '),
      onTap: _activate,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _pointerDown,
        onPointerMove: _pointerMove,
        onPointerUp: _pointerEnd,
        onPointerCancel: _pointerEnd,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: app._held.containsKey(key) ? 1 : 0),
          duration: const Duration(milliseconds: 55),
          builder: (_, v, _) =>
              RepaintBoundary(child: CustomPaint(painter: KeyPainter(widget.spec, v))),
        ),
      ),
    );
  }
}

