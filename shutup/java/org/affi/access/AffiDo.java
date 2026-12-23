package org.affi.access;

import android.app.PendingIntent;
import android.app.SearchManager;
import android.content.BroadcastReceiver;
import android.content.IntentFilter;
import android.os.Bundle;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.content.pm.ResolveInfo;
import android.database.Cursor;
import android.hardware.camera2.CameraManager;
import android.media.AudioManager;
import android.net.Uri;
import android.os.Handler;
import android.os.Looper;
import android.provider.AlarmClock;
import android.provider.ContactsContract;
import android.provider.Settings;
import android.telephony.SmsManager;

import org.json.JSONObject;

import java.util.List;
import java.util.Locale;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Phone jobs done straight from Java, so they work while AFFI is in the
 * background (YouTube or any other app on screen). Gemini Live calls the
 * phone_action tool; AffiLive hands it here and sends back the result text.
 */
public class AffiDo {
    public static Context app;                      // set from Python once
    private static final Handler main = new Handler(Looper.getMainLooper());

    public static void setContext(Context c) {
        if (c != null) app = c.getApplicationContext();
    }

    private static Context ctx() {
        if (AffiAccess.instance != null) return AffiAccess.instance;   // may start activities from background
        if (AffiEar.instance != null) return AffiEar.instance;
        return app;
    }

    // ---- Play Store guard: it opens only when he really asked, and never again and again ----
    private static final String STORE = "com.android.vending";
    private static long lastStore = 0;

    /** True when these words really name the Play Store ("play" alone does not). */
    public static boolean namesStore(String t) {
        if (t == null) return false;
        String l = t.toLowerCase(Locale.ROOT);
        for (String w : new String[]{"play store", "playstore", "play stor", "plestore", "google play", "play console",
                "ple stor", "\u0938\u094d\u091f\u094b\u0930", "\u0633\u0679\u0648\u0631"})
            if (l.contains(w)) return true;
        return l.trim().equals("store");
    }

    /** True when he asked for the Play Store, an install or a download. */
    public static boolean asksStore(String t) {
        if (namesStore(t)) return true;
        String l = t == null ? "" : t.toLowerCase(Locale.ROOT);
        for (String w : new String[]{"install", "instal", "download", "\u0907\u0902\u0938\u094d\u091f\u0949\u0932",
                "\u0907\u0928\u094d\u0938\u094d\u091f\u0949\u0932", "\u0921\u093e\u0909\u0928\u0932\u094b\u0921",
                "\u0627\u0646\u0633\u0679\u0627\u0644", "\u0688\u0627\u0624\u0646 \u0644\u0648\u0688",
                "\u0688\u0627\u0624\u0646\u0644\u0648\u0688"})
            if (l.contains(w)) return true;
        return false;
    }

    private static boolean isStore(Intent it) {
        String d = it.getDataString() == null ? "" : it.getDataString().toLowerCase(Locale.ROOT);
        return STORE.equals(it.getPackage()) || d.startsWith("market:") || d.contains("play.google.com/store")
                || (it.getComponent() != null && STORE.equals(it.getComponent().getPackageName()));
    }

    /** False when the Play Store was opened a moment ago (one request = one opening). */
    private static synchronized boolean storeTurn() {
        long now = System.currentTimeMillis();
        if (now - lastStore < 6000) return false;
        lastStore = now;
        return true;
    }

    private static boolean start(Intent it) {
        if (isStore(it) && !storeTurn()) return true;      // already open: don't open it again
        try {
            it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            ctx().startActivity(it);
            return true;
        } catch (Exception e) {
            return false;
        }
    }

    private static String s(JSONObject a, String k) { return a.optString(k, "").trim(); }

    private static String steps(String st) {
        if (AffiAccess.instance == null) return "Accessibility (AFFI) on nahi hai - Settings > Accessibility > AFFI on karein";
        AffiAccess.run(st);
        return "done";
    }

    // banking / money / password apps: AFFI keeps away from these
    private static final String[] PRIVATE = {"bank", "pay", "wallet", "jazzcash", "easypaisa",
            "sadapay", "nayapay", "upaisa", "hbl", "meezan", "alfalah", "ubl", "mcb", "konnect",
            "finja", "binance", "crypto", "trust", "metamask", "password", "authenticator",
            "lastpass", "bitwarden", "1password", "keepass", "vault", "paypal", "wise", "payoneer",
            "paytm", "phonepe", "gpay", "com.google.android.apps.nbu.paisa"};

    public static boolean isPrivate(String pkgOrName) {
        String p = pkgOrName == null ? "" : pkgOrName.toLowerCase(Locale.ROOT);
        if (p.isEmpty()) return false;
        for (String w : PRIVATE) if (p.contains(w)) return true;
        return false;
    }

