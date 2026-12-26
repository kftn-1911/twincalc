/// Draws a [Frame] as a liquid crystal display.
library;

import 'dart:ui' as ui;
import 'package:flutter/widgets.dart';
import '../device/device.dart';
import 'ink.dart';

/// The display in its own coordinates; it is scaled to the room it gets.
const Rect kLcd = Rect.fromLTWH(80, 255, 640, 248);
const double _dotsX = 80 + (640 - 96 * kCell) / 2;
const double _dotsY = 297;

/// Fixed places of the status symbols, as on the glass.
const List<(String, double, bool)> _symbols = [
  ('S', 0, true), ('A', 26, true), ('M', 52, false), ('STO', 74, false), //
  ('RCL', 112, false), ('STAT', 150, false), ('CMPLX', 196, false),
  ('MAT', 260, false), ('VCT', 302, false), ('D', 344, true),
  ('R', 370, true), ('G', 396, true), ('FIX', 422, false),
  ('SCI', 456, false), ('Math', 490, false), ('▼', 536, false),
  ('▲', 556, false), ('Disp', 576, false),
];

/// The screen: a cool pale grey.
const kGlass = Color(0xffc5d0d3);

class LcdPainter extends CustomPainter {
  LcdPainter(this.frame, this.contrast, {required this.on, required this.blink});
  final Frame frame;
  final int contrast;
  final bool on, blink;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    final k = size.height / kLcd.height;
    canvas.scale(k);
    // Glass wider than the text area leaves equal margins.
    final area = Rect.fromCenter(center: kLcd.center, width: size.width / k, height: kLcd.height);
    canvas.translate(-area.left, -area.top);
    final glass = RRect.fromRectAndRadius(area, const Radius.circular(7));
    canvas.drawRRect(glass, Paint()..color = kGlass);
    canvas.clipRRect(glass);
    // Shadow that the bezel throws on the recessed glass.
    canvas.drawRect(
        Rect.fromLTWH(area.left, area.top, area.width, 16),
        Paint()
          ..shader = ui.Gradient.linear(area.topLeft, area.topLeft + const Offset(0, 16),
              const [Color(0x2a000000), Color(0x00000000)]));
    canvas.drawRect(
        Rect.fromLTWH(area.left, area.top, 10, area.height),
        Paint()
          ..shader = ui.Gradient.linear(area.topLeft, area.topLeft + const Offset(10, 0),
              const [Color(0x18000000), Color(0x00000000)]));
    if (on) {
      // Low contrast fades the text.
      final a = (0.22 + 0.73 * (contrast / 11).clamp(0, 1)).clamp(0.0, 1.0);
      canvas.saveLayer(kLcd, Paint()..color = Color.fromRGBO(0, 0, 0, a));
      canvas.translate(_dotsX, _dotsY);
      paintSheet(canvas, frame, blink);
      canvas.restore();
      _status(canvas, kInk.withValues(alpha: a));
    }
    canvas.restore();
  }

  void _status(Canvas canvas, Color ink) {
    const top = 268.0, h = 22.0;
    for (final (name, dx, boxed) in _symbols) {
      if (!frame.ind.contains(name)) continue;
      final x = _dotsX + dx;
      final p = Paint()..color = ink;
      if (name == '▼' || name == '▲') {
        final up = name == '▲';
        canvas.drawPath(
            Path()
              ..moveTo(x, up ? top + 18 : top + 5)
              ..lineTo(x + 15, up ? top + 18 : top + 5)
              ..lineTo(x + 7.5, up ? top + 5 : top + 18)
              ..close(),
            p);
        continue;
      }
      final tp = TextPainter(
          textDirection: TextDirection.ltr,
          text: TextSpan(
              text: name,
              style: TextStyle(
                  fontFamily: 'Legend',
                  fontVariations: const [FontVariation('wght', 800), FontVariation('wdth', 80)],
                  fontSize: 18,
                  height: 1,
                  color: boxed ? kGlass : ink)))
        ..layout();
      if (boxed) {
        canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(x, top, 21, h), const Radius.circular(3)), p);
        tp.paint(canvas, Offset(x + (21 - tp.width) / 2, top + (h - tp.height) / 2));
      } else {
        tp.paint(canvas, Offset(x, top + (h - tp.height) / 2));
      }
    }
  }

  @override
  bool shouldRepaint(LcdPainter o) =>
      o.frame != frame || o.contrast != contrast || o.on != on || o.blink != blink;
}

/// Screen-reader description of the display.
String describe(Frame f, bool on) {
  if (!on) return 'Display off';
  final t = f.text;
  const skip = {'cursor', 'truncated', 'scrolled', 'more'};
  final parts = [
    if (f.ind.isNotEmpty) f.ind.join(' '),
    if (t.containsKey('error')) t['error']!,
    for (final e in t.entries)
      if (!skip.contains(e.key) && e.key != 'error' && e.value.isNotEmpty) e.value,
  ];
  return parts.join(', ');
}
