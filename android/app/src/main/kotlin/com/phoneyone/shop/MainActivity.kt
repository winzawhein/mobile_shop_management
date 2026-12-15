package com.phoneyone.shop

import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.spec.GCMParameterSpec

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fast_fix/upgrade")
            .setMethodCallHandler { call, result ->
                if (call.method == "print") {
                    val bytes = call.arguments as ByteArray
                    val image = android.graphics.BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
                    androidx.print.PrintHelper(this).apply {
                        scaleMode = androidx.print.PrintHelper.SCALE_MODE_FIT
                        printBitmap("FAST FIX", image)
                    }
                    result.success(true)
                    return@setMethodCallHandler
                }
                if (call.method != "read") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val preferences = getSharedPreferences("shop-settings", MODE_PRIVATE)
                val settings = preferences.all.toMutableMap()
                val encrypted = settings.remove("remote_session") as? String
                if (encrypted != null) {
                    settings["remote_session"] = runCatching {
                        val (iv, payload) = encrypted.split('.', limit = 2)
                        val key = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
                            .getKey("shop-device-session", null)
                        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                        cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(128, Base64.decode(iv, Base64.NO_WRAP)))
                        String(cipher.doFinal(Base64.decode(payload, Base64.NO_WRAP)), Charsets.UTF_8)
                    }.getOrNull()
                }
                result.success(settings)
            }
    }
}
