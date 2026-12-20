package org.affi.access;

import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.accessibility.AccessibilityNodeInfo;

import java.util.Locale;

/** Text on the screen: read all of it, select / copy / paste / write, tap a button, flip a switch.
 *  Never works inside banking/wallet/password apps and never touches password boxes. */
public class AffiText {

    private static AccessibilityNodeInfo root() {
        if (AffiAccess.instance == null) return null;
        try {
            return AffiAccess.instance.getRootInActiveWindow();
        } catch (Exception e) {
            return null;
        }
    }

    public static boolean on() {
        return AffiAccess.instance != null;
    }

    public static boolean blocked() {
        return AffiDo.isPrivate(AffiAccess.currentPkg());
    }

    // ------------------------------------------------------------ read
    /** All visible text on the screen, top to bottom, one piece per line. */
    public static String allText() {
        if (blocked()) return "";
        AccessibilityNodeInfo r = root();
        if (r == null) return "";
        StringBuilder sb = new StringBuilder();
        walk(r, sb, 0);
        String t = sb.toString().trim();
        return t.length() > 20000 ? t.substring(0, 20000) : t;
    }

    private static void walk(AccessibilityNodeInfo n, StringBuilder sb, int depth) {
        if (n == null || depth > 60) return;
        if (n.isPassword()) return;
        if (!n.isVisibleToUser()) return;
        CharSequence t = n.getText();
        if (t == null || t.length() == 0) t = n.getContentDescription();
        if (t != null) {
            String s = t.toString().trim();
            if (s.length() > 0) sb.append(s).append('\n');
        }
        for (int i = 0; i < n.getChildCount(); i++) walk(n.getChild(i), sb, depth + 1);
    }

    private static String textOf(AccessibilityNodeInfo n) {
        CharSequence t = n.getText();
        if (t == null || t.length() == 0) t = n.getContentDescription();
        return t == null ? "" : t.toString();
    }

    private static AccessibilityNodeInfo find(AccessibilityNodeInfo n, String q, int depth) {
        if (n == null || depth > 60) return null;
        if (!n.isPassword() && n.isVisibleToUser()) {
            String s = textOf(n).toLowerCase(Locale.ROOT);
            if (s.length() > 0 && s.contains(q)) return n;
        }
        for (int i = 0; i < n.getChildCount(); i++) {
            AccessibilityNodeInfo r = find(n.getChild(i), q, depth + 1);
            if (r != null) return r;
        }
        return null;
    }

    // ------------------------------------------------------------ select / copy / paste / write
    /** Marks (selects) the words q inside the text on screen. */
    public static String select(String q) {
        if (blocked()) return "private";
        AccessibilityNodeInfo r = root();
        if (r == null) return "off";
        String low = q.toLowerCase(Locale.ROOT).trim();
        AccessibilityNodeInfo n = find(r, low, 0);
        if (n == null) return "not found";
        String s = textOf(n);
        int start = s.toLowerCase(Locale.ROOT).indexOf(low);
        Bundle b = new Bundle();
        b.putInt(AccessibilityNodeInfo.ACTION_ARGUMENT_SELECTION_START_INT, Math.max(0, start));
        b.putInt(AccessibilityNodeInfo.ACTION_ARGUMENT_SELECTION_END_INT,
                start >= 0 ? start + low.length() : s.length());
        boolean ok = n.performAction(AccessibilityNodeInfo.ACTION_SET_SELECTION, b);
        if (!ok) ok = n.performAction(AccessibilityNodeInfo.ACTION_LONG_CLICK);
        return ok ? "ok" : "failed";
    }

    /** Copies q (the whole text piece that has it), or everything on screen when q is empty. */
    public static String copy(String q) {
        if (blocked()) return "private";
        String text;
        if (q == null || q.trim().isEmpty()) {
            text = allText();
        } else {
            AccessibilityNodeInfo r = root();
            if (r == null) return "off";
            AccessibilityNodeInfo n = find(r, q.toLowerCase(Locale.ROOT).trim(), 0);
            text = n == null ? "" : textOf(n);
        }
        if (text.isEmpty()) return "not found";
        setClip(text);
        return "ok";
    }

    public static void setClip(final String text) {
        if (AffiAccess.instance == null) return;
        new Handler(Looper.getMainLooper()).post(new Runnable() {
            @Override
            public void run() {
                try {
                    ClipboardManager cm = (ClipboardManager) AffiAccess.instance
                            .getSystemService(Context.CLIPBOARD_SERVICE);
                    cm.setPrimaryClip(ClipData.newPlainText("ShutUp", text));
                } catch (Exception e) { }
            }
        });
    }

