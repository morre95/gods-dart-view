package io.github.morre95.gods_dart_view

import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.platform.PlatformViewFactory

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "gdv/storage").setMethodCallHandler { call, result ->
            if (call.method == "directory") result.success(noBackupFilesDir.absolutePath)
            else result.notImplemented()
        }
        val factory = object : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
            override fun create(context: Context, viewId: Int, args: Any?) =
                GlobeView(context, viewId, messenger)
        }
        flutterEngine.platformViewsController.registry.registerViewFactory("gdv/globe", factory)
    }
}
