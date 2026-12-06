package com.duolink.duolink

import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.Person
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val CHANNEL = "com.duolink/call_platform"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        CallForegroundService.ensureChannels(this)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startCallService" -> {
                        val callId = call.argument<String>("callId") ?: ""
                        val partnerName = call.argument<String>("partnerName") ?: "Partner"
                        val isVideo = call.argument<Boolean>("isVideo") ?: false
                        val intent = Intent(this, CallForegroundService::class.java).apply {
                            putExtra(CallForegroundService.EXTRA_CALL_ID, callId)
                            putExtra(CallForegroundService.EXTRA_PARTNER_NAME, partnerName)
                            putExtra(CallForegroundService.EXTRA_IS_VIDEO, isVideo)
                        }
                        try {
                            ContextCompat.startForegroundService(this, intent)
                            result.success(true)
                        } catch (e: SecurityException) {
                            result.success(false)
                        }
                    }

                    "stopCallService" -> {
                        val stopIntent = Intent(this, CallForegroundService::class.java).apply {
                            action = CallForegroundService.ACTION_STOP
                        }
                        stopService(stopIntent)
                        result.success(null)
                    }

                    "showIncomingCallNotification" -> {
                        val callerName = call.argument<String>("callerName") ?: "Partner"
                        val isVideo = call.argument<Boolean>("isVideo") ?: false
                        val shown = showIncomingNotification(callerName, isVideo)
                        result.success(shown)
                    }

                    "dismissIncomingCallNotification" -> {
                        NotificationManagerCompat.from(this)
                            .cancel(CallForegroundService.INCOMING_NOTIFICATION_ID)
                        result.success(null)
                    }

                    "canUseFullScreenIntent" -> {
                        result.success(canUseFullScreen())
                    }

                    "openFullScreenIntentSettings" -> {
                        openFullScreenIntentSettings()
                        result.success(null)
                    }

                    "openBatteryOptimizationSettings" -> {
                        val intent = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                        startActivity(intent)
                        result.success(null)
                    }

                    "openAppNotificationSettings" -> {
                        val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                            putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                        }
                        startActivity(intent)
                        result.success(null)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun canUseFullScreen(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) return true
        val manager = getSystemService(NotificationManager::class.java) ?: return false
        return manager.canUseFullScreenIntent()
    }

    private fun showIncomingNotification(callerName: String, isVideo: Boolean): Boolean {
        CallForegroundService.ensureChannels(this)
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val pendingOpen = PendingIntent.getActivity(
            this,
            10,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val caller = Person.Builder().setName(callerName).build()
        val builder = NotificationCompat.Builder(this, CallForegroundService.CHANNEL_INCOMING_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Incoming ${if (isVideo) "video" else "voice"} call")
            .setContentText("$callerName is calling")
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_CALL)
            .setAutoCancel(true)
            .setContentIntent(pendingOpen)
            .setStyle(NotificationCompat.CallStyle.forIncomingCall(caller, pendingOpen, pendingOpen))

        if (canUseFullScreen()) {
            builder.setFullScreenIntent(pendingOpen, true)
        }

        return try {
            NotificationManagerCompat.from(this)
                .notify(CallForegroundService.INCOMING_NOTIFICATION_ID, builder.build())
            true
        } catch (_: SecurityException) {
            false
        }
    }

    private fun openFullScreenIntentSettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val intent = Intent(
                Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT,
                Uri.parse("package:$packageName")
            )
            startActivity(intent)
        } else {
            val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            }
            startActivity(intent)
        }
    }
}
