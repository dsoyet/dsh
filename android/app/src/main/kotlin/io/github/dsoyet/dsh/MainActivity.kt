package io.github.dsoyet.dsh

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dsh/motion")
            .setMethodCallHandler { call, result ->
                val display = window.decorView.display
                val current = display?.mode
                val rate = if (call.method == "fast" && current != null) {
                    display.supportedModes.filter {
                        it.physicalWidth == current.physicalWidth && it.physicalHeight == current.physicalHeight
                    }.maxOfOrNull { it.refreshRate } ?: 0f
                } else 0f
                window.attributes = window.attributes.apply { preferredRefreshRate = rate }
                result.success(null)
            }
    }
}
