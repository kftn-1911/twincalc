/// Computer keyboard bindings, read from the keypad definition.
library;

import 'package:flutter/services.dart';
import '../device/keys.dart';

const Map<String, LogicalKeyboardKey> _named = {
  'F1': LogicalKeyboardKey.f1, 'F2': LogicalKeyboardKey.f2, //
  'F3': LogicalKeyboardKey.f3, 'F4': LogicalKeyboardKey.f4,
  'F5': LogicalKeyboardKey.f5, 'F6': LogicalKeyboardKey.f6,
  'F7': LogicalKeyboardKey.f7, 'F8': LogicalKeyboardKey.f8,
  'F9': LogicalKeyboardKey.f9, 'Tab': LogicalKeyboardKey.tab,
  'Home': LogicalKeyboardKey.home, 'Up': LogicalKeyboardKey.arrowUp,
  'Down': LogicalKeyboardKey.arrowDown, 'Left': LogicalKeyboardKey.arrowLeft,
  'Right': LogicalKeyboardKey.arrowRight, 'Enter': LogicalKeyboardKey.enter,
  'Escape': LogicalKeyboardKey.escape, 'Delete': LogicalKeyboardKey.delete,
  'Backspace': LogicalKeyboardKey.backspace,
};

final Map<LogicalKeyboardKey, Key> _byKey = {
  LogicalKeyboardKey.numpadEnter: Key.eq,
  LogicalKeyboardKey.numpadEqual: Key.eq,
  LogicalKeyboardKey.numpadAdd: Key.add,
  LogicalKeyboardKey.numpadSubtract: Key.sub,
  LogicalKeyboardKey.numpadMultiply: Key.mul,
  LogicalKeyboardKey.numpadDivide: Key.div,
  LogicalKeyboardKey.numpadDecimal: Key.dot,
  LogicalKeyboardKey.numpad0: Key.d0, LogicalKeyboardKey.numpad1: Key.d1, //
  LogicalKeyboardKey.numpad2: Key.d2, LogicalKeyboardKey.numpad3: Key.d3,
  LogicalKeyboardKey.numpad4: Key.d4, LogicalKeyboardKey.numpad5: Key.d5,
  LogicalKeyboardKey.numpad6: Key.d6, LogicalKeyboardKey.numpad7: Key.d7,
  LogicalKeyboardKey.numpad8: Key.d8, LogicalKeyboardKey.numpad9: Key.d9,
  for (final e in kKeyInfo.entries)
    for (final t in e.value.shortcut!.split(' or '))
      if (_named[t] != null) _named[t]!: e.key,
};

final Map<String, Key> _byChar = {
  for (final e in kKeyInfo.entries)
    for (final t in e.value.shortcut!.split(' or '))
      if (!_named.containsKey(t)) t: e.key,
};

/// Latin letter of a physical key, for keyboards in another script.
final Map<PhysicalKeyboardKey, String> _latin = {
  for (var i = 0; i < 26; i++)
    PhysicalKeyboardKey(PhysicalKeyboardKey.keyA.usbHidUsage + i):
        String.fromCharCode(97 + i),
};

/// The calculator key for a keyboard event, or null.
Key? keyForEvent(KeyEvent e) {
  final named = _byKey[e.logicalKey];
  if (named != null) return named;
  final c = e.character;
  if (c != null && c.isNotEmpty) {
    final r = c.runes.first;
    // Arabic-Indic and Persian digits.
    for (final base in const [0x660, 0x6f0]) {
      if (r >= base && r < base + 10) return _byChar['${r - base}'];
    }
    final k = _byChar[c.toLowerCase()];
    if (k != null) return k;
  }
  if (c == null || c.isEmpty || c.runes.first > 0x24f) {
    return _byChar[_latin[e.physicalKey]];
  }
  return null;
}
