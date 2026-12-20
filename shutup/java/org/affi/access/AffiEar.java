package org.affi.access;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ServiceInfo;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import android.os.PowerManager;
import android.speech.RecognitionListener;
import android.speech.RecognizerIntent;
import android.speech.SpeechRecognizer;

import java.util.ArrayList;

/**
 * AFFI's "ear" while the screen is OFF (phone not locked) or another app is open.
 * It is a foreground service (a small notification shows it is running), so
 * Android lets it keep using the mic. It only listens for "AFFI" (or, while
 * AFFI is still awake, any talk), then wakes the screen, opens AFFI and hands
 * over what was said. While AFFI is open on screen it stays quiet, because the
 * app's own mic is used then.
 */
public class AffiEar extends Service {

    public static AffiEar instance;
    private static volatile boolean listening = false;   // true only while AFFI is NOT on screen
    private static volatile String lang = "en-IN";
    private static volatile long awakeUntil = 0;
    private static volatile String pending = "";
    public static volatile String lastHeard = "";

    private static final String[] WAKE = {
        "affi", "afi", "aafi", "affee", "afee", "aafee", "affie", "afie", "effie", "effy",
        "alfie", "affy", "iffy", "coffee", "kofi", "i feel", "a fee", "i fee", "hey fee",
        "آفی", "افی", "عافی", "عفی", "آفے", "افے", "ایفی", "آفي", "افي", "عافي",
        "अफी", "अफ़ी", "आफी", "आफ़ी", "एफी"
    };

    private final Handler handler = new Handler(Looper.getMainLooper());
    private SpeechRecognizer rec;
    private boolean running = false;
    private int fails = 0;

    // ---------------- called from Python ----------------
    public static void start(Context ctx) {
        try {
            Intent it = new Intent(ctx, AffiEar.class);
            if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(it);
            else ctx.startService(it);
        } catch (Exception ignored) { }
    }

    public static void stop(Context ctx) {
        try { ctx.stopService(new Intent(ctx, AffiEar.class)); } catch (Exception ignored) { }
    }

    public static void setLang(String l) { if (l != null && l.length() > 1) lang = l; }

    public static void setAwakeUntil(long ms) { awakeUntil = ms; }

    /** true = AFFI is not on screen, so the ear should listen. */
    public static void setListening(final boolean on) {
        listening = on;
        final AffiEar e = instance;
        if (e == null) return;
        e.handler.post(new Runnable() {
            public void run() {
                if (on) e.listenSoon(400);
                else e.stopRec();
            }
        });
    }

    public static boolean isRunning() { return instance != null; }

    /** What was said while the screen was off (empty if nothing). Clears it. */
    public static String takePending() {
        String p = pending;
        pending = "";
        return p;
    }

    // ---------------- service ----------------
    @Override
    public void onCreate() {
        super.onCreate();
        instance = this;
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        try {
            Notification n = buildNote();
            if (Build.VERSION.SDK_INT >= 29) {
                startForeground(7071, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE);
            } else {
                startForeground(7071, n);
            }
        } catch (Exception e) {
            lastHeard = "ear start error: " + e.getMessage();
        }
        if (listening) listenSoon(500);
        return START_STICKY;
    }

    private Notification buildNote() {
        String ch = "affi_ear";
        NotificationManager nm = (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
        Notification.Builder b;
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationChannel c = new NotificationChannel(ch, "AFFI listening",
                    NotificationManager.IMPORTANCE_LOW);
            c.setShowBadge(false);
            nm.createNotificationChannel(c);
            b = new Notification.Builder(this, ch);
        } else {
            b = new Notification.Builder(this);
        }
        PendingIntent pi = null;
        try {
            Intent open = getPackageManager().getLaunchIntentForPackage(getPackageName());
            if (open != null) {
                int fl = PendingIntent.FLAG_UPDATE_CURRENT;
                if (Build.VERSION.SDK_INT >= 23) fl |= PendingIntent.FLAG_IMMUTABLE;
                pi = PendingIntent.getActivity(this, 0, open, fl);
            }
        } catch (Exception ignored) { }
        b.setContentTitle("ShutUp - AFFI sun rahi hai")
         .setContentText("Screen band ho tab bhi 'AFFI' bolein")
         .setSmallIcon(getApplicationInfo().icon)
         .setOngoing(true);
        if (pi != null) b.setContentIntent(pi);
        return b.build();
    }

    // swiped away from recents (some phones like Oppo/Xiaomi kill the service): ask
    // the boot receiver to start it again in 2 seconds
    @Override
    public void onTaskRemoved(Intent rootIntent) {
        try {
            Intent it = new Intent(this, AffiBoot.class).setAction("org.affi.RESTART_EAR");
            int fl = PendingIntent.FLAG_UPDATE_CURRENT;
            if (Build.VERSION.SDK_INT >= 23) fl |= PendingIntent.FLAG_IMMUTABLE;
            PendingIntent pi = PendingIntent.getBroadcast(this, 3, it, fl);
            android.app.AlarmManager am = (android.app.AlarmManager) getSystemService(Context.ALARM_SERVICE);
            am.set(android.app.AlarmManager.RTC_WAKEUP, System.currentTimeMillis() + 2000, pi);
        } catch (Exception ignored) { }
        super.onTaskRemoved(rootIntent);
    }

    @Override
    public void onDestroy() {
        stopRec();
        instance = null;
        super.onDestroy();
    }

    @Override
    public IBinder onBind(Intent intent) { return null; }

