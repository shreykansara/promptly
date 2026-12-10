package com.promptly.promptly

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.MediaStore
import androidx.core.app.NotificationCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL_NAME = "com.promptly.promptly/float"
        private const val OVERLAY_CHANNEL_ID = "Overlay Channel"
        private const val OVERLAY_NOTIFICATION_ID = 4579
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInstalledApps" -> {
                        val packages = call.argument<List<String>>("packages") ?: emptyList()
                        result.success(findInstalledPackages(packages))
                    }
                    "isCameraAvailable" -> {
                        result.success(resolveCameraIntent() != null)
                    }
                    "launchApp" -> {
                        val packageName = call.argument<String>("packageName")
                        val isCamera = call.argument<Boolean>("isCamera") ?: false
                        result.success(launchTargetApp(packageName, isCamera))
                    }
                    "attachOverlayStopNotification" -> {
                        updateFloatingNotification()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun findInstalledPackages(packages: List<String>): List<String> {
        val pm = packageManager
        return packages.filter { pkg ->
            pm.getLaunchIntentForPackage(pkg) != null
        }
    }

    private fun resolveCameraIntent(): Intent? {
        val pm = packageManager
        val explicitCamera = pm.getLaunchIntentForPackage("com.android.camera")
        if (explicitCamera != null) {
            return explicitCamera
        }
        val videoCamera = Intent(MediaStore.INTENT_ACTION_VIDEO_CAMERA)
        if (videoCamera.resolveActivity(pm) != null) {
            return videoCamera
        }
        val stillCamera = Intent(MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA)
        if (stillCamera.resolveActivity(pm) != null) {
            return stillCamera
        }
        return null
    }

    private fun launchTargetApp(packageName: String?, isCamera: Boolean): Boolean {
        val intent = (if (isCamera) {
            resolveCameraIntent()
        } else if (!packageName.isNullOrBlank()) {
            packageManager.getLaunchIntentForPackage(packageName)
        } else {
            null
        }) ?: return false

        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return try {
            startActivity(intent)
            true
        } catch (_: Throwable) {
            false
        }
    }

    private fun updateFloatingNotification() {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val existing = manager.getNotificationChannel(OVERLAY_CHANNEL_ID)
            if (existing == null) {
                val channel = NotificationChannel(
                    OVERLAY_CHANNEL_ID,
                    "Foreground Service Channel",
                    NotificationManager.IMPORTANCE_LOW
                )
                channel.setSound(null, null)
                channel.enableVibration(false)
                manager.createNotificationChannel(channel)
            }
        }

        val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }

        val openAppIntent = packageManager.getLaunchIntentForPackage(packageName)?.apply {
            addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        val contentPendingIntent = if (openAppIntent != null) {
            PendingIntent.getActivity(this, 101, openAppIntent, pendingFlags)
        } else {
            null
        }

        val stopIntent = Intent(this, OverlayStopReceiver::class.java)
        val stopPendingIntent = PendingIntent.getBroadcast(
            this,
            102,
            stopIntent,
            pendingFlags
        )

        val builder = NotificationCompat.Builder(this, OVERLAY_CHANNEL_ID)
            .setContentTitle("Promptly is floating")
            .setContentText("Teleprompter overlay is active")
            .setSmallIcon(R.mipmap.ic_launcher)
            .setOngoing(true)
            .setSilent(true)
            .setOnlyAlertOnce(true)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .addAction(0, "Stop", stopPendingIntent)

        if (contentPendingIntent != null) {
            builder.setContentIntent(contentPendingIntent)
        }

        manager.notify(OVERLAY_NOTIFICATION_ID, builder.build())
    }
}
