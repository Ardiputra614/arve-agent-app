package id.arve.arve_agent_app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.os.Build
import android.util.Log
import com.google.firebase.FirebaseApp
import com.google.firebase.FirebaseOptions

/**
 * Firebase disiapkan saat aplikasi berjalan dengan setelan dari server ARVE Agent milik pemilik,
 * jadi APK tidak memuat google-services.json dan tidak perlu dibangun ulang bila project Firebase diganti.
 * Setelan disimpan di HP supaya Firebase juga hidup saat notifikasi datang dan aplikasi sedang tertutup.
 */
object Push {
    private const val PREFS = "arve_push"
    private const val CHANNEL = "arve"
    private val KEYS = listOf("api_key", "app_id", "sender_id", "project_id")

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /** Dipanggil setiap proses aplikasi dimulai. */
    fun start(context: Context) {
        if (Build.VERSION.SDK_INT >= 26) {
            val channel = NotificationChannel(CHANNEL, "ARVE Agent", NotificationManager.IMPORTANCE_HIGH)
            channel.description = "Hasil tugas dan permintaan persetujuan"
            context.getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
        val saved = KEYS.associateWith { prefs(context).getString(it, null) }
        if (saved.values.any { it == null }) return
        try {
            init(context, saved)
        } catch (e: Exception) {
            Log.w("ArvePush", "Firebase tidak bisa disiapkan: ${e.javaClass.simpleName}")
        }
    }

    fun configure(context: Context, config: Map<*, *>) {
        val values = KEYS.associateWith { key ->
            (config[key] as? String)?.takeIf { it.isNotEmpty() }
                ?: throw IllegalArgumentException("Setelan Firebase dari server tidak lengkap ($key)")
        }
        init(context, values)
        val edit = prefs(context).edit()
        for ((key, value) in values) edit.putString(key, value)
        edit.apply()
    }

    fun enabled(context: Context) = prefs(context).contains("app_id")

    fun forget(context: Context) {
        prefs(context).edit().clear().apply()
    }

    private fun init(context: Context, values: Map<String, String?>) {
        val options = FirebaseOptions.Builder()
            .setApiKey(values["api_key"]!!)
            .setApplicationId(values["app_id"]!!)
            .setGcmSenderId(values["sender_id"]!!)
            .setProjectId(values["project_id"]!!)
            .build()
        val current = FirebaseApp.getApps(context).firstOrNull { it.name == FirebaseApp.DEFAULT_APP_NAME }
        if (current != null) {
            val old = current.options
            if (old.applicationId == options.applicationId && old.apiKey == options.apiKey &&
                old.projectId == options.projectId) return
            current.delete()
        }
        FirebaseApp.initializeApp(context.applicationContext, options)
    }
}
