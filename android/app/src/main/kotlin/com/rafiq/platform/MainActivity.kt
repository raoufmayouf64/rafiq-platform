package com.rafiq.platform

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Hands the password-reset App Link to Flutter, both when the app is started by
 * the link (initialLink) and when it is already running (link).
 */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var pending: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pending = intent?.data?.toString()
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "rafiq/links")
        ch.setMethodCallHandler { call, result ->
            if (call.method == "initialLink") {
                result.success(pending ?: intent?.data?.toString())
                pending = null
            } else {
                result.notImplemented()
            }
        }
        channel = ch
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val link = intent.data?.toString() ?: return
        val ch = channel
        if (ch == null) pending = link else ch.invokeMethod("link", link)
    }
}
