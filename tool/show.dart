// Prints LCD contents for key sequences: dart run tool/show.dart "1 + 2 ="
import 'package:twincalc/device/device.dart';
import 'package:twincalc/engine/nodes.dart';
import 'package:twincalc/lcd/sheet.dart';

void main(List<String> a) {
  for (final s in a) {
    final d = Device(seed: 1);
    String? err;
    try {
      d.pressAll(s);
    } catch (e, t) {
      err = '$e\n${t.toString().split('\n').take(6).join('\n')}';
    }
    final f = d.render();
    print('== $s\n   ${f.ind.join(' ')}  ${f.text}');
    if (err != null) print('!! $err');
    // A rough character picture: three grid cells per column and per row.
    final rows = [for (var y = 0; y < 11; y++) List.filled(32, ' ')];
    void put(int x, int y, String c) {
      if (x >= 0 && y >= 0 && x < 96 && y < 33) rows[y ~/ 3][x ~/ 3] = c;
    }

    for (final m in f.sheet.marks) {
      switch (m) {
        case TextMark():
          var x = m.x + 1;
          for (final r in m.text.runes) {
            put(x, m.y + m.size.axis, plainText(String.fromCharCode(r)));
            x += m.size.adv;
          }
        case RectMark():
          for (var y = m.y; y < m.y + m.h; y += 3) {
            for (var x = m.x; x < m.x + m.w; x += 3) {
              if (m.use == RectUse.clear) put(x, y, ' ');
              if (m.use == RectUse.ink) put(x, y, m.h == 1 ? '─' : '│');
            }
          }
        case StrokeMark():
          put(m.points[0].floor(), m.points[1].floor(), '√');
      }
    }
    for (final r in rows) {
      print('|${r.join()}|');
    }
  }
}
