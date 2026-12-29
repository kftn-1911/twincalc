# TwinCalc

An offline scientific calculator for Windows, Linux and Android. It is compatible with the key
sequences and menus of the Casio fx-991ES PLUS, with a look of its own. One Flutter code base,
no network access, no plugins, no accounts.

TwinCalc is an independent project. It is not made, endorsed or sponsored by Casio, and contains
no Casio software. Casio and fx-991ES PLUS are named only to describe compatibility.

![Face](docs/screenshots/desktop_fraction.png)

## Using it

Press the keys as on the calculator. The LCD is the whole interface. The keys and display fill
the window or screen; in a wide window the number keys move beside the display.
On Android each key press gives a short vibration if touch feedback is on in the phone's settings.

Functions printed above a key: orange needs SHIFT, teal needs ALPHA, violet works in BASE-N
(and *i* in CMPLX). On the original, these are yellow, red and blue or purple.

- **Magnify:** double-tap or double-click the display, pinch, or Ctrl + wheel. Drag to pan
  while magnified; double-tap the display again to return. Ctrl + `+`, `-`, `0` also work.
- **Off:** SHIFT AC, or ten idle minutes. ON (F4) starts it again.
- **Interrupt** a long calculation with AC.
- Memories and settings are kept in `%APPDATA%\TwinCalc`, `~/.local/share/twincalc`, or the
  app's private storage on Android. Delete the file there to start from factory settings.

### Keyboard

Digits, operators, parentheses, Enter, Backspace, Escape (AC) and the arrows work directly,
on the number pad too. SHIFT and ALPHA are pressed first and then released, as on the device.

| Key | Press | SHIFT | ALPHA |
| --- | --- | --- | --- |
| SHIFT | `F1`, `Tab` |  |  |
| ALPHA | `F2`, `` ` `` |  |  |
| Up | `Up` |  |  |
| Down | `Down` |  |  |
| Left | `Left` |  |  |
| Right | `Right` |  |  |
| MODE | `F3`, `m` | SETUP |  |
| ON | `F4`, `Home` |  |  |
| CALC | `F5`, `k` | SOLVE | = |
| Integral | `F6`, `i` | Derivative | : |
| Reciprocal | `F7`, `v` | Factorial |  |
| Log base | `F8`, `b` | Summation |  |
| Fraction | `f`, `\` | Mixed fraction |  |
| Square root | `r` | Cube root |  |
| Square | `q` | Cube | DEC |
| Power | `^` | Indexed root | HEX |
| log | `l` | 10 to a power | BIN |
| ln | `n` | e to a power | OCT |
| Negative | `_` | Polar angle | A |
| Degrees minutes seconds | `'`, `"` | Arrow | B |
| hyp | `h` | Abs | C |
| sin | `s` | Inverse sin | D |
| cos | `c` | Inverse cos | E |
| tan | `t` | Inverse tan | F |
| RCL | `F9`, `o` | STO |  |
| ENG | `g` | ENG left | i |
| ( | `(` | % |  |
| ) | `)` | , | X |
| S to D | `d` | Mixed to improper | Y |
| M+ | `p` | M minus | M |
| 7 | `7` | CONST |  |
| 8 | `8` | CONV |  |
| 9 | `9` | CLR |  |
| DEL | `Backspace`, `Delete` | INS |  |
| AC | `Escape` | OFF |  |
| 4 | `4` | MATRIX |  |
| 5 | `5` | VECTOR |  |
| 6 | `6` |  |  |
| Multiply | `*`, `x` | nPr |  |
| Divide | `/` | nCr |  |
| 1 | `1` | STAT |  |
| 2 | `2` | CMPLX |  |
| 3 | `3` | BASE |  |
| Plus | `+` | Pol |  |
| Minus | `-` | Rec |  |
| 0 | `0` | Rnd |  |
| Decimal point | `.` | Ran# | RanInt |
| Times ten to the power | `e` | Pi | e |
| Ans | `a` | DRG |  |
| Equals | `Enter`, `=` | Decimal result |  |

## Build

Flutter 3.50.4 (Dart 3.14.4). `pubspec.lock` pins the packages.

```
flutter pub get --enforce-lockfile
flutter run -d windows        # or: linux, or an Android device id
flutter test                  # all suites
flutter test --update-goldens test/ui_test.dart   # after an intended visual change
```

| Target | Needs | Command | Result |
| --- | --- | --- | --- |
| Windows x64 | Visual Studio 2022 C++ build tools | `flutter build windows --release` then `powershell -ExecutionPolicy Bypass -File tool/package_windows.ps1` | `dist/TwinCalc-windows-x64.zip` with the EXE and runtime |
| Linux x64 | `clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev` | `bash linux/build_bundle.sh` | `dist/TwinCalc-linux-x64.tar.gz` |
| Android arm64 | Android SDK 36, JDK 17 | `flutter build apk --release --target-platform android-arm64` | `build/app/outputs/flutter-apk/app-release.apk` |

On Windows keep the checkout in a short path; the native build fails beyond 260 characters.

**Android signing.** Set `TWINCALC_KEY_PROPERTIES` to a file outside this folder containing
`storeFile` (relative to that file), `storePassword`, `keyAlias` and `keyPassword`. Without it
the APK is signed with the debug key. Keep the key: updates must use the same one.

`.github/workflows/build.yml` tests and builds all three targets.

## Install

- **Windows:** unzip anywhere and start `twincalc.exe`. It is not code-signed, so SmartScreen may ask first.
- **Linux:** unpack, run `./twincalc`; `./install.sh` adds a menu entry. Needs GTK 3 and OpenGL.
- **Android:** open the APK and allow installation from that source.

## Layout

| Path | Contents |
| --- | --- |
| `lib/engine` | Decimal arithmetic, exact forms, parser, evaluator, formatter. No Flutter |
| `lib/lcd` | Textbook-style layout on a 96 × 31 grid, as a list of text and lines |
| `lib/device` | Keys, editor, menus and modes as one state machine: `Device.press(Key)` |
| `lib/ui` | Face, smooth display drawing, keyboard map, storage, isolate runner |
| `tool` | `show.dart` prints the LCD for any key sequence; icon and packaging scripts |
| `COVERAGE.md` | What is implemented and tested, and what is still a guess |

## Licence

MIT, see [LICENSE](LICENSE). Fonts: Nunito Sans and Crimson Text, SIL Open Font License (texts in `assets/fonts`).