    private static final String NO = "Ye banking/password app hai - is mein AFFI kuch nahi karti.";

    /** Runs one phone_action; returns a short result for Gemini. */
    public static String run(JSONObject a) {
        String k = s(a, "a").toLowerCase(Locale.ROOT);
        if (!agentOn && !k.equals("open_app"))
            return "Phone ke kaam (agent) aap ke plan mein nahi hain.";
        if ((k.equals("click") || k.equals("type") || k.equals("read_screen") || k.equals("tap_item")
                || k.equals("app_search") || k.equals("scroll_down") || k.equals("scroll_up")
                || k.equals("screenshot")) && isPrivate(AffiAccess.currentPkg())) return NO;
        try {
            switch (k) {
                case "open_app": return openApp(s(a, "name"));
                case "close_app": return steps("home");
                case "home": return steps("home");
                case "back": return steps("back");
                case "recents": return steps("recents");
                case "notifications": return steps("notifications");
                case "scroll_down": case "scrolldown": return steps("scrolldown");
                case "scroll_up": case "scrollup": return steps("scrollup");
                case "screenshot": return steps("screenshot");
                case "lock": return steps("lock");
                case "click": return steps("click:" + s(a, "text"));
                case "type": return steps("type:" + s(a, "text") + "\nwait:300\nenter");
                case "read_screen": {
                    String t = AffiAccess.screenText();
                    return t.isEmpty() ? "screen nahi parh saki (Accessibility on karein)" : t;
                }
                case "tap_item": case "open_item": {
                    if (AffiAccess.instance == null) return "Accessibility (AFFI) on nahi hai";
                    final int n = Math.max(1, a.optInt("count", a.optInt("n", 1)));
                    return AffiAccess.tapItem(n) ? "item " + n + " khol diya" : "item " + n + " screen par nahi mila";
                }
                case "app_search": return appSearch(s(a, "q").isEmpty() ? s(a, "text") : s(a, "q"));
                case "youtube": return youtube(s(a, "q"));
                case "search": return web(s(a, "q"));
                case "maps": return maps(s(a, "q"));
                case "play_store": return url("market://search?q=" + Uri.encode(s(a, "q")));
                case "url": return url(s(a, "q").startsWith("http") ? s(a, "q") : "https://" + s(a, "q"));
                case "call": return call(s(a, "to"));
                case "sms": return sms(s(a, "to"), s(a, "text"));
                case "message": return message(s(a, "name"), s(a, "to"), s(a, "text"));
                case "email": return email(s(a, "to"), s(a, "subject"), s(a, "text"), a.optBoolean("send", true));
                case "whatsapp": return whatsapp(s(a, "to"), s(a, "text"));
                case "alarm": return alarm(a.optInt("hour", 7), a.optInt("minute", 0), s(a, "label"));
                case "timer": return timer(a.optInt("seconds", 60), s(a, "label"));
                case "torch": return torch(a.optBoolean("on", true));
                case "volume": return volume(s(a, "level"));
                case "settings": return settings(s(a, "page"));
                default: return "PY";          // not known here: Python does it
            }
        } catch (Exception e) {
            return "failed: " + e.getMessage();
        }
    }

    // ---------------- apps ----------------
    private static String norm(String x) {
        return x == null ? "" : x.toLowerCase(Locale.ROOT).replaceAll("[^a-z0-9\\u0600-\\u06ff\\u0900-\\u097f]", "");
    }

    // owner's plan control (set from Python): which apps this user may open, and
    // whether phone jobs (agent) are allowed at all. "*" = all apps.
    public static volatile String allowApps = "*";
    public static volatile boolean agentOn = true;

    public static boolean appAllowed(String nameOrPkg) {
        String al = allowApps == null ? "*" : allowApps.trim();
        if (al.equals("*") || al.isEmpty()) return true;
        String n = norm(nameOrPkg);
        for (String w : al.split(",")) {
            String x = norm(w);
            if (!x.isEmpty() && (n.contains(x) || x.contains(n))) return true;
        }
        return false;
    }

    public static String openApp(String name) { return openApp(name, false); }

