package io.github.batlh.gluckspfennig.labor

import android.app.Activity
import android.content.Intent
import android.content.Context
import android.content.IntentFilter
import android.os.BatteryManager
import android.os.Build
import android.os.PowerManager
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private var bytes: ByteArray? = null
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "io.github.batlh.gluckspfennig.labor/export").setMethodCallHandler { call, result ->
            when (call.method) {
                "save" -> {
                    if (pending != null) { result.error("BUSY", "Export active", null); return@setMethodCallHandler }
                    val data = call.arguments as? ByteArray
                    if (data == null) { result.error("DATA", "Invalid export", null); return@setMethodCallHandler }
                    bytes = data
                    pending = result
                    val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "application/json"
                        putExtra(Intent.EXTRA_TITLE, "V6-Labor-Messwerte.json")
                    }
                    try { startActivityForResult(intent, 61) }
                    catch (e: Exception) { pending = null; bytes = null; result.error("SAF", e.message, null) }
                }
                "keepScreenOn" -> {
                    val enabled = call.arguments as? Boolean
                    if (enabled == null) { result.error("FLAG", "Invalid window flag", null); return@setMethodCallHandler }
                    if (enabled) window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    else window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    result.success(null)
                }
                "deviceStatus" -> {
                    val battery = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
                    val manager = getSystemService(Context.POWER_SERVICE) as PowerManager
                    val thermal = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) manager.currentThermalStatus else null
                    @Suppress("DEPRECATION")
                    val refresh = windowManager.defaultDisplay.refreshRate
                    result.success(mapOf("thermalStatus" to thermal, "refreshHz" to refresh, "temperatureTenthsC" to battery?.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, -1), "level" to battery?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1), "scale" to battery?.getIntExtra(BatteryManager.EXTRA_SCALE, -1), "plugged" to battery?.getIntExtra(BatteryManager.EXTRA_PLUGGED, -1), "powerSave" to manager.isPowerSaveMode, "sdk" to Build.VERSION.SDK_INT, "model" to Build.MODEL))
                }
                else -> result.notImplemented()
            }
        }
    }
    override fun onPause() {
        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        super.onPause()
    }
    override fun onDestroy() {
        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        super.onDestroy()
    }
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != 61) return
        val reply = pending
        val payload = bytes
        pending = null
        bytes = null
        if (resultCode != Activity.RESULT_OK || data?.data == null || payload == null) { reply?.success(null); return }
        val uri = data.data!!
        try {
            val stream = contentResolver.openOutputStream(uri, "wt") ?: throw IllegalStateException("Output unavailable")
            stream.use { it.write(payload); it.flush() }
            reply?.success(uri.toString())
        } catch (e: Exception) { reply?.error("WRITE", e.message, null) }
    }
}
