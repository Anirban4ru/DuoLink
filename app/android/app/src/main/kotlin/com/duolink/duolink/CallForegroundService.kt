package com.duolink.duolink

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.app.Person
import androidx.core.content.ContextCompat

/**
 * Keeps ongoing 1:1 WebRTC audio/video calls alive while backgrounded or screen-locked.
 * Only binds microphone/camera FGS types when those runtime permissions have been granted.
 */
class CallForegroundService : Service() {
    companion object {
        const val CHANNEL_ONGOING_ID = "duolink_ongoing_calls"
        const val CHANNEL_INCOMING_ID = "duolink_incoming_calls"
        const val ONGOING_NOTIFICATION_ID = 4101
        const val INCOMING_NOTIFICATION_ID = 4102

        const val EXTRA_CALL_ID = "extra_call_id"
        const val EXTRA_PARTNER_NAME = "extra_partner_name"
        const val EXTRA_IS_VIDEO = "extra_is_video"
        const val ACTION_STOP = "com.duolink.duolink.ACTION_STOP_CALL_SERVICE"

        fun ensureChannels(context: Context) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
            val manager = context.getSystemService(NotificationManager::class.java) ?: return

            if (manager.getNotificationChannel(CHANNEL_ONGOING_ID) == null) {
                val ongoing = NotificationChannel(
                    CHANNEL_ONGOING_ID,
                    "Active Calls",
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = "Ongoing private voice or video call"
                    setShowBadge(false)
                }
                manager.createNotificationChannel(ongoing)
            }

            if (manager.getNotificationChannel(CHANNEL_INCOMING_ID) == null) {
                val incoming = NotificationChannel(
                    CHANNEL_INCOMING_ID,
                    "Incoming Calls",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "High-priority ring alerts for incoming DuoLink calls"
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                    enableVibration(true)
                }
                manager.createNotificationChannel(incoming)
            }
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
            return START_NOT_STICKY
        }

        ensureChannels(this)
        val partnerName = intent?.getStringExtra(EXTRA_PARTNER_NAME) ?: "Partner"
        val isVideo = intent?.getBooleanExtra(EXTRA_IS_VIDEO, false) ?: false

        val openAppIntent = Intent(this, MainActivity::class.java).apply {
            this.flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentIntent = PendingIntent.getActivity(
            this,
            0,
            openAppIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val stopIntent = Intent(this, CallForegroundService::class.java).apply {
            action = ACTION_STOP
        }
        val hangUpIntent = PendingIntent.getService(
            this,
            1,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val caller = Person.Builder().setName(partnerName).build()
        val notification = NotificationCompat.Builder(this, CHANNEL_ONGOING_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("DuoLink")
            .setContentText(
                if (isVideo) "Ongoing video call with $partnerName" else "Ongoing voice call with $partnerName"
            )
            .setOngoing(true)
            .setContentIntent(contentIntent)
            .setStyle(NotificationCompat.CallStyle.forOngoingCall(caller, hangUpIntent))
            .build()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            var fgsType = 0
            val hasMic = ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.RECORD_AUDIO
            ) == PackageManager.PERMISSION_GRANTED
            val hasCam = ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.CAMERA
            ) == PackageManager.PERMISSION_GRANTED

            if (hasMic) {
                fgsType = fgsType or ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
            }
            if (isVideo && hasCam) {
                fgsType = fgsType or ServiceInfo.FOREGROUND_SERVICE_TYPE_CAMERA
            }
            if (fgsType == 0) {
                fgsType = ServiceInfo.FOREGROUND_SERVICE_TYPE_PHONE_CALL
            }
            startForeground(ONGOING_NOTIFICATION_ID, notification, fgsType)
        } else {
            startForeground(ONGOING_NOTIFICATION_ID, notification)
        }

        return START_NOT_STICKY
    }
}
