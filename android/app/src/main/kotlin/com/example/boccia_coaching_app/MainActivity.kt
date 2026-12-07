package com.example.boccia_coaching_app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterFragmentActivity

class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createNotificationChannel()
    }

    /**
     * Canal de las notificaciones push (Android 8+). Firebase lo usa por defecto
     * (meta-data default_notification_channel_id) y la API lo indica en cada envío.
     * Con importancia alta el aviso aparece como banner, con sonido.
     */
    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Notificaciones de Boccia Coaching",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Sesiones, evaluaciones, planificación y mensajes de tu equipo."
            enableVibration(true)
        }
        manager.createNotificationChannel(channel)
    }

    companion object {
        const val CHANNEL_ID = "boccia_general"
    }
}
