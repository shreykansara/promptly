package com.promptly.promptly

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class OverlayStopReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        try {
            val serviceClass = Class.forName(
                "flutter.overlay.window.flutter_overlay_window.OverlayService"
            )
            context.stopService(Intent(context, serviceClass))
        } catch (_: Throwable) {
        }
    }
}
