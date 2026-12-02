package com.guozhigq.vvex

import io.flutter.embedding.android.FlutterFragmentActivity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterFragmentActivity() {
    private var pendingSettings: MethodChannel.Result? = null
    private var settingsSession: Int? = null
    private companion object { const val SETTINGS_REQUEST = 8107 }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != SETTINGS_REQUEST) return
        settingsSession?.let { NativeSettingsSessions.remove(it) }
        settingsSession = null
        val callback = pendingSettings
        pendingSettings = null
        callback?.success(data?.getStringExtra("action") ?: "back")
    }

    override fun onDestroy() {
        if (isFinishing) {
            settingsSession?.let {
                NativeSettingsSessions.close(it)
                NativeSettingsSessions.remove(it)
            }
            pendingSettings?.error("ACTIVITY_CLOSED", null, null)
            pendingSettings = null
            settingsSession = null
        }
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "vvex/coui_settings_host")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "open" -> {
                        if (pendingSettings != null) {
                            result.error("ALREADY_OPEN", "Settings are already open", null)
                            return@setMethodCallHandler
                        }
                        val args = call.arguments as? Map<*, *>
                        val id = (args?.get("id") as? Number)?.toInt()
                        val state = args?.get("state") as? Map<*, *>
                        if (id == null || state == null) {
                            result.error("INVALID_ARGUMENTS", null, null)
                            return@setMethodCallHandler
                        }
                        NativeSettingsSessions.add(NativeSettingsSession(
                            id, flutterEngine.dartExecutor.binaryMessenger, state))
                        pendingSettings = result
                        settingsSession = id
                        try {
                            startActivityForResult(
                                Intent(this, CouiSettingsActivity::class.java)
                                    .putExtra("session", id), SETTINGS_REQUEST)
                        } catch (error: Exception) {
                            NativeSettingsSessions.remove(id)
                            pendingSettings = null
                            settingsSession = null
                            result.error("OPEN_SETTINGS", error.message, null)
                        }
                    }
                    "close" -> {
                        val args = call.arguments as? Map<*, *>
                        val id = (args?.get("id") as? Number)?.toInt()
                        if (id != null) NativeSettingsSessions.close(id)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "vvex/link_settings")
            .setMethodCallHandler { call, result ->
                if (call.method != "openLinkSettings") {
                    result.notImplemented()
                } else {
                    try {
                        val action = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            Settings.ACTION_APP_OPEN_BY_DEFAULT_SETTINGS
                        } else {
                            Settings.ACTION_APPLICATION_DETAILS_SETTINGS
                        }
                        startActivity(Intent(action, Uri.parse("package:$packageName")))
                        result.success(null)
                    } catch (error: Exception) {
                        result.error("LINK_SETTINGS", error.message, null)
                    }
                }
            }
    }
}
