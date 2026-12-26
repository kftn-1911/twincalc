import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'device/device.dart';
import 'ui/app.dart';
import 'ui/isolate_runner.dart';
import 'ui/store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final (name, file) in const [
      ('Nunito Sans', 'NunitoSans-OFL'),
      ('Crimson Text', 'CrimsonText-OFL'),
    ]) {
      yield LicenseEntryWithLineBreaks([name], await rootBundle.loadString('assets/fonts/$file.txt'));
    }
  });
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Color(0x00000000),
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0x00000000),
      systemNavigationBarIconBrightness: Brightness.light));
  final store = await FileStore.open();
  final device = Device(runner: IsolateRunner(), seed: DateTime.now().microsecondsSinceEpoch & 0x7fffffff);
  final saved = store.load();
  if (saved != null) {
    try {
      device.restore(saved);
    } catch (_) {
      // Unreadable state from another version: keep the factory defaults.
    }
  }
  runApp(CalculatorApp(device: device, store: store));
}
