package org.affi.access;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.SharedPreferences;
import android.content.pm.ResolveInfo;
import android.graphics.Color;
import android.graphics.PixelFormat;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.os.Build;
import android.provider.Settings;
import android.view.Gravity;
import android.view.View;
import android.view.WindowManager;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;

import java.security.MessageDigest;
import java.util.HashMap;
import java.util.HashSet;
import java.util.Set;

/**
 * ShutUp App Lock. Uses the ShutUp Accessibility service: when a locked app comes on
 * screen, a full-screen PIN pad (accessibility overlay) covers it until the right PIN.
 * An unlocked app stays open for 5 minutes or until the screen turns off.
 * ShutUp, phone/dialer, emergency, Settings, the home screen and the keyboard are never locked.
 */
public class AffiLock {

    private static final long OPEN_MS = 5 * 60 * 1000L;
    private static final HashMap<String, Long> unlocked = new HashMap<>();
    private static View overlay;
    private static String overlayPkg = "";
    private static boolean receiverOn = false;

    private static final String[] NEVER = {
            "com.android.settings", "com.android.systemui", "android",
            "com.android.dialer", "com.google.android.dialer", "com.samsung.android.dialer",
            "com.android.phone", "com.android.server.telecom", "com.samsung.android.incallui",
            "com.android.incallui", "com.android.emergency", "com.google.android.apps.safetyhub",
            "com.android.permissioncontroller", "com.google.android.permissioncontroller",
            "com.android.packageinstaller", "com.google.android.packageinstaller",
            "com.termux", "com.android.vending.billing"
    };

    private static SharedPreferences p(Context c) {
        return c.getApplicationContext().getSharedPreferences("affi_lock", Context.MODE_PRIVATE);
    }

    // ------------------------------------------------------------------ PIN
    private static String hash(String s) {
        try {
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            byte[] b = md.digest(("shutup-lock:" + s).getBytes("UTF-8"));
            StringBuilder sb = new StringBuilder();
            for (byte x : b) sb.append(String.format("%02x", x));
            return sb.toString();
        } catch (Exception e) {
            return "";
        }
    }

    public static boolean hasPin(Context c) {
        return p(c).getString("pin", "").length() > 0;
    }

    public static void setPin(Context c, String pin) {
        p(c).edit().putString("pin", hash(pin)).apply();
    }

    public static boolean checkPin(Context c, String pin) {
        String h = p(c).getString("pin", "");
        return h.length() > 0 && h.equals(hash(pin));
    }

    // ------------------------------------------------------------------ list
    public static String lockedCsv(Context c) {
        return p(c).getString("apps", "");
    }

    private static Set<String> locked(Context c) {
        Set<String> s = new HashSet<>();
        for (String x : lockedCsv(c).split(",")) if (x.trim().length() > 0) s.add(x.trim());
        return s;
    }

    private static void save(Context c, Set<String> s) {
        StringBuilder sb = new StringBuilder();
        for (String x : s) { if (sb.length() > 0) sb.append(','); sb.append(x); }
        p(c).edit().putString("apps", sb.toString()).apply();
    }

    /** Lock these packages (comma separated). Returns how many are locked now. */
    public static int lock(Context c, String csv) {
        Set<String> s = locked(c);
        for (String x : csv.split(",")) {
            x = x.trim();
            if (x.length() > 0 && !exempt(c, x)) s.add(x);
        }
        save(c, s);
        p(c).edit().putBoolean("on", true).apply();
        return s.size();
    }

    public static int unlock(Context c, String csv) {
        Set<String> s = locked(c);
        for (String x : csv.split(",")) s.remove(x.trim());
        save(c, s);
        return s.size();
    }

    public static void clearAll(Context c) {
        save(c, new HashSet<String>());
        p(c).edit().putBoolean("on", false).apply();
        hide(c);
    }

    public static boolean isOn(Context c) {
        return p(c).getBoolean("on", false) && lockedCsv(c).length() > 0;
    }