    /** homeFirst: leave the app in front (Home) just before opening - only when the app was really found. */
    public static String openApp(String name, boolean homeFirst) {
        Context c = ctx();
        if (c == null) return "failed: no context";
        String want = norm(name);
        if (want.isEmpty()) return "app ka naam nahi mila";
        if (!appAllowed(name)) return "Is app ki ijazat aap ke plan mein nahi hai.";
        PackageManager pm = c.getPackageManager();
        Intent main = new Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER);
        List<ResolveInfo> all = pm.queryIntentActivities(main, 0);
        ResolveInfo best = null;
        int bestScore = 0;
        for (ResolveInfo r : all) {
            String label = norm(String.valueOf(r.loadLabel(pm)));
            String pkg = r.activityInfo.packageName.toLowerCase(Locale.ROOT);
            int sc = 0;
            if (pkg.equals(STORE) && !namesStore(name)) continue;   // "play karo" is not the Play Store
            // strict: short or partial words used to match Google's package (com.google...) and open Google
            if (label.equals(want)) sc = 100;
            else if (want.length() >= 3 && label.startsWith(want)) sc = 80;
            else if (want.length() >= 4 && label.contains(want)) sc = 60;
            else if (want.contains(label) && label.length() >= 4) sc = 50;
            else if (want.length() >= 5 && !want.equals("google") && !want.equals("android")
                    && pkg.substring(pkg.lastIndexOf('.') + 1).startsWith(want)) sc = 40;
            else sc = similar(label, want);
            if (sc > bestScore) { bestScore = sc; best = r; }
        }
        if (best == null || bestScore < 35) return "'" + name + "' naam ki app phone mein nahi mili";
        if (isPrivate(best.activityInfo.packageName) || isPrivate(String.valueOf(best.loadLabel(pm)))) return NO;
        Intent it = new Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER);
        it.setComponent(new ComponentName(best.activityInfo.packageName, best.activityInfo.name));
        it.addFlags(Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED);
        if (homeFirst) {
            AffiAccess.run("home");
            try { Thread.sleep(450); } catch (Exception ignored) { }
        }
        return start(it) ? "opened " + best.loadLabel(pm) : "open nahi ho saki";
    }

    private static int similar(String a, String b) {           // edit distance -> 0..45
        if (a.isEmpty() || b.isEmpty()) return 0;
        int[][] d = new int[a.length() + 1][b.length() + 1];
        for (int i = 0; i <= a.length(); i++) d[i][0] = i;
        for (int j = 0; j <= b.length(); j++) d[0][j] = j;
        for (int i = 1; i <= a.length(); i++)
            for (int j = 1; j <= b.length(); j++)
                d[i][j] = Math.min(Math.min(d[i - 1][j] + 1, d[i][j - 1] + 1),
                        d[i - 1][j - 1] + (a.charAt(i - 1) == b.charAt(j - 1) ? 0 : 1));
        int dist = d[a.length()][b.length()];
        int len = Math.max(a.length(), b.length());
        return dist * 4 <= len ? 45 - dist * 5 : 0;
    }

    // ---------------- search ----------------
    private static String youtube(String q) {
        // results page inside the YouTube app (ACTION_SEARCH often opens only the home page)
        Intent it = new Intent(Intent.ACTION_VIEW,
                Uri.parse("https://www.youtube.com/results?search_query=" + Uri.encode(q)));
        it.setPackage("com.google.android.youtube");
        if (start(it)) return "YouTube par search kiya: " + q;
        return url("https://www.youtube.com/results?search_query=" + Uri.encode(q));
    }

    private static String web(String q) {
        int site = findSite(q);
        if (site >= 0) {
            String rest = withoutSite(site, q).replaceAll("(?i)\\b(pe|par|per|mein|me|on|in|search|karo|kar)\\b", " ")
                    .replaceAll("\\s+", " ").trim();
            if (rest.length() > 0) return searchOn(site, rest);
        }
        if (url("https://www.google.com/search?q=" + Uri.encode(q)).equals("opened"))
            return "Google par search kiya: " + q;
        Intent it = new Intent(Intent.ACTION_WEB_SEARCH);
        it.putExtra(SearchManager.QUERY, q);
        return start(it) ? "Google par search kiya: " + q : "search nahi khula";
    }

    private static String maps(String q) {
        return start(new Intent(Intent.ACTION_VIEW, Uri.parse("geo:0,0?q=" + Uri.encode(q))))
                ? "map khola: " + q : url("https://www.google.com/maps/search/" + Uri.encode(q));
    }

    private static final String MAPS = "com.google.android.apps.maps";

    /** Google Maps: gas stations around where he is now. */
    static boolean gasStations() {
        Intent it = new Intent(Intent.ACTION_VIEW, Uri.parse("geo:0,0?q=" + Uri.encode("gas stations")));
        it.setPackage(MAPS);
        return start(it);
    }

    /** Google Maps: start turn-by-turn navigation. */
    static boolean navigate(String dest) {
        Intent it = new Intent(Intent.ACTION_VIEW, Uri.parse("google.navigation:q=" + Uri.encode(dest)));
        it.setPackage(MAPS);
        return start(it);
    }

    private static String url(String u) {
        return start(new Intent(Intent.ACTION_VIEW, Uri.parse(u))) ? "opened" : "open nahi hua";
    }

    // ---------------- search in a named app / site ("play store pe X search karo") ----------------
    // names he may say (English, Roman, Hindi, Urdu) | app package | search link (%s = words) or a special kind
    public static final String[][] SITES = {
        {"play store,playstore,play stor,plestore,google play,प्ले स्टोर,प्लेस्टोर,पले स्टोर,پلے سٹور,پلے اسٹور,پلے سٹور,پلےسٹور",
            "com.android.vending", "market"},
        {"youtube,you tube,yutub,यूट्यूब,यूटूब,یوٹیوب,یو ٹیوب", "com.google.android.youtube",
            "https://www.youtube.com/results?search_query=%s"},
        {"aliexpress,ali express,अलीएक्सप्रेस,علی ایکسپریس", "com.alibaba.aliexpresshd",
            "https://www.aliexpress.com/wholesale?SearchText=%s"},
        {"alibaba,ali baba,अलीबाबा,अली बाबा,علی بابا,علیبابا", "com.alibaba.intl.android.apps.poseidon",
            "https://www.alibaba.com/trade/search?SearchText=%s"},
        {"daraz,daraaz,दराज़,दराज,دراز", "com.daraz.android", "https://www.daraz.pk/catalog/?q=%s"},
        {"amazon,amezon,अमेज़न,अमेजन,ایمازون,امیزون", "com.amazon.mShop.android.shopping",
            "https://www.amazon.com/s?k=%s"},
        {"flipkart,फ्लिपकार्ट,فلپ کارٹ", "com.flipkart.android", "https://www.flipkart.com/search?q=%s"},
        {"temu,टेमू,ٹیمو", "com.einnovation.temu", "https://www.temu.com/search_result.html?search_key=%s"},
        {"shein,शीन,شین", "com.zzkko", "https://www.shein.com/pdsearch/%s/"},
        {"olx,ओएलएक्स,او ایل ایکس", "com.olx.pk", "https://www.olx.com.pk/items/q-%s"},
        {"tiktok,tik tok,टिकटॉक,टिक टॉक,ٹک ٹاک,ٹکٹاک", "com.zhiliaoapp.musically",
            "https://www.tiktok.com/search?q=%s"},
        {"facebook,fb,फेसबुक,فیس بک,فیسبک", "com.facebook.katana", "https://www.facebook.com/search/top?q=%s"},
        {"instagram,insta,इंस्टाग्राम,इंस्टा,انسٹاگرام,انسٹا", "com.instagram.android", "app"},
        {"whatsapp,whats app,व्हाट्सएप,व्हाट्सऐप,واٹس ایپ,واٹساپ", "com.whatsapp", "app"},
        {"spotify,स्पॉटिफाई,سپوٹیفائی", "com.spotify.music", "spotify"},
        {"pinterest,पिंटरेस्ट,پنٹرسٹ", "com.pinterest", "https://www.pinterest.com/search/pins/?q=%s"},
        {"twitter,ट्विटर,ٹویٹر", "com.twitter.android", "https://x.com/search?q=%s"},
        {"wikipedia,विकिपीडिया,وکی پیڈیا", "org.wikipedia", "https://en.wikipedia.org/w/index.php?search=%s"},
        {"netflix,नेटफ्लिक्स,نیٹ فلکس", "com.netflix.mediaclient", "https://www.netflix.com/search?q=%s"},
        {"google maps,maps,map,मैप्स,मैप,میپس,میپ,نقشہ", "com.google.android.apps.maps", "geo"},
    };

    /** Which site/app he named in his sentence (-1 = none). */
    public static int findSite(String low) {
        if (low == null) return -1;
        String t = " " + low.toLowerCase(Locale.ROOT).replaceAll("[.,!?\u0964\u061f]", " ").replaceAll("\\s+", " ") + " ";
        int best = -1, bestLen = 0;
        for (int i = 0; i < SITES.length; i++)
            for (String n : SITES[i][0].split(","))
                if (n.length() > bestLen && t.contains(" " + n + " ")) { best = i; bestLen = n.length(); }
        return best;
    }

    /** His words without the site's own name. */
    public static String withoutSite(int site, String low) {
        String t = " " + low.toLowerCase(Locale.ROOT).replaceAll("[.,!?\u0964\u061f]", " ").replaceAll("\\s+", " ") + " ";
        if (site < 0) return t.trim();
        String[] ns = SITES[site][0].split(",");
        java.util.Arrays.sort(ns, new java.util.Comparator<String>() {
            public int compare(String a, String b) { return b.length() - a.length(); }
        });
        for (String n : ns) t = t.replace(" " + n + " ", " ");
        return t.replaceAll("\\s+", " ").trim();
    }

    public static String siteName(int site) {
        String n = SITES[site][0].split(",")[0];
        return n.substring(0, 1).toUpperCase(Locale.ROOT) + n.substring(1);
    }

    private static boolean installed(String pkg) {
        try { ctx().getPackageManager().getPackageInfo(pkg, 0); return true; } catch (Throwable e) { return false; }
    }

    /** Opens the search for q inside that app (or its website when the app isn't on the phone). */
    public static String searchOn(int site, String q) {
        if (site < 0 || site >= SITES.length) return web(q);
        String pkg = SITES[site][1], how = SITES[site][2], nm = siteName(site);
        String e = Uri.encode(q);
        if (how.equals("market")) {
            Intent it = new Intent(Intent.ACTION_VIEW, Uri.parse("market://search?q=" + e + "&c=apps"));
            it.setPackage(pkg);
            if (start(it)) return "Play Store mein search kiya: " + q;
            return url("https://play.google.com/store/search?q=" + e + "&c=apps").equals("opened")
                    ? "Play Store (website) mein search kiya: " + q : "Play Store nahi khula";
        }
        if (how.equals("geo")) {
            Intent it = new Intent(Intent.ACTION_VIEW, Uri.parse("geo:0,0?q=" + e));
            it.setPackage(pkg);
            if (start(it) || start(new Intent(Intent.ACTION_VIEW, Uri.parse("geo:0,0?q=" + e))))
                return "Maps mein dhoonda: " + q;
            return url("https://www.google.com/maps/search/" + e).equals("opened") ? "Maps mein dhoonda: " + q : "Maps nahi khula";
        }
        if (how.equals("spotify")) {
            Intent it = new Intent(Intent.ACTION_VIEW, Uri.parse("spotify:search:" + e));
            if (start(it)) return "Spotify mein search kiya: " + q;
            return url("https://open.spotify.com/search/" + e).equals("opened") ? "Spotify mein search kiya: " + q : "Spotify nahi khula";
        }
        if (how.startsWith("http")) {
            String link = how.replace("%s", e);
            if (installed(pkg)) {
                Intent it = new Intent(Intent.ACTION_VIEW, Uri.parse(link));
                it.setPackage(pkg);
                if (start(it)) return nm + " app mein search kiya: " + q;
            }
            if (!installed(pkg) && url(link).equals("opened")) return nm + " (website) mein search kiya: " + q;
        }
        // the app is there but takes no link (WhatsApp, Instagram ...): open it, tap its search, type
        if (installed(pkg)) {
            Intent it = ctx().getPackageManager().getLaunchIntentForPackage(pkg);
            if (it != null && start(it)) {
                try { Thread.sleep(2500); } catch (Exception ignored) { }
                if (AffiAccess.instance == null) return nm + " khol di, lekin search ke liye Accessibility (ShutUp) on karni hogi";
                AffiAccess.run("click:Search\nwait:700\ntype:" + q + "\nwait:300\nenter");
                return nm + " mein search kiya: " + q;
            }
        }
        if (how.startsWith("http") && url(how.replace("%s", e)).equals("opened")) return nm + " (website) mein search kiya: " + q;
        return nm + " phone mein nahi mili";
    }

    /** Search inside whatever app is on screen: tap its search, type, enter. */
    private static String appSearch(String q) {
        if (AffiAccess.instance == null) return "Accessibility (AFFI) on nahi hai";
        AffiAccess.run("click:Search\nwait:500\ntype:" + q + "\nwait:200\nenter");
        return "search kar diya: " + q;
    }

    // ---------------- calls / messages ----------------
    private static String number(String to) {
        String digits = to.replaceAll("[^0-9+]", "");
        if (digits.length() >= 4) return digits;
        Context c = ctx();
        Cursor cur = null;
        try {
            cur = c.getContentResolver().query(ContactsContract.CommonDataKinds.Phone.CONTENT_URI,
                    new String[]{ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
                            ContactsContract.CommonDataKinds.Phone.NUMBER}, null, null, null);
            String want = norm(to), best = null;
            int bs = 0;
            while (cur != null && cur.moveToNext()) {
                String n = norm(cur.getString(0));
                int sc = n.equals(want) ? 100 : n.startsWith(want) ? 80 : n.contains(want) ? 60 : similar(n, want);
                if (sc > bs) { bs = sc; best = cur.getString(1); }
            }
            return bs >= 30 ? best : null;
        } catch (Exception e) {
            return null;
        } finally {
            if (cur != null) cur.close();
        }
    }

    private static String call(String to) {
        String n = number(to);
        if (n == null) return "'" + to + "' contact nahi mila";
        Intent it = new Intent(Intent.ACTION_CALL, Uri.parse("tel:" + Uri.encode(n)));
        if (start(it)) return "call mila di: " + to;
        return start(new Intent(Intent.ACTION_DIAL, Uri.parse("tel:" + Uri.encode(n)))) ? "dialer khola" : "call nahi hui";
    }

    @SuppressWarnings("deprecation")
    private static String sms(String to, String text) {
        String n = number(to);
        if (n == null) return "'" + to + "' contact nahi mila";
        try {
            SmsManager.getDefault().sendTextMessage(n, null, text, null, null);
            return "SMS bhej diya";
        } catch (Exception e) {
            Intent it = new Intent(Intent.ACTION_SENDTO, Uri.parse("smsto:" + n));
            it.putExtra("sms_body", text);
            return start(it) ? "SMS screen kholi" : "SMS nahi gaya";
        }
    }

    private static String whatsapp(String to, String text) {
        String n = number(to);
        if (n == null) {
            Intent it = new Intent(Intent.ACTION_SEND).setType("text/plain").setPackage("com.whatsapp");
            it.putExtra(Intent.EXTRA_TEXT, text);
            return start(it) ? "WhatsApp khola, contact chunein" : "WhatsApp nahi khula";
        }
        n = n.replaceAll("[^0-9]", "");
        if (n.startsWith("0")) n = "92" + n.substring(1);
        boolean ok = url("https://wa.me/" + n + "?text=" + Uri.encode(text)).equals("opened");
        if (ok && !text.isEmpty() && AffiAccess.instance != null)
            AffiAccess.run("wait:600\nclick:Send");
        return ok ? "WhatsApp message: " + to : "WhatsApp nahi khula";
    }

    /** Message anyone in ANY chat app (Messenger, Instagram, Telegram, IMO, Snapchat ...):
     *  open app -> its search -> type the name -> open first result -> write -> Send. */
    private static String message(String app, String to, String text) {
        String a = app.toLowerCase(Locale.ROOT);
        if (a.isEmpty() || a.contains("whatsapp")) return whatsapp(to, text);
        if (a.equals("sms") || a.contains("message") && !a.contains("messenger")) return sms(to, text);
        if (AffiAccess.instance == null) return "Accessibility (AFFI) on nahi hai";
        String r = openApp(app);
        if (!r.startsWith("opened")) return r;
        AffiAccess.run("wait:700\nclick:Search\nwait:500\ntype:" + to.replace("\n", " ")
                + "\nwait:900\nclick:" + to + "\nwait:900\ntype:" + text.replace("\n", " ")
                + "\nwait:300\nclick:Send");
        return app + " mein " + to + " ko message bhej rahi hoon (kuch second)";
    }

    // ---------------- Termux ----------------
    private static final String RES_ACTION = "org.affi.access.TERMUX_RESULT";
    private static final ConcurrentHashMap<String, String> results = new ConcurrentHashMap<>();
    private static boolean receiverOn = false;
    private static int nextId = 1000;

    private static synchronized void ensureReceiver(Context c) {
        if (receiverOn) return;
        BroadcastReceiver r = new BroadcastReceiver() {
            @Override
            public void onReceive(Context cx, Intent in) {
                String id = in.getStringExtra("affi_id");
                Bundle b = in.getBundleExtra("result");
                JSONObject o = new JSONObject();
                try {
                    if (b != null) {
                        o.put("stdout", String.valueOf(b.getString("stdout", "")));
                        o.put("stderr", String.valueOf(b.getString("stderr", "")));
                        o.put("exit", b.getInt("exitCode", -1));
                        o.put("err", b.getInt("err", 0));
                        o.put("errmsg", String.valueOf(b.getString("errmsg", "")));
                    } else {
                        o.put("errmsg", "no result");
                    }
                } catch (Exception ignored) { }
                if (id != null) results.put(id, o.toString());
            }
        };
        Context a = c.getApplicationContext();
        if (android.os.Build.VERSION.SDK_INT >= 33) a.registerReceiver(r, new IntentFilter(RES_ACTION), 4);
        else a.registerReceiver(r, new IntentFilter(RES_ACTION));
        receiverOn = true;
    }

    public static boolean termuxInstalled() {
        try {
            ctx().getPackageManager().getPackageInfo("com.termux", 0);
            return true;
        } catch (Exception e) {
            return false;
        }
    }

    public static boolean termuxPermission() {
        try {
            return ctx().checkSelfPermission("com.termux.permission.RUN_COMMAND")
                    == PackageManager.PERMISSION_GRANTED;
        } catch (Exception e) {
            return false;
        }
    }

    /** What happened with the last visible Termux command (shown on screen). */
    public static String lastTermux = "";

    /** Run in the background; the output comes back later: poll termuxResult(id).
     *  Returns the id, or "failed: ..." if Termux refused at once. */
    public static String termuxBg(String cmd) {
        Context c = ctx();
        if (c == null) return "failed: no context";
        if (!termuxInstalled()) return "failed: termux missing";
        if (!termuxPermission()) return "failed: permission";
        try {
            ensureReceiver(c);
            String id = String.valueOf(nextId++);
            Intent back = new Intent(RES_ACTION).setPackage(c.getPackageName()).putExtra("affi_id", id);
            int fl = PendingIntent.FLAG_UPDATE_CURRENT | (android.os.Build.VERSION.SDK_INT >= 31 ? 33554432 : 0);
            PendingIntent pi = PendingIntent.getBroadcast(c.getApplicationContext(), Integer.parseInt(id), back, fl);
            Intent it = new Intent();
            it.setClassName("com.termux", "com.termux.app.RunCommandService");
            it.setAction("com.termux.RUN_COMMAND");
            it.putExtra("com.termux.RUN_COMMAND_PATH", "/data/data/com.termux/files/usr/bin/bash");
            it.putExtra("com.termux.RUN_COMMAND_ARGUMENTS", new String[]{"-c", cmd});
            it.putExtra("com.termux.RUN_COMMAND_WORKDIR", "/data/data/com.termux/files/home");
            it.putExtra("com.termux.RUN_COMMAND_BACKGROUND", true);
            it.putExtra("com.termux.RUN_COMMAND_PENDING_INTENT", pi);
            if (android.os.Build.VERSION.SDK_INT >= 26) c.startForegroundService(it); else c.startService(it);
            return id;
        } catch (Exception e) {
            return "failed: " + e.getMessage();
        }
    }

    /** "" while still running, else JSON {stdout, stderr, exit, err, errmsg}. */
    public static String termuxResult(String id) {
        String r = results.remove(id);
        return r == null ? "" : r;
    }

    /** Run a command in a visible Termux window. If Termux refuses (no permission /
     *  allow-external-apps off) it opens Termux and pastes the command by itself. */
    public static String termux(String cmd) {
        Context c = ctx();
        if (c == null) return "failed: no context";
        if (!termuxInstalled()) return "Termux phone mein nahi hai";
        if (termuxPermission()) {
            try {
                Intent it = new Intent();
                it.setClassName("com.termux", "com.termux.app.RunCommandService");
                it.setAction("com.termux.RUN_COMMAND");
                it.putExtra("com.termux.RUN_COMMAND_PATH", "/data/data/com.termux/files/usr/bin/bash");
                // show the command like it was typed, run it, keep the window open
                String q = "'" + cmd.replace("'", "'\\''") + "'";
                String script = "echo; echo '$ '" + q + "; " + cmd
                        + "; rc=$?; echo; echo \"[ShutUp: mukammal - exit $rc]\"; exec bash";
                it.putExtra("com.termux.RUN_COMMAND_ARGUMENTS", new String[]{"-c", script});
                it.putExtra("com.termux.RUN_COMMAND_WORKDIR", "/data/data/com.termux/files/home");
                it.putExtra("com.termux.RUN_COMMAND_BACKGROUND", false);
                it.putExtra("com.termux.RUN_COMMAND_SESSION_ACTION", "0");
                if (android.os.Build.VERSION.SDK_INT >= 26) c.startForegroundService(it); else c.startService(it);
                lastTermux = "run_command ok";
                try {   // bring the Termux window to the front so he sees it
                    Intent o = c.getPackageManager().getLaunchIntentForPackage("com.termux");
                    if (o != null) start(o);
                } catch (Exception ignored) { }
                return "Termux mein likh kar chala diya: " + cmd;
            } catch (Exception e) {
                lastTermux = "RUN_COMMAND error: " + e;
            }
        } else {
            lastTermux = "RUN_COMMAND permission nahi (App info > Permissions > Run commands in Termux)";
        }
        String r = termuxType(cmd);
        return r + " | " + lastTermux;
    }

    /** Open Termux and paste the command into it (Accessibility). */
    public static String termuxType(String cmd) {
        Context c = ctx();
        if (c == null) return "failed: no context";
        try {
            android.content.ClipboardManager cm = (android.content.ClipboardManager) c.getSystemService(Context.CLIPBOARD_SERVICE);
            cm.setPrimaryClip(android.content.ClipData.newPlainText("cmd", cmd + "\n"));
        } catch (Exception ignored) { }
        Intent o = c.getPackageManager().getLaunchIntentForPackage("com.termux");
        if (o == null) return "Termux phone mein nahi hai";
        start(o);
        if (AffiAccess.instance == null)
            return "Termux khola, command copy hai - lamba daba kar Paste karein, phir Enter";
        AffiAccess.run("wait:1300\ntermpaste");
        return "Termux khol kar command paste kar di (agar na chale to Enter dabayein): " + cmd;
    }

    /** Write an email in Gmail (or any mail app) and press Send. */
    private static String email(String to, String subject, String body, boolean send) {
        Intent it = new Intent(Intent.ACTION_SENDTO, Uri.parse("mailto:" + Uri.encode(to)));
        it.putExtra(Intent.EXTRA_EMAIL, new String[]{to});
        it.putExtra(Intent.EXTRA_SUBJECT, subject);
        it.putExtra(Intent.EXTRA_TEXT, body);
        Intent gm = new Intent(it).setPackage("com.google.android.gm");
        boolean ok = start(gm) || start(it);
        if (!ok) return "mail app nahi khuli";
        if (send && AffiAccess.instance != null) {
            AffiAccess.run("wait:900\nclick:Send");
            return "email likh kar bhej di: " + to;
        }
        return "email likh di, Send dabana baqi hai";
    }

    // ---------------- clock / phone ----------------
    private static String alarm(int h, int m, String label) {
        Intent it = new Intent(AlarmClock.ACTION_SET_ALARM)
                .putExtra(AlarmClock.EXTRA_HOUR, h).putExtra(AlarmClock.EXTRA_MINUTES, m)
                .putExtra(AlarmClock.EXTRA_MESSAGE, label.isEmpty() ? "AFFI" : label)
                .putExtra(AlarmClock.EXTRA_SKIP_UI, true);
        return start(it) ? String.format(Locale.ROOT, "alarm %d:%02d laga diya", h, m) : "alarm nahi laga";
    }

    private static String timer(int sec, String label) {
        Intent it = new Intent(AlarmClock.ACTION_SET_TIMER)
                .putExtra(AlarmClock.EXTRA_LENGTH, sec)
                .putExtra(AlarmClock.EXTRA_MESSAGE, label.isEmpty() ? "AFFI" : label)
                .putExtra(AlarmClock.EXTRA_SKIP_UI, true);
        return start(it) ? "timer laga diya" : "timer nahi laga";
    }

    private static String torch(boolean on) throws Exception {
        CameraManager cm = (CameraManager) ctx().getSystemService(Context.CAMERA_SERVICE);
        for (String id : cm.getCameraIdList()) {
            try { cm.setTorchMode(id, on); return on ? "torch on" : "torch off"; } catch (Exception ignored) { }
        }
        return "torch nahi chali";
    }

    private static String volume(String level) {
        AudioManager am = (AudioManager) ctx().getSystemService(Context.AUDIO_SERVICE);
        int st = AudioManager.STREAM_MUSIC, max = am.getStreamMaxVolume(st);
        String l = level.toLowerCase(Locale.ROOT);
        if (l.contains("max") || l.contains("full")) am.setStreamVolume(st, max, 0);
        else if (l.contains("mute") || l.equals("0")) am.setStreamVolume(st, 0, 0);
        else if (l.contains("down") || l.contains("kam")) am.adjustStreamVolume(st, AudioManager.ADJUST_LOWER, 0);
        else if (l.matches("\\d+")) am.setStreamVolume(st, Math.min(max, Integer.parseInt(l) * max / 100), 0);
        else am.adjustStreamVolume(st, AudioManager.ADJUST_RAISE, 0);
        return "volume " + am.getStreamVolume(st) + "/" + max;
    }

    private static String settings(String page) {
        String p = page.toLowerCase(Locale.ROOT), act = Settings.ACTION_SETTINGS;
        if (p.contains("wifi")) act = Settings.ACTION_WIFI_SETTINGS;
        else if (p.contains("bluetooth")) act = Settings.ACTION_BLUETOOTH_SETTINGS;
        else if (p.contains("display") || p.contains("bright")) act = Settings.ACTION_DISPLAY_SETTINGS;
        else if (p.contains("sound")) act = Settings.ACTION_SOUND_SETTINGS;
        else if (p.contains("battery")) act = Intent.ACTION_POWER_USAGE_SUMMARY;
        else if (p.contains("location")) act = Settings.ACTION_LOCATION_SOURCE_SETTINGS;
        else if (p.contains("data") || p.contains("network")) act = Settings.ACTION_WIRELESS_SETTINGS;
        else if (p.contains("access")) act = Settings.ACTION_ACCESSIBILITY_SETTINGS;
        else if (p.contains("app")) act = Settings.ACTION_APPLICATION_SETTINGS;
        return start(new Intent(act)) ? "settings kholi" : "settings nahi khuli";
    }

    // ---------------- runs on the main thread, result back to Gemini ----------------
    public static void runAsync(final JSONObject call, final Callback cb) {
        main.post(new Runnable() {
            public void run() {
                String r;
                try { r = AffiDo.run(call.optJSONObject("args") == null ? new JSONObject() : call.optJSONObject("args")); }
                catch (Exception e) { r = "failed: " + e.getMessage(); }
                cb.done(r);
            }
        });
    }

    public interface Callback { void done(String result); }
}
