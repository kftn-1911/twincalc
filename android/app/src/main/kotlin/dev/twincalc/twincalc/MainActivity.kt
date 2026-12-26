package dev.twincalc.twincalc

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Where the calculator keeps its memories and settings.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "twincalc/files")
            .setMethodCallHandler { call, result ->
                if (call.method == "dir") result.success(filesDir.path) else result.notImplemented()
            }
    }
}
