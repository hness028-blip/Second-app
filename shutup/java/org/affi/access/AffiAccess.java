package org.affi.access;

import android.accessibilityservice.AccessibilityService;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.PixelFormat;
import android.graphics.drawable.GradientDrawable;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.view.WindowManager;
import android.widget.TextView;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.accessibility.AccessibilityEvent;
import android.view.accessibility.AccessibilityNodeInfo;

import java.util.ArrayList;
import java.util.List;

/**
 * AFFI's helper that can press buttons and type inside other apps.
 * The user must turn it on: Settings > Accessibility > AFFI.
 * Python sends steps like "wait:2000\ntype:ls\nenter\nclick:Send\nback".
 */
public class AffiAccess extends AccessibilityService {

    public static AffiAccess instance;
    public static String lastResult = "";
    private final Handler handler = new Handler(Looper.getMainLooper());

    private TextView bubble;
    private WindowManager.LayoutParams bubbleLp;

    @Override
    protected void onServiceConnected() {
        super.onServiceConnected();
        instance = this;
        if (prefs().getBoolean("bubble", true)) showBubbleNow();
        AffiLock.ensureReceiver(this);
    }

    @Override
    public boolean onUnbind(Intent intent) {
        hideBubbleNow();
        instance = null;
        return super.onUnbind(intent);
    }

    // ---------------- floating mic bubble (over every app) ----------------
    // Tap it from YouTube, WhatsApp... -> AFFI comes back and listens.
    private SharedPreferences prefs() {
        return getSharedPreferences("affi_access", Context.MODE_PRIVATE);
    }

    public static boolean setBubble(final boolean on) {
        if (instance == null) return false;
        instance.prefs().edit().putBoolean("bubble", on).apply();
        instance.handler.post(new Runnable() {
            @Override
            public void run() {
                if (on) instance.showBubbleNow(); else instance.hideBubbleNow();
            }
        });
        return true;
    }

    private int dp(int v) {
        return (int) (v * getResources().getDisplayMetrics().density + 0.5f);
    }

    private void showBubbleNow() {
        if (bubble != null) return;
        try {
            final WindowManager wm = (WindowManager) getSystemService(WINDOW_SERVICE);
            bubble = new TextView(this);
            bubble.setText("AFFI");
            bubble.setTextColor(0xFFFFFFFF);
            bubble.setTextSize(11);
            bubble.setGravity(Gravity.CENTER);
            GradientDrawable bg = new GradientDrawable(GradientDrawable.Orientation.TL_BR,
                    new int[]{0xEE33BFFF, 0xEE8A5CF5});
            bg.setShape(GradientDrawable.OVAL);
            bg.setStroke(dp(2), 0x88FFFFFF);
            bubble.setBackground(bg);
            bubble.setAlpha(0.85f);
            bubbleLp = new WindowManager.LayoutParams(dp(54), dp(54),
                    WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
                    WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE
                            | WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
                    PixelFormat.TRANSLUCENT);
            bubbleLp.gravity = Gravity.TOP | Gravity.START;
            bubbleLp.x = prefs().getInt("bx", dp(8));
            bubbleLp.y = prefs().getInt("by", dp(300));
            bubble.setOnTouchListener(new View.OnTouchListener() {
                float sx, sy; int ox, oy; boolean moved;
                @Override
                public boolean onTouch(View v, MotionEvent e) {
                    switch (e.getAction()) {
                        case MotionEvent.ACTION_DOWN:
                            sx = e.getRawX(); sy = e.getRawY();
                            ox = bubbleLp.x; oy = bubbleLp.y; moved = false;
                            return true;
                        case MotionEvent.ACTION_MOVE:
                            int dx = (int) (e.getRawX() - sx), dy = (int) (e.getRawY() - sy);
                            if (Math.abs(dx) > dp(6) || Math.abs(dy) > dp(6)) moved = true;
                            bubbleLp.x = ox + dx; bubbleLp.y = oy + dy;
                            try { wm.updateViewLayout(bubble, bubbleLp); } catch (Exception ignored) { }
                            return true;
                        case MotionEvent.ACTION_UP:
                            if (moved) {
                                prefs().edit().putInt("bx", bubbleLp.x).putInt("by", bubbleLp.y).apply();
                            } else {
                                openAffiAndListen();
                            }
                            return true;
                    }
                    return false;
                }
            });
            wm.addView(bubble, bubbleLp);
        } catch (Exception e) {
            lastResult = "bubble error: " + e.getMessage();
            bubble = null;
        }
    }

    private void hideBubbleNow() {
        if (bubble == null) return;
        try {
            ((WindowManager) getSystemService(WINDOW_SERVICE)).removeView(bubble);
        } catch (Exception ignored) { }
        bubble = null;
    }

