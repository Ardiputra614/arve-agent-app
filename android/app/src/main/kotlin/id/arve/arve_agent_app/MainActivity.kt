package id.arve.arve_agent_app

import android.Manifest
import android.app.NotificationManager
import android.content.pm.PackageManager
import android.os.Build
import com.google.firebase.messaging.FirebaseMessaging
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "arve/push").setMethodCallHandler { call, result ->
            when (call.method) {
                "register" -> register(call.arguments as? Map<*, *> ?: emptyMap<String, String>(), result)
                "disable" -> disable(result)
                "allowed" -> result.success(getSystemService(NotificationManager::class.java).areNotificationsEnabled())
                else -> result.notImplemented()
            }
        }
    }

    /** Siapkan Firebase, minta izin notifikasi (Android 13+), lalu kembalikan token HP ini. */
    @Suppress("DEPRECATION")
    private fun register(config: Map<*, *>, result: MethodChannel.Result) {
        try {
            Push.configure(this, config)
            if (Build.VERSION.SDK_INT >= 33 &&
                checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1001)
            }
            FirebaseMessaging.getInstance().token.addOnCompleteListener { task ->
                if (task.isSuccessful) {
                    result.success(task.result)
                } else {
                    result.error("push", task.exception?.message ?: "Gagal mendaftar ke Firebase", null)
                }
            }
        } catch (e: Exception) {
            result.error("push", e.message ?: e.javaClass.simpleName, null)
        }
    }

    @Suppress("DEPRECATION")
    private fun disable(result: MethodChannel.Result) {
        try {
            if (Push.enabled(this)) {
                Push.forget(this)
                FirebaseMessaging.getInstance().deleteToken()
            }
            result.success(null)
        } catch (e: Exception) {
            result.error("push", e.message ?: e.javaClass.simpleName, null)
        }
    }
}
