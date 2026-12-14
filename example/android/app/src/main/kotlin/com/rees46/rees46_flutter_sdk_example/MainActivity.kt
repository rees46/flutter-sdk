package com.rees46.rees46_flutter_sdk_example

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    /** Demo link the activity was started with, until Dart takes it (`getInitialLink`). */
    private var initialLink: String? = null
    private var links: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // A recreated activity (rotation, process restore) does not open the link again.
        if (savedInstanceState == null) initialLink = demoLink(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        // singleTop: a link while the app is open comes here, not to onCreate.
        demoLink(intent)?.let { links?.invokeMethod("onLink", it) }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        links = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LINKS_CHANNEL)
            .apply {
                setMethodCallHandler { call, result ->
                    when (call.method) {
                        "getInitialLink" -> {
                            result.success(initialLink)
                            initialLink = null
                        }
                        else -> result.notImplemented()
                    }
                }
            }
        // The Flutter layer asks for the notification permission from a post-frame
        // callback (see main.dart) instead of from onCreate. Requesting it only after
        // the engine and first frame are up keeps the system dialog from racing
        // Patrol's app-service handshake during integration tests (which would hang the
        // run), while the real app still prompts the user right at startup.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestNotificationPermission" -> {
                        ensureNotificationPermission()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun ensureNotificationPermission() {
        // On Android 13+ POST_NOTIFICATIONS is a runtime permission; without it the OS
        // silently drops every notification. The native REES46 demo requests it the same
        // way, so the Flutter host must too, otherwise pushes never appear.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
            if (!granted) {
                requestPermissions(
                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                    REQUEST_CODE_POST_NOTIFICATIONS,
                )
            }
        }
    }

    /**
     * A VIEW link of the demo scheme, whatever its host and path: a stories "Share" link
     * (`r46_stories`) or the game's (`rees46flutter://game`); or an App Link of the site,
     * `https://<site>/?r46_stories=…`, that carries a stories campaign. Dart tells them
     * apart and hands stories links to `PersonalizationStories.handleLink`.
     */
    private fun demoLink(intent: Intent?): String? {
        if (intent?.action != Intent.ACTION_VIEW) return null
        val data = intent.data ?: return null
        if (data.scheme.equals(DEMO_SCHEME, ignoreCase = true)) return data.toString()
        val appLink = data.scheme.equals("https", ignoreCase = true) &&
            data.getQueryParameter("r46_stories") != null
        return if (appLink) data.toString() else null
    }

    private companion object {
        const val CHANNEL = "rees46_sdk_example/platform"
        const val LINKS_CHANNEL = "rees46_sdk_example/links"
        const val DEMO_SCHEME = "rees46flutter"
        const val REQUEST_CODE_POST_NOTIFICATIONS = 1001
    }
}
