import 'package:flutter_test/flutter_test.dart';
import 'package:twincalc/device/device.dart';

/// Factory-fresh device after pressing [keys].
Device after(String keys, {Device? on}) {
  final d = on ?? Device(seed: 42);
  if (keys.isNotEmpty) d.pressAll(keys);
  return d;
}

String? field(Device d, String name) => d.render().text[name];
String? result(Device d) => field(d, 'result');

/// A step presses keys and then checks parts of the LCD. Keys of [want] are
/// Frame.text names, 'ind' (all listed present), 'no' (absent) or 'cell'.
void sequence(String ref, String title, List<(String, Map<String, String>)> steps) {
  test('$ref $title', () {
    final d = Device(seed: 42);
    var typed = '';
    for (final (keys, want) in steps) {
      typed = '$typed $keys'.trim();
      if (keys.isNotEmpty) d.pressAll(keys);
      final f = d.render();
      want.forEach((k, v) {
        switch (k) {
          case 'ind':
            for (final i in v.split(' ')) {
              expect(f.ind, contains(i), reason: 'indicator after: $typed');
            }
          case 'no':
            for (final i in v.split(' ')) {
              expect(f.ind, isNot(contains(i)), reason: 'indicator after: $typed');
            }
          case 'cell':
            expect('${f.cell?.$1},${f.cell?.$2}', v, reason: 'cell after: $typed');
          default:
            expect(f.text[k], v, reason: '$k after: $typed\n${f.text}');
        }
      });
    }
  });
}

/// Shorthand for one sequence and its result line.
void gives(String ref, String keys, String want) =>
    sequence(ref, '$keys -> $want', [(keys, {'result': want})]);

void fails(String ref, String keys, String want) =>
    sequence(ref, '$keys -> $want', [(keys, {'error': want})]);
