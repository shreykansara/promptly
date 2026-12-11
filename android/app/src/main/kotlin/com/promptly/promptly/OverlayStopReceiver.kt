package com.promptly.promptly

import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class OverlayStopReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        stopOverlayService(context)
    }

    companion object {
        private const val OVERLAY_SERVICE_CLASS =
            "flutter.overlay.window.flutter_overlay_window.OverlayService"
        private const val OVERLAY_NOTIFICATION_ID = 4579

        fun stopOverlayService(context: Context) {
            val appContext = context.applicationContext
            try {
                val serviceClass = Class.forName(OVERLAY_SERVICE_CLASS)
                val closeIntent = Intent(appContext, serviceClass).apply {
                    putExtra("IsCloseWindow", true)
                }
                appContext.startService(closeIntent)
                appContext.stopService(Intent(appContext, serviceClass))
            } catch (_: Throwable) {
            }
            try {
                val manager =
                    appContext.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                manager?.cancel(OVERLAY_NOTIFICATION_ID)
            } catch (_: Throwable) {
            }
        }
    }
}
