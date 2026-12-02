package com.example.demo_erp4

import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "wahana_pos/prefs"
    private val prefsName = "wahana_pos_session"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                val prefs = applicationContext.getSharedPreferences(prefsName, Context.MODE_PRIVATE)
                when (call.method) {
                    "getAll" -> {
                        result.success(prefs.all)
                    }
                    "saveAll" -> {
                        val map = call.arguments as? Map<*, *>
                        if (map != null) {
                            val editor = prefs.edit()
                            for ((k, v) in map) {
                                val key = k?.toString() ?: continue
                                when (v) {
                                    is Int -> editor.putInt(key, v)
                                    is Long -> editor.putLong(key, v)
                                    is Boolean -> editor.putBoolean(key, v)
                                    is Float -> editor.putFloat(key, v)
                                    is Double -> editor.putFloat(key, v.toFloat())
                                    null -> editor.remove(key)
                                    else -> editor.putString(key, v.toString())
                                }
                            }
                            editor.apply()
                        }
                        result.success(null)
                    }
                    "clear" -> {
                        prefs.edit().clear().apply()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