    public static boolean exempt(Context c, String pkg) {
        if (pkg == null || pkg.length() == 0) return true;
        if (pkg.equals(c.getPackageName())) return true;
        for (String n : NEVER) if (n.equals(pkg)) return true;
        if (pkg.contains("inputmethod") || pkg.contains("keyboard") || pkg.contains("launcher")) return true;
        try {
            String ime = Settings.Secure.getString(c.getContentResolver(), "default_input_method");
            if (ime != null && ime.startsWith(pkg + "/")) return true;
        } catch (Throwable ignored) { }
        try {
            Intent home = new Intent(Intent.ACTION_MAIN);
            home.addCategory(Intent.CATEGORY_HOME);
            ResolveInfo ri = c.getPackageManager().resolveActivity(home, 0);
            if (ri != null && ri.activityInfo != null && pkg.equals(ri.activityInfo.packageName)) return true;
        } catch (Throwable ignored) { }
        return false;
    }

    // ------------------------------------------------------------------ events
    public static void ensureReceiver(final Context svc) {
        if (receiverOn) return;
        try {
            BroadcastReceiver r = new BroadcastReceiver() {
                @Override
                public void onReceive(Context c, Intent i) {
                    synchronized (unlocked) { unlocked.clear(); }
                }
            };
            IntentFilter f = new IntentFilter(Intent.ACTION_SCREEN_OFF);
            if (Build.VERSION.SDK_INT >= 33) svc.registerReceiver(r, f, 2 /* RECEIVER_EXPORTED */);
            else svc.registerReceiver(r, f);
            receiverOn = true;
        } catch (Throwable ignored) { }
    }

    /** Called by AffiAccess for every new window. */
    public static void onWindow(AffiAccess svc, String pkg) {
        try {
            if (pkg == null) return;
            if (pkg.equals(svc.getPackageName()) || pkg.equals("com.android.systemui")) return;
            if (overlay != null && !pkg.equals(overlayPkg)) {
                // he left the locked app (home button, another app): remove the lock screen
                hide(svc);
            }
            if (!isOn(svc) || exempt(svc, pkg) || !locked(svc).contains(pkg)) return;
            Long until;
            synchronized (unlocked) { until = unlocked.get(pkg); }
            if (until != null && until > System.currentTimeMillis()) return;
            if (overlay != null) return;
            show(svc, pkg);
        } catch (Throwable ignored) { }
    }

    // ------------------------------------------------------------------ lock screen
    private static String label(Context c, String pkg) {
        try {
            return c.getPackageManager().getApplicationLabel(
                    c.getPackageManager().getApplicationInfo(pkg, 0)).toString();
        } catch (Throwable e) {
            return pkg;
        }
    }

    private static int dp(Context c, int v) {
        return (int) (v * c.getResources().getDisplayMetrics().density + 0.5f);
    }

    public static void hide(Context c) {
        try {
            if (overlay != null) {
                WindowManager wm = (WindowManager) c.getSystemService(Context.WINDOW_SERVICE);
                wm.removeView(overlay);
            }
        } catch (Throwable ignored) { }
        overlay = null;
        overlayPkg = "";
    }

    private static Button key(final Context c, String t, int color) {
        Button b = new Button(c);
        b.setText(t);
        b.setTextSize(24);
        b.setTextColor(Color.WHITE);
        b.setAllCaps(false);
        GradientDrawable g = new GradientDrawable();
        g.setShape(GradientDrawable.OVAL);
        g.setColor(color);
        g.setStroke(dp(c, 1), 0x5533FFAA);
        b.setBackground(g);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(dp(c, 72), dp(c, 72));
        lp.setMargins(dp(c, 10), dp(c, 8), dp(c, 10), dp(c, 8));
        b.setLayoutParams(lp);
        return b;
    }

