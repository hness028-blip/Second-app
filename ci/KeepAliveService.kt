package com.shutup.second

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager

/** Keeps the room voice running with the app in the background, so your ID stays on the mic. */
class KeepAliveService : Service() {
    private var lock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // restarted by Android after the app was closed (no intent): there is no room any more - stop, free the mic
        if (intent == null) {
            stopSelf()
            return START_NOT_STICKY
        }
        if (intent.action == "EXIT_ROOM") {
            // Exit from the notification: leave the seat + voice, free the mic, close the notification
            MainActivity.exitRoom()
            try { if (Build.VERSION.SDK_INT >= 24) stopForeground(STOP_FOREGROUND_REMOVE) else stopForeground(true) } catch (e: Exception) { }
            stopSelf()
            return START_NOT_STICKY
        }
        val nm = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26) {
            nm.createNotificationChannel(NotificationChannel("room", "Room voice", NotificationManager.IMPORTANCE_LOW))
        }
        val open = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val exit = PendingIntent.getService(
            this, 1, Intent(this, KeepAliveService::class.java).setAction("EXIT_ROOM"),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, "room") else Notification.Builder(this)
        val n = b.setContentTitle("AFFI Voice Chat")
            .setContentText("You are in a room - tap to go back, or Exit to leave the mic")
            .setSmallIcon(android.R.drawable.ic_btn_speak_now) // plain mic; a full-colour app icon shows as a blank square here
            .setContentIntent(open)
            .setOngoing(true)
            .addAction(Notification.Action.Builder(null as android.graphics.drawable.Icon?, "Exit room", exit).build())
            .build()
        try {
            if (Build.VERSION.SDK_INT >= 30) {
                // my mic is open: "microphone" too, so I am still heard with the app minimized (only where the manifest has it:
                // Play wants its own video for that permission, see MainActivity.bgMic)
                val mic = intent.getBooleanExtra("mic", false) && MainActivity.bgMic(this)
                startForeground(7, n, if (mic) ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK or ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
                    else ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
            } else {
                startForeground(7, n)
            }
        } catch (e: Exception) {
            try { startForeground(7, n) } catch (e2: Exception) { }
        }
        if (lock == null) {
            val pm = getSystemService(POWER_SERVICE) as PowerManager
            lock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "second:room").apply { acquire(48L * 3600 * 1000) }
        }
        return START_NOT_STICKY
    }

    // app swiped away from recent apps: the room is gone, so let go of the mic too
    override fun onTaskRemoved(rootIntent: Intent?) {
        // tell the app first: it takes my ID off the mic and out of the room list at once (owner 21 Dec:
        // IDs stayed on the mics after the app was cleared), then the service stops a moment later
        try { MainActivity.exitRoom() } catch (e: Exception) { }
        android.os.Handler(android.os.Looper.getMainLooper()).postDelayed({
            try { if (Build.VERSION.SDK_INT >= 24) stopForeground(STOP_FOREGROUND_REMOVE) else stopForeground(true) } catch (e: Exception) { }
            stopSelf()
        }, 2500)
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        try { lock?.release() } catch (e: Exception) { }
        lock = null
        super.onDestroy()
    }
}
