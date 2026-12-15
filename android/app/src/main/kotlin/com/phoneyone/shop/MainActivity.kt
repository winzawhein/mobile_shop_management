package com.phoneyone.shop

import android.content.Intent
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.*
import android.graphics.drawable.Icon
import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.spec.GCMParameterSpec

class MainActivity : FlutterActivity() {
    private fun shortcut(pin: Boolean, name: String, bytes: ByteArray?): Boolean {
        val manager = getSystemService(ShortcutManager::class.java) ?: return false
        val id = "shop-home"
        val pinned = manager.pinnedShortcuts.any { it.id == id }
        if (!pinned && (!pin || !manager.isRequestPinShortcutSupported)) return false
        val source = bytes?.let { BitmapFactory.decodeByteArray(it, 0, it.size) }
            ?: BitmapFactory.decodeResource(resources, R.drawable.fast_fix_icon)
        val bitmap = Bitmap.createBitmap(384, 384, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        canvas.drawColor(Color.WHITE)
        val matrix = Matrix()
        matrix.setRectToRect(RectF(0f,0f,source.width.toFloat(),source.height.toFloat()),
            RectF(64f,64f,320f,320f), Matrix.ScaleToFit.CENTER)
        canvas.drawBitmap(source, matrix, Paint(Paint.FILTER_BITMAP_FLAG))
        val info = ShortcutInfo.Builder(this,id).setShortLabel(name)
            .setIcon(Icon.createWithAdaptiveBitmap(bitmap))
            .setIntent(Intent(this,MainActivity::class.java).setAction(Intent.ACTION_MAIN))
            .build()
        return if (pinned) manager.updateShortcuts(listOf(info))
            else manager.requestPinShortcut(info,null)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fast_fix/upgrade")
            .setMethodCallHandler { call, result ->
                if (call.method == "versionCode") {
                    @Suppress("DEPRECATION")
                    val version = packageManager.getPackageInfo(packageName, 0).versionCode
                    result.success(version)
                    return@setMethodCallHandler
                }
                if (call.method == "downloadUpdate") {
                    val code = call.argument<Int>("code")
                    result.success(code != null && code > 0 && runCatching {
                        val url = "https://github.com/winzawhein/mobile_shop_management/releases/download/android-$code/mobile-shop.apk"
                        startActivity(Intent(Intent.ACTION_VIEW, android.net.Uri.parse(url)))
                        true
                    }.getOrDefault(false))
                    return@setMethodCallHandler
                }
                if (call.method == "shortcut") {
                    result.success(runCatching {
                        shortcut(call.argument<Boolean>("pin") == true,
                            call.argument<String>("name")!!, call.argument<ByteArray>("bytes"))
                    }.getOrDefault(false))
                    return@setMethodCallHandler
                }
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