    private static void show(final AffiAccess svc, final String pkg) {
        final Context c = svc;
        final StringBuilder typed = new StringBuilder();

        LinearLayout root = new LinearLayout(c);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setGravity(Gravity.CENTER_HORIZONTAL);
        root.setBackgroundColor(0xF20A0F1E);
        root.setPadding(dp(c, 20), dp(c, 70), dp(c, 20), dp(c, 30));
        root.setClickable(true);

        TextView lockIcon = new TextView(c);
        lockIcon.setText("\uD83D\uDD12");
        lockIcon.setTextSize(44);
        lockIcon.setGravity(Gravity.CENTER);
        root.addView(lockIcon);

        TextView title = new TextView(c);
        title.setText(label(c, pkg) + " locked hai");
        title.setTextSize(20);
        title.setTypeface(Typeface.DEFAULT_BOLD);
        title.setTextColor(0xFF33FFAA);
        title.setGravity(Gravity.CENTER);
        root.addView(title);

        TextView sub = new TextView(c);
        sub.setText("ShutUp PIN daalein");
        sub.setTextSize(14);
        sub.setTextColor(0xFFB0BEC5);
        sub.setGravity(Gravity.CENTER);
        sub.setPadding(0, dp(c, 6), 0, dp(c, 10));
        root.addView(sub);

        final TextView dots = new TextView(c);
        dots.setTextSize(30);
        dots.setTextColor(Color.WHITE);
        dots.setGravity(Gravity.CENTER);
        dots.setText(" ");
        dots.setPadding(0, 0, 0, dp(c, 14));
        root.addView(dots);

        String[][] rows = {{"1", "2", "3"}, {"4", "5", "6"}, {"7", "8", "9"}, {"<", "0", "OK"}};
        for (String[] r : rows) {
            LinearLayout row = new LinearLayout(c);
            row.setOrientation(LinearLayout.HORIZONTAL);
            row.setGravity(Gravity.CENTER);
            for (final String k : r) {
                int col = k.equals("OK") ? 0xFF0E8F5A : (k.equals("<") ? 0xFF37474F : 0xFF1B2638);
                Button b = key(c, k, col);
                b.setOnClickListener(new View.OnClickListener() {
                    @Override
                    public void onClick(View v) {
                        if (k.equals("<")) {
                            if (typed.length() > 0) typed.setLength(typed.length() - 1);
                        } else if (k.equals("OK")) {
                            if (checkPin(c, typed.toString())) {
                                synchronized (unlocked) { unlocked.put(pkg, System.currentTimeMillis() + OPEN_MS); }
                                hide(c);
                                return;
                            }
                            typed.setLength(0);
                            dots.setText("Ghalat PIN");
                            return;
                        } else if (typed.length() < 8) {
                            typed.append(k);
                        }
                        StringBuilder d = new StringBuilder();
                        for (int i = 0; i < typed.length(); i++) d.append("\u25CF ");
                        dots.setText(d.length() == 0 ? " " : d.toString().trim());
                    }
                });
                row.addView(b);
            }
            root.addView(row);
        }

        Button home = new Button(c);
        home.setText("Wapas (Home)");
        home.setAllCaps(false);
        home.setTextColor(0xFFB0BEC5);
        home.setBackgroundColor(Color.TRANSPARENT);
        home.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                hide(c);
                try { svc.performGlobalAction(android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_HOME); }
                catch (Throwable ignored) { }
            }
        });
        root.addView(home);

        int type = Build.VERSION.SDK_INT >= 22
                ? WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY
                : WindowManager.LayoutParams.TYPE_SYSTEM_ALERT;
        WindowManager.LayoutParams lp = new WindowManager.LayoutParams(
                WindowManager.LayoutParams.MATCH_PARENT, WindowManager.LayoutParams.MATCH_PARENT, type,
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN | WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
                PixelFormat.TRANSLUCENT);
        lp.gravity = Gravity.TOP | Gravity.START;
        try {
            WindowManager wm = (WindowManager) c.getSystemService(Context.WINDOW_SERVICE);
            wm.addView(root, lp);
            overlay = root;
            overlayPkg = pkg;
        } catch (Throwable e) {
            overlay = null;
            overlayPkg = "";
        }
    }
}
