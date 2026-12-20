package org.affi.access;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Build;

/**
 * Phone restarted (or ShutUp updated): start ShutUp's background ear again.
 * Android 14+ does not let a microphone service start straight from boot, so there
 * a small notification "ShutUp tayyar hai" is shown; one tap starts it.
 * The setting "bg" (saved by Python via setBg) turns this on/off.
 */
public class AffiBoot extends BroadcastReceiver {

    private static final String PREF = "affi_boot";

    public static void setBg(Context c, boolean on) {
        try {
            c.getSharedPreferences(PREF, 0).edit().putBoolean("bg", on).apply();
        } catch (Exception ignored) { }
    }

    @Override
    public void onReceive(Context c, Intent intent) {
        String a = intent == null ? "" : String.valueOf(intent.getAction());
        SharedPreferences p = c.getSharedPreferences(PREF, 0);
        if (!p.getBoolean("bg", true)) return;
        if (a.endsWith("RESTART_EAR")) {
            try { AffiEar.start(c); } catch (Exception ignored) { }
            return;
        }
        if (Build.VERSION.SDK_INT < 34) {
            try { AffiEar.start(c); return; } catch (Exception ignored) { }
        }
        note(c);
    }

    private static void note(Context c) {
        try {
            NotificationManager nm = (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
            String ch = "affi_boot";
            Notification.Builder b;
            if (Build.VERSION.SDK_INT >= 26) {
                nm.createNotificationChannel(new NotificationChannel(ch, "ShutUp start",
                        NotificationManager.IMPORTANCE_DEFAULT));
                b = new Notification.Builder(c, ch);
            } else {
                b = new Notification.Builder(c);
            }
            Intent open = c.getPackageManager().getLaunchIntentForPackage(c.getPackageName());
            if (open != null) {
                int fl = PendingIntent.FLAG_UPDATE_CURRENT;
                if (Build.VERSION.SDK_INT >= 23) fl |= PendingIntent.FLAG_IMMUTABLE;
                b.setContentIntent(PendingIntent.getActivity(c, 1, open, fl));
            }
            b.setContentTitle("ShutUp tayyar hai")
             .setContentText("Tap karein - ShutUp background mein sunna shuru kar degi")
             .setSmallIcon(c.getApplicationInfo().icon)
             .setAutoCancel(true);
            nm.notify(7072, b.build());
        } catch (Exception ignored) { }
    }
}