    private void openAffiAndListen() {
        try {
            Intent it = getPackageManager().getLaunchIntentForPackage(getPackageName());
            if (it == null) return;
            it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_REORDER_TO_FRONT
                    | Intent.FLAG_ACTIVITY_SINGLE_TOP);
            it.putExtra("affi_mic", true);
            startActivity(it);
        } catch (Exception e) {
            lastResult = "open error: " + e.getMessage();
        }
    }

    @Override
    public void onAccessibilityEvent(AccessibilityEvent event) {
        try {
            if (event != null && event.getEventType() == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED
                    && event.getPackageName() != null) {
                AffiLock.onWindow(this, event.getPackageName().toString());
            }
        } catch (Throwable ignored) { }
        try {
            if (event == null || event.getEventType() != AccessibilityEvent.TYPE_NOTIFICATION_STATE_CHANGED) return;
            CharSequence pkgCs = event.getPackageName();
            String pkg = pkgCs == null ? "" : pkgCs.toString();
            if (pkg.equals(getPackageName()) || pkg.equals("android") || pkg.equals("com.android.systemui")) return;
            String title = "", text = "";
            android.os.Parcelable p = event.getParcelableData();
            if (p instanceof android.app.Notification) {
                android.app.Notification n = (android.app.Notification) p;
                if ((n.flags & android.app.Notification.FLAG_ONGOING_EVENT) != 0) return;
                Bundle ex = n.extras;
                if (ex != null) {
                    CharSequence t = ex.getCharSequence("android.title");
                    CharSequence b = ex.getCharSequence("android.bigText");
                    if (b == null) b = ex.getCharSequence("android.text");
                    title = t == null ? "" : t.toString();
                    text = b == null ? "" : b.toString();
                }
            }
            if (text.length() == 0) {
                StringBuilder sb = new StringBuilder();
                for (CharSequence c : event.getText()) { if (c != null) sb.append(c).append(' '); }
                text = sb.toString().trim();
            }
            if (title.length() == 0 && text.length() == 0) return;
            org.json.JSONObject o = new org.json.JSONObject();
            o.put("pkg", pkg);
            o.put("title", title);
            o.put("text", text.length() > 400 ? text.substring(0, 400) : text);
            o.put("at", System.currentTimeMillis());
            synchronized (NOTES) {
                NOTES.add(o.toString());
                while (NOTES.size() > 80) NOTES.remove(0);
            }
        } catch (Throwable ignored) { }
    }

    private static final List<String> NOTES = new ArrayList<>();

    /** Notifications seen since `sinceMs`, as a JSON array string (newest last). */
    public static String notesSince(long sinceMs) {
        org.json.JSONArray a = new org.json.JSONArray();
        synchronized (NOTES) {
            for (String s : NOTES) {
                try {
                    org.json.JSONObject o = new org.json.JSONObject(s);
                    if (o.optLong("at", 0) > sinceMs) a.put(o);
                } catch (Throwable ignored) { }
            }
        }
        return a.toString();
    }

    @Override
    public void onInterrupt() { }

    // ---------------- called from Python ----------------
    public static boolean isOn() {
        return instance != null;
    }

    /** Run steps one after another (works even while AFFI is in the background). */
    public static boolean run(String steps) {
        if (instance == null) return false;
        String[] list = steps.split("\n");
        instance.runFrom(list, 0);
        return true;
    }

    private int clickTries = 0;

    private void runFrom(final String[] list, final int i) {
        if (i >= list.length) return;
        String s = list[i].trim();
        long wait = 400;
        try {
            if (s.startsWith("wait:")) {
                wait = Long.parseLong(s.substring(5).trim());
            } else if (s.startsWith("click:")) {
                // event-driven: try again every 150 ms (up to 3 s) until the button shows up
                if (clickText(s.substring(6).trim())) {
                    lastResult = "ok";
                    clickTries = 0;
                } else if (clickTries++ < 20) {
                    handler.postDelayed(new Runnable() {
                        @Override
                        public void run() { runFrom(list, i); }
                    }, 150);
                    return;
                } else {
                    lastResult = "not found";
                    clickTries = 0;
                }
                wait = 250;
            } else if (s.startsWith("type:")) {
                lastResult = typeText(s.substring(5)) ? "ok" : "no text box";
            } else if (s.equals("enter")) {
                pressEnter();
            } else if (s.equals("back")) {
                performGlobalAction(GLOBAL_ACTION_BACK);
            } else if (s.equals("home")) {
                performGlobalAction(GLOBAL_ACTION_HOME);
            } else if (s.equals("recents")) {
                performGlobalAction(GLOBAL_ACTION_RECENTS);
            } else if (s.equals("notifications")) {
                performGlobalAction(GLOBAL_ACTION_NOTIFICATIONS);
            } else if (s.equals("quicksettings")) {
                performGlobalAction(GLOBAL_ACTION_QUICK_SETTINGS);
            } else if (s.equals("lock") && Build.VERSION.SDK_INT >= 28) {
                performGlobalAction(GLOBAL_ACTION_LOCK_SCREEN);
            } else if (s.equals("screenshot") && Build.VERSION.SDK_INT >= 28) {
                performGlobalAction(GLOBAL_ACTION_TAKE_SCREENSHOT);
            } else if (s.equals("termpaste")) {
                lastResult = termPaste() ? "ok" : "no terminal";
            } else if (s.equals("scrolldown")) {
                if (!swipe(0.5f, 0.75f, 0.5f, 0.28f)) scroll(true);
            } else if (s.equals("scrollup")) {
                if (!swipe(0.5f, 0.28f, 0.5f, 0.75f)) scroll(false);
            } else if (s.equals("swipeleft")) {
                swipe(0.85f, 0.5f, 0.15f, 0.5f);
            } else if (s.equals("swiperight")) {
                swipe(0.15f, 0.5f, 0.85f, 0.5f);
            }
        } catch (Exception e) {
            lastResult = "error: " + e.getMessage();
        }
        handler.postDelayed(new Runnable() {
            @Override
            public void run() { runFrom(list, i + 1); }
        }, wait);
    }

    /** Text written on the screen right now (to read it out). */
    public static String screenText() {
        if (instance == null) return "";
        AccessibilityNodeInfo root = instance.getRootInActiveWindow();
        if (root == null) return "";
        StringBuilder sb = new StringBuilder();
        collect(root, sb, 0);
        String t = sb.toString().trim();
        return t.length() > 3000 ? t.substring(0, 3000) : t;
    }

    private static void collect(AccessibilityNodeInfo n, StringBuilder sb, int depth) {
        if (n == null || depth > 40 || sb.length() > 3000) return;
        CharSequence t = n.getText();
        if (t == null) t = n.getContentDescription();
        if (t != null && t.length() > 0) sb.append(t).append("\n");
        for (int i = 0; i < n.getChildCount(); i++) collect(n.getChild(i), sb, depth + 1);
    }

    // ---------------- actions ----------------
    private boolean clickText(String text) {
        AccessibilityNodeInfo root = getRootInActiveWindow();
        if (root == null) return false;
        List<AccessibilityNodeInfo> found = root.findAccessibilityNodeInfosByText(text);
        if (found == null || found.isEmpty()) {
            found = new ArrayList<>();
            findByDesc(root, text.toLowerCase(), found, 0);
        }
        if (found.isEmpty()) findById(root, text.toLowerCase().replace(" ", "_"), found, 0);
        for (AccessibilityNodeInfo n : found) {
            AccessibilityNodeInfo c = n;
            while (c != null && !c.isClickable()) c = c.getParent();
            if (c != null && c.performAction(AccessibilityNodeInfo.ACTION_CLICK)) return true;
        }
        return false;
    }

    private void findByDesc(AccessibilityNodeInfo n, String want, List<AccessibilityNodeInfo> out, int depth) {
        if (n == null || depth > 40) return;
        CharSequence d = n.getContentDescription();
        if (d != null && d.toString().toLowerCase().contains(want)) out.add(n);
        for (int i = 0; i < n.getChildCount(); i++) findByDesc(n.getChild(i), want, out, depth + 1);
    }

    private void findById(AccessibilityNodeInfo n, String want, List<AccessibilityNodeInfo> out, int depth) {
        if (n == null || depth > 40) return;
        String id = n.getViewIdResourceName();
        if (id != null && id.toLowerCase().contains(want)) out.add(n);
        for (int i = 0; i < n.getChildCount(); i++) findById(n.getChild(i), want, out, depth + 1);
    }

    private AccessibilityNodeInfo findEditable(AccessibilityNodeInfo n, int depth) {
        if (n == null || depth > 40) return null;
        if (n.isEditable()) return n;
        for (int i = 0; i < n.getChildCount(); i++) {
            AccessibilityNodeInfo r = findEditable(n.getChild(i), depth + 1);
            if (r != null) return r;
        }
        return null;
    }

    private AccessibilityNodeInfo inputBox() {
        AccessibilityNodeInfo root = getRootInActiveWindow();
        if (root == null) return null;
        AccessibilityNodeInfo box = root.findFocus(AccessibilityNodeInfo.FOCUS_INPUT);
        if (box == null || !box.isEditable()) box = findEditable(root, 0);
        return box;
    }

    private boolean typeText(String text) {
        AccessibilityNodeInfo box = inputBox();
        if (box == null || box.isPassword()) return false;   // never types into password boxes
        box.performAction(AccessibilityNodeInfo.ACTION_FOCUS);
        String full = text;
        Bundle b = new Bundle();
        b.putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, full);
        return box.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, b);
    }

    /** Termux: long-press its terminal and tap "Paste" (the command is on the clipboard). */
    private boolean termPaste() {
        AccessibilityNodeInfo root = getRootInActiveWindow();
        if (root == null) return false;
        AccessibilityNodeInfo t = findClass(root, "TerminalView", 0);
        if (t == null) t = root.findFocus(AccessibilityNodeInfo.FOCUS_INPUT);
        if (t == null) return false;
        if (t.performAction(AccessibilityNodeInfo.ACTION_PASTE)) return true;
        t.performAction(AccessibilityNodeInfo.ACTION_LONG_CLICK);
        handler.postDelayed(new Runnable() {
            @Override
            public void run() { clickText("Paste"); }
        }, 700);
        return true;
    }

    private AccessibilityNodeInfo findClass(AccessibilityNodeInfo n, String cls, int depth) {
        if (n == null || depth > 40) return null;
        CharSequence c = n.getClassName();
        if (c != null && c.toString().contains(cls)) return n;
        for (int i = 0; i < n.getChildCount(); i++) {
            AccessibilityNodeInfo r = findClass(n.getChild(i), cls, depth + 1);
            if (r != null) return r;
        }
        return null;
    }

    private void pressEnter() {
        AccessibilityNodeInfo box = inputBox();
        if (box != null && Build.VERSION.SDK_INT >= 30) {
            if (box.performAction(AccessibilityNodeInfo.AccessibilityAction.ACTION_IME_ENTER.getId())) return;
        }
        // no Enter key: try a Send / Search / Go button instead
        for (String w : new String[]{"Send", "Search", "Go", "Enter", "OK"}) {
            if (clickText(w)) return;
        }
    }

    /** A finger swipe on the screen (fractions of the screen size). Needs canPerformGestures. */
    private boolean swipe(float x1, float y1, float x2, float y2) {
        if (Build.VERSION.SDK_INT < 24) return false;
        try {
            android.util.DisplayMetrics dm = getResources().getDisplayMetrics();
            android.graphics.Path path = new android.graphics.Path();
            path.moveTo(x1 * dm.widthPixels, y1 * dm.heightPixels);
            path.lineTo(x2 * dm.widthPixels, y2 * dm.heightPixels);
            android.accessibilityservice.GestureDescription g = new android.accessibilityservice.GestureDescription.Builder()
                    .addStroke(new android.accessibilityservice.GestureDescription.StrokeDescription(path, 0, 280))
                    .build();
            return dispatchGesture(g, null, null);
        } catch (Exception e) {
            return false;
        }
    }

    private void scroll(boolean down) {
        AccessibilityNodeInfo root = getRootInActiveWindow();
        AccessibilityNodeInfo s = findScrollable(root, 0);
        if (s != null) s.performAction(down ? AccessibilityNodeInfo.ACTION_SCROLL_FORWARD
                                            : AccessibilityNodeInfo.ACTION_SCROLL_BACKWARD);
    }

    private AccessibilityNodeInfo findScrollable(AccessibilityNodeInfo n, int depth) {
        if (n == null || depth > 40) return null;
        if (n.isScrollable()) return n;
        for (int i = 0; i < n.getChildCount(); i++) {
            AccessibilityNodeInfo r = findScrollable(n.getChild(i), depth + 1);
            if (r != null) return r;
        }
        return null;
    }

    /** Package of the app on screen now ("" if unknown). */
    public static String currentPkg() {
        try {
            AccessibilityNodeInfo r = instance == null ? null : instance.getRootInActiveWindow();
            return r == null || r.getPackageName() == null ? "" : r.getPackageName().toString();
        } catch (Exception e) { return ""; }
    }

    /** Tap the n-th item (1 = first) of the list on screen, e.g. the 2nd email. */
    public static boolean tapItem(final int n) {
        if (instance == null) return false;
        AccessibilityNodeInfo root = instance.getRootInActiveWindow();
        if (root == null) return false;
        AccessibilityNodeInfo list = instance.findScrollable(root, 0);
        if (list == null) list = root;
        List<AccessibilityNodeInfo> items = new ArrayList<>();
        for (int i = 0; i < list.getChildCount(); i++) {
            AccessibilityNodeInfo c = list.getChild(i);
            if (c == null) continue;
            if (c.isClickable()) items.add(c);
            else {
                for (int j = 0; j < c.getChildCount(); j++) {
                    AccessibilityNodeInfo g = c.getChild(j);
                    if (g != null && g.isClickable()) { items.add(g); break; }
                }
            }
        }
        if (n < 1 || n > items.size()) return false;
        return items.get(n - 1).performAction(AccessibilityNodeInfo.ACTION_CLICK);
    }
}