    private static AccessibilityNodeInfo editable(AccessibilityNodeInfo n, int depth) {
        if (n == null || depth > 60) return null;
        if (n.isEditable()) return n;
        for (int i = 0; i < n.getChildCount(); i++) {
            AccessibilityNodeInfo r = editable(n.getChild(i), depth + 1);
            if (r != null) return r;
        }
        return null;
    }

    private static AccessibilityNodeInfo box() {
        AccessibilityNodeInfo r = root();
        if (r == null) return null;
        AccessibilityNodeInfo b = r.findFocus(AccessibilityNodeInfo.FOCUS_INPUT);
        if (b == null || !b.isEditable()) b = editable(r, 0);
        return b;
    }

    /** Pastes the clipboard into the text box on screen. */
    public static String paste() {
        if (blocked()) return "private";
        AccessibilityNodeInfo b = box();
        if (b == null) return "no box";
        if (b.isPassword()) return "password";
        b.performAction(AccessibilityNodeInfo.ACTION_FOCUS);
        return b.performAction(AccessibilityNodeInfo.ACTION_PASTE) ? "ok" : "failed";
    }

    /** Writes text into the box on screen (adds after what is already there). */
    public static String write(String text, boolean replace) {
        if (blocked()) return "private";
        AccessibilityNodeInfo b = box();
        if (b == null) return "no box";
        if (b.isPassword()) return "password";
        b.performAction(AccessibilityNodeInfo.ACTION_FOCUS);
        String old = replace ? "" : textOf(b);
        try {
            if (!replace && android.os.Build.VERSION.SDK_INT >= 26 && b.getHintText() != null
                    && old.equals(b.getHintText().toString())) old = "";
        } catch (Exception e) { }
        String full = old.isEmpty() ? text : old + " " + text;
        Bundle a = new Bundle();
        a.putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, full);
        return b.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, a) ? "ok" : "failed";
    }

    // ------------------------------------------------------------ buttons and switches
    /** Taps the first thing on screen whose text is q (exact first, then 'contains'). */
    public static String tap(String q) {
        if (blocked()) return "private";
        AccessibilityNodeInfo r = root();
        if (r == null) return "off";
        String low = q.toLowerCase(Locale.ROOT).trim();
        AccessibilityNodeInfo n = exact(r, low, 0);
        if (n == null) n = find(r, low, 0);
        if (n == null) return "not found";
        AccessibilityNodeInfo c = n;
        for (int i = 0; i < 6 && c != null && !c.isClickable(); i++) c = c.getParent();
        if (c == null) c = n;
        return c.performAction(AccessibilityNodeInfo.ACTION_CLICK) ? "ok" : "failed";
    }

    private static AccessibilityNodeInfo exact(AccessibilityNodeInfo n, String q, int depth) {
        if (n == null || depth > 60) return null;
        if (n.isVisibleToUser() && textOf(n).toLowerCase(Locale.ROOT).trim().equals(q)) return n;
        for (int i = 0; i < n.getChildCount(); i++) {
            AccessibilityNodeInfo r = exact(n.getChild(i), q, depth + 1);
            if (r != null) return r;
        }
        return null;
    }

    private static AccessibilityNodeInfo checkable(AccessibilityNodeInfo n, int depth) {
        if (n == null || depth > 60) return null;
        if (n.isCheckable() && n.isVisibleToUser()) return n;
        for (int i = 0; i < n.getChildCount(); i++) {
            AccessibilityNodeInfo r = checkable(n.getChild(i), depth + 1);
            if (r != null) return r;
        }
        return null;
    }

    /** Flips the first switch on the screen to on/off. Returns "on"/"off"/"same"/"not found". */
    public static String setSwitch(boolean wantOn) {
        AccessibilityNodeInfo r = root();
        if (r == null) return "off-access";
        AccessibilityNodeInfo s = checkable(r, 0);
        if (s == null) return "not found";
        if (s.isChecked() == wantOn) return "same";
        AccessibilityNodeInfo c = s;
        for (int i = 0; i < 6 && c != null && !c.isClickable(); i++) c = c.getParent();
        if (c == null) c = s;
        c.performAction(AccessibilityNodeInfo.ACTION_CLICK);
        return wantOn ? "on" : "off";
    }
}