    // ---------------- listening loop ----------------
    private void listenSoon(long ms) {
        handler.removeCallbacksAndMessages(null);
        handler.postDelayed(new Runnable() {
            public void run() { listenNow(); }
        }, ms);
    }

    private void stopRec() {
        handler.removeCallbacksAndMessages(null);
        running = false;
        if (rec != null) {
            try { rec.cancel(); } catch (Exception ignored) { }
            try { rec.destroy(); } catch (Exception ignored) { }
            rec = null;
        }
    }

    private void listenNow() {
        if (!listening || running) return;
        try {
            if (rec == null) {
                if (!SpeechRecognizer.isRecognitionAvailable(this)) return;
                rec = SpeechRecognizer.createSpeechRecognizer(this);
                rec.setRecognitionListener(new Ear());
            }
            Intent it = new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH);
            it.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                    RecognizerIntent.LANGUAGE_MODEL_FREE_FORM);
            it.putExtra(RecognizerIntent.EXTRA_LANGUAGE, lang);
            it.putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 5);
            it.putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, getPackageName());
            // listen for many languages at the same time
            it.putExtra("android.speech.extra.EXTRA_ADDITIONAL_LANGUAGES", new String[] {
                "ur-PK", "hi-IN", "en-IN", "en-US", "pa-IN", "ps-AF", "fa-IR", "ar-SA",
                "bn-IN", "sd-IN", "tr-TR", "es-ES", "fr-FR", "de-DE", "ru-RU", "zh-CN" });
            ArrayList<String> many = new ArrayList<String>();
            many.add("ur-PK"); many.add("hi-IN"); many.add("en-IN"); many.add("en-US");
            it.putExtra("android.speech.extra.ENABLE_LANGUAGE_DETECTION", true);
            it.putStringArrayListExtra("android.speech.extra.LANGUAGE_DETECTION_ALLOWED_LANGUAGES", many);
            it.putExtra("android.speech.extra.ENABLE_LANGUAGE_SWITCH", "balanced");
            it.putStringArrayListExtra("android.speech.extra.LANGUAGE_SWITCH_ALLOWED_LANGUAGES", many);
            if (Build.VERSION.SDK_INT >= 33) {
                ArrayList<String> bias = new ArrayList<String>();
                bias.add("AFFI"); bias.add("Affi"); bias.add("آفی");
                it.putStringArrayListExtra(RecognizerIntent.EXTRA_BIASING_STRINGS, bias);
            }
            running = true;
            rec.startListening(it);
        } catch (Exception e) {
            running = false;
            lastHeard = "ear error: " + e.getMessage();
            stopRec();
            listenSoon(3000);
        }
    }

    public static String wakeRest(String text) {
        if (text == null) return null;
        String low = text.toLowerCase().trim();
        for (String w : WAKE) {
            int i = (" " + low + " ").indexOf(" " + w);
            if (i >= 0 && i <= 12) {          // near the start of what was said
                int end = Math.min(low.length(), i + w.length());
                return text.trim().substring(end).replaceAll("^[\\s,.!?،]+", "");
            }
        }
        return null;
    }

    private void heard(ArrayList<String> all) {
        running = false;
        if (all == null || all.isEmpty()) { listenSoon(250); return; }
        boolean awake = System.currentTimeMillis() < awakeUntil;
        String chosen = null;
        for (String m : all) {
            if (wakeRest(m) != null) { chosen = m; break; }
        }
        if (chosen == null && awake) chosen = all.get(0);
        lastHeard = all.get(0);
        if (chosen == null || chosen.trim().length() == 0) { listenSoon(250); return; }
        pending = chosen;
        listening = false;            // AFFI takes over now
        stopRec();
        wakeScreenAndOpen();
    }

    private void wakeScreenAndOpen() {
        try {
            PowerManager pm = (PowerManager) getSystemService(POWER_SERVICE);
            @SuppressWarnings("deprecation")
            PowerManager.WakeLock wl = pm.newWakeLock(PowerManager.SCREEN_BRIGHT_WAKE_LOCK
                    | PowerManager.ACQUIRE_CAUSES_WAKEUP, "affi:wake");
            wl.acquire(5000);
        } catch (Exception ignored) { }
        try {
            Intent it = getPackageManager().getLaunchIntentForPackage(getPackageName());
            if (it != null) {
                it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_REORDER_TO_FRONT
                        | Intent.FLAG_ACTIVITY_SINGLE_TOP);
                it.putExtra("affi_mic", true);
                startActivity(it);
            }
        } catch (Exception e) {
            lastHeard = "open error: " + e.getMessage();
        }
    }

    private class Ear implements RecognitionListener {
        public void onReadyForSpeech(Bundle b) { fails = 0; }
        public void onBeginningOfSpeech() { }
        public void onRmsChanged(float v) { }
        public void onBufferReceived(byte[] b) { }
        public void onEndOfSpeech() { }
        public void onPartialResults(Bundle b) { }
        public void onEvent(int t, Bundle b) { }

        public void onError(int code) {
            running = false;
            if (code == 5 || code == 8 || code == 11) {
                fails++;
                stopRec();
                listenSoon(Math.min(10000, 800L * fails));
            } else if (code == 9) {
                listening = false;          // no mic permission: stop
            } else {
                listenSoon(code == 6 || code == 7 ? 200 : 1500);
            }
        }

        public void onResults(Bundle b) {
            ArrayList<String> m = null;
            try { m = b.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION); }
            catch (Exception ignored) { }
            heard(m);
        }
    }
}
