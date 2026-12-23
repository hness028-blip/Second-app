package org.affi.access;

import android.media.AudioAttributes;
import android.media.AudioFormat;
import android.media.AudioRecord;
import android.media.AudioTrack;
import android.media.MediaRecorder;
import android.media.audiofx.AcousticEchoCanceler;
import android.media.audiofx.NoiseSuppressor;
import android.media.audiofx.AutomaticGainControl;
import android.util.Base64;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.concurrent.ConcurrentLinkedQueue;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.TimeUnit;

import okhttp3.OkHttpClient;
import okhttp3.Request;
import okhttp3.Response;
import okhttp3.WebSocket;
import okhttp3.WebSocketListener;

/**
 * Gemini Live: a real-time voice conversation, like MYRA.
 * The mic streams to Gemini all the time; Gemini answers with its own natural
 * voice, and you can interrupt it by talking. Phone jobs (open app, call ...)
 * come back as tool calls that Python carries out.
 *
 * Python: start(key, model, voice, systemText, toolsJson), stop(), state(),
 * takeHeard(), takeSaid(), takeToolCall(), sendToolResult(id, name, text), level().
 */
public class AffiLive {
    private static OkHttpClient http;
    private static WebSocket ws;
    private static volatile String st = "off";        // off, connecting, live, error
    public static volatile String error = "";
    private static volatile boolean running = false;
    private static volatile int session = 0;
    private static volatile int level = 0;
    private static double noiseFloor = 80;
    private static long lastVoice = 0;
    public static volatile boolean gate = false;          // noise gate OFF for good
    public static void setGate(boolean on) { gate = false; }
    public static void keepAwake() { lastTalk = System.currentTimeMillis(); }
    // she talks first when the call starts, and fills silences herself
    private static volatile boolean greetPending = false;
    private static volatile long lastHim = 0, lastHer = 0, lastNudge = 0;
    // "bas karo" / "stop": her voice stops at once and the rest of that answer is thrown away
    private static volatile long hushUntil = 0;
    private static final String[] STOP_W = {"bas karo", "bas kar", "bas bas", "ruk jao", "ruko", "chup karo", "chup ho",
            "stop", "बस करो", "बस कर", "बस बस", "रुक जाओ", "रुको", "चुप करो", "चुप हो", "स्टॉप",
            "بس کرو", "بس کر", "بس بس", "رک جاؤ", "رکو", "چپ کرو", "چپ ہو", "سٹاپ", "اسٹاپ"};

    private static boolean isStop(String t) {
        String l = t.toLowerCase(java.util.Locale.ROOT).trim();
        for (String w : STOP_W) if (l.contains(w)) return true;
        return false;
    }
    private static volatile int nudges = 0;
    public static volatile boolean chatty = true;
    public static void setChatty(boolean on) { chatty = on; }
    public static volatile String micName = "phone";
    public static String micName() { return micName; }
    private static volatile float gain = 1f;
    private static volatile long lastTalk = 0;
    private static AudioRecord rec;
    private static AudioTrack out;
    private static Thread micThread, playThread;
    private static final LinkedBlockingQueue<byte[]> playQ = new LinkedBlockingQueue<byte[]>();
    private static final StringBuilder heard = new StringBuilder();
    private static final StringBuilder said = new StringBuilder();
    private static final ConcurrentLinkedQueue<String> toolCalls = new ConcurrentLinkedQueue<String>();

    // real-time tuning (set from Python before start)
    private static volatile int silenceMs = 700;       // how long a pause ends your sentence
    private static volatile int sensitivity = 1;       // 0 low, 1 normal, 2 high
    private static volatile boolean advanced = true;   // fine voice-detection + long calls

    public static void configure(int silence, int sens, boolean adv) {
        silenceMs = Math.max(200, Math.min(3000, silence));
        sensitivity = sens;
        advanced = adv;
    }

    public static String state() { return st; }
    public static int level() { return level; }
    public static long lastTalk() { return lastTalk; }

    public static synchronized String takeHeard() {
        String s = heard.toString(); heard.setLength(0); return s;
    }
    public static synchronized String takeSaid() {
        String s = said.toString(); said.setLength(0); return s;
    }
    private static volatile long pyPoll = 0;           // last time Python asked (app on screen)
    public static String takeToolCall() {
        pyPoll = System.currentTimeMillis();
        String s = toolCalls.poll(); return s == null ? "" : s;
    }

    /** Gemini sometimes sends junk tokens like <ctrl46> for noise: drop them. */
    private static String clean(String t) {
        if (t == null) return "";
        return t.replaceAll("<\\s*/?\\s*ctrl\\d+\\s*>", "").replaceAll("<[a-z_]*\\d*>", "");
    }

    private static volatile long lastJob = 0;
    private static void doTool(final JSONObject c) {
        final String id = c.optString("id", "");
        final String name = c.optString("name", "phone_action");
        final boolean pyHere = System.currentTimeMillis() - pyPoll < 1500;
        if (AffiAgent.isMine(name)) { AffiAgent.liveCall(id, name, c.optJSONObject("args"), cKey); return; }
        if (storeNotAsked(name, c.optJSONObject("args"))) {
            sendToolResult(id, name, "Not done: he did not ask for the Play Store or an install, so nothing was opened. "
                    + "Just answer him.");
            return;
        }
        // weather asked through the old affi_tool: answer it here (works with the app in the background too)
        if ("affi_tool".equals(name)) {
            JSONObject ar = c.optJSONObject("args");
            String cmd = ar == null ? "" : ar.optString("command", "").trim();
            String lc = cmd.toLowerCase(java.util.Locale.ROOT);
            if (lc.startsWith("mausam") || lc.startsWith("mosam") || lc.startsWith("weather") || lc.contains("मौसम") || lc.contains("موسم")) {
                String place = cmd.replaceAll("(?i)^(mausam|mosam|weather)\\s*(in|of|ka|kaisa hai)?\\s*", "").replaceAll("(?i)\\b(ka|kaisa|hai|batao|aaj)\\b", "").trim();
                try {
                    AffiAgent.liveCall(id, "weather", new JSONObject().put("place", place), cKey);
                    return;
                } catch (Exception ignored) { }
            }
        }
        if ("phone_action".equals(name)) {
            JSONObject ar = c.optJSONObject("args");
            String act = ar == null ? "" : ar.optString("a", "").toLowerCase(java.util.Locale.ROOT);
            // Gemini kept opening Google by itself: a web search runs only when HE said search/dhoondo
            if ((act.equals("search") || act.equals("web") || act.equals("google") || act.equals("search_read"))
                    && System.currentTimeMillis() - lastSearchWord > 20000) {
                sendToolResult(id, name, "Not done: he did not ask for a search, so nothing was opened. "
                        + "Answer him yourself from what you know. Apps are opened by ShutUp itself when he says 'X kholo'.");
                return;
            }
            // only his own command: she may not start a job by herself when he has said nothing lately
            // (a job already running with many steps may go on)
            long nowT = System.currentTimeMillis();
            boolean looks = act.equals("read_screen") || act.equals("look") || act.equals("see_screen");
            if (!looks) {
                if (nowT - lastHim > 45000 && nowT - lastJob > 20000) {
                    sendToolResult(id, name, "Not done: he did not give this command. Do only what he asks.");
                    return;
                }
                lastJob = nowT;
            }
            // opening apps is done by ShutUp from his words; skip a second open right after
            if ((act.equals("open_app") || act.equals("open")) && System.currentTimeMillis() - lastAuto < 6000) {
                sendToolResult(id, name, "ShutUp already opened it for him. Just say it is open.");
                return;
            }
            if (act.equals("read_screen") || act.equals("look") || act.equals("see_screen")
                    || act.equals("search_read")) {
                eyes(id, name, act, ar == null ? "" : ar.optString("q", ar.optString("text", "")));
                return;
            }
            AffiDo.runAsync(c, new AffiDo.Callback() {
                public void done(String r) {
                    if ("PY".equals(r)) {
                        if (pyHere) toolCalls.add(c.toString());
                        else sendToolResult(id, name, "ye kaam sirf AFFI screen par hota hai");
                    } else sendToolResult(id, name, r);
                }
            });
            return;
        }
        if (pyHere) toolCalls.add(c.toString());
        else sendToolResult(id, name, "AFFI background mein hai - ye tool AFFI screen kholne par chalega");
    }

    /**
     * ShutUp's eyes (works while any app is open): optionally Google-search first, then
     * read all text on the screen AND send a picture of the screen, so she can describe it.
     */
    private static volatile String wantPkg = "";
    // screen pictures to Gemini are off for now: a picture may make the Live call drop (then she goes
    // silent). Screen TEXT is always sent.
    public static volatile boolean sendPictures = false;
    public static void setPictures(boolean on) { sendPictures = on; }

    /** Google search opened in the browser he named (Brave, Chrome ...) - default browser otherwise. */
    private static boolean searchIn(String q, String pkg) {
        try {
            android.content.Context c = AffiDo.app;
            if (c == null) return false;
            android.content.Intent it = new android.content.Intent(android.content.Intent.ACTION_VIEW,
                    android.net.Uri.parse("https://www.google.com/search?q=" + android.net.Uri.encode(q)));
            it.addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK);
            if (pkg != null && pkg.length() > 0) {
                it.setPackage(pkg);
                try { c.startActivity(it); return true; } catch (Throwable ignored) { it.setPackage(null); }
            }
            c.startActivity(it);
            return true;
        } catch (Throwable e) {
            return false;
        }
    }

    // ---------- the app itself understands "padho / read" and "search karo" (works in background) ----------
    private static final StringBuilder jHeard = new StringBuilder();
    private static volatile long jHeardAt = 0;
    private static final String[] READ_W = {"padho", "parho", "padh", "parh", "read", "reed", "पढ़", "पढ", "\u095d",
            "پڑھو", "پڑھ", "ریڈ", "کیا لکھا", "سکرین", "اسکرین",
            "पड़ो", "रीड", "kya likha", "क्या लिखा", "स्क्रीन", "screen"};
    private static final String[] SEARCH_W = {"search", "sarch", "सर्च", "dhoond", "dhund", "ढूंढ", "ढूँढ",
            "khoj", "खोज", "talash", "तलाश", "سرچ", "ڈھونڈ", "تلاش", "کھوج"};
    private static final java.util.Set<String> STOP = new java.util.HashSet<String>(java.util.Arrays.asList(
            "search", "sarch", "सर्च", "karo", "kar", "kro", "karein", "करो", "कर", "करें", "करिए", "do", "दो",
            "aur", "और", "or", "and", "mein", "me", "में", "pe", "par", "पे", "पर", "google", "गूगल", "ko", "को",
            "ki", "की", "ka", "का", "open", "ओपन", "kholo", "खोलो", "khol", "खोल", "brave", "ब्रेव", "ब्रू",
            "chrome", "क्रोम", "browser", "ब्राउज़र", "please", "zara", "ज़रा", "जरा", "padho", "पढ़ो", "पढो",
            "read", "phir", "फिर", "dhoondo", "ढूंढो", "batao", "बताओ", "mujhe", "मुझे", "ye", "यह", "ये",
            "wo", "वो", "के", "ke", "liye", "लिए", "hai", "है", "on", "the", "for", "kijiye", "कीजिए", "dena",
            "देना", "de", "दे", "sunao", "सुनाओ", "suna", "सुना", "and", "ok", "okay", "ओके", "hi", "ही", "bas",
            "बस", "yaar", "यार", "acha", "achha", "अच्छा", "haan", "हाँ", "हां", "ji", "जी", "اوکے", "بس", "یار",
            "ہاں", "جی", "کرو", "کر", "اور", "میں", "پر", "گوگل", "سرچ"));

    private static volatile long lastSearchWord = 0;
    private static volatile long lastStoreWord = 0;      // he said play store / install / download

    /** Gemini wants the Play Store although he did not ask for it. */
    private static boolean storeNotAsked(String tool, JSONObject ar) {
        if (ar == null || System.currentTimeMillis() - lastStoreWord < 60000) return false;
        if ("affi_tool".equals(tool)) return AffiDo.asksStore(ar.optString("command", ""));
        String a = ar.optString("a", "").toLowerCase(java.util.Locale.ROOT);
        if (a.equals("play_store")) return true;
        if (a.equals("open_app") || a.equals("open")) return AffiDo.namesStore(ar.optString("name", ""));
        String q = ar.optString("q", "").toLowerCase(java.util.Locale.ROOT);
        return a.equals("url") && (q.contains("play.google.com/store") || q.startsWith("market:"));
    }
    private static void heardPiece(String t) {
        String lt = t.toLowerCase(java.util.Locale.ROOT);
        for (String w : SEARCH_W) if (lt.contains(w)) { lastSearchWord = System.currentTimeMillis(); break; }
        synchronized (jHeard) {
            jHeard.append(t);
            if (AffiDo.asksStore(jHeard.toString())) lastStoreWord = System.currentTimeMillis();
            jHeardAt = System.currentTimeMillis();
        }
    }

    private static volatile long lastAuto = 0;

    /** Adds one line to files/live_memory.txt; the app moves it into Memories when it opens. */
    private static void saveMemory(String fact) {
        try {
            java.io.File f = new java.io.File(AffiDo.app.getFilesDir(), "live_memory.txt");
            java.io.FileWriter w = new java.io.FileWriter(f, true);
            w.write(fact.replace("\n", " ") + "\n");
            w.close();
        } catch (Throwable ignored) { }
    }

    private static final java.util.Set<String> NAME_STOP = new java.util.HashSet<String>(java.util.Arrays.asList(
            "karo", "kar", "kro", "करो", "कर", "do", "दो", "aur", "और", "or", "and", "mein", "me", "में", "pe",
            "par", "पे", "पर", "ko", "को", "ki", "की", "ka", "का", "zara", "ज़रा", "जरा", "please", "app", "ऐप",
            "ایپ", "کرو", "کر", "دو", "اور", "میں", "پر", "کو", "ذرا", "mujhe", "मुझे", "مجھے", "ye", "यह", "ये",
            "phir", "फिर", "پھر", "hello", "हेलो", "ہیلو", "the", "my", "meri", "मेरी", "mera", "मेरा"));
    private static final java.util.Map<String, String> APP_NAMES = new java.util.HashMap<String, String>();
    static {
        String[][] a = {{"क्रोम", "chrome"}, {"ब्रेव", "brave"}, {"ब्रू", "brave"}, {"ब्रीव", "brave"}, {"यूट्यूब", "youtube"},
                {"व्हाट्सएप", "whatsapp"}, {"व्हाट्सऐप", "whatsapp"}, {"टर्मक्स", "termux"}, {"मैप्स", "maps"}, {"मैप", "maps"},
                {"जीमेल", "gmail"}, {"फेसबुक", "facebook"}, {"इंस्टाग्राम", "instagram"}, {"इंस्टा", "instagram"},
                {"कैमरा", "camera"}, {"गैलरी", "gallery"}, {"सेटिंग", "settings"}, {"सेटिंग्स", "settings"},
                {"टिकटॉक", "tiktok"}, {"स्नैपचैट", "snapchat"}, {"टेलीग्राम", "telegram"}, {"मैसेज", "messages"},
                {"कैलकुलेटर", "calculator"}, {"प्ले स्टोर", "play store"}, {"गूगल", "google"}, {"फोन", "phone"},
                {"کروم", "chrome"}, {"بریو", "brave"}, {"برو", "brave"}, {"یوٹیوب", "youtube"}, {"واٹس ایپ", "whatsapp"},
                {"واٹساپ", "whatsapp"}, {"فیس بک", "facebook"}, {"انسٹاگرام", "instagram"}, {"انسٹا", "instagram"},
                {"ٹرمکس", "termux"}, {"میپس", "maps"}, {"میپ", "maps"}, {"جی میل", "gmail"}, {"ٹک ٹاک", "tiktok"},
                {"سنیپ چیٹ", "snapchat"}, {"ٹیلیگرام", "telegram"}, {"کیمرہ", "camera"}, {"کیمرا", "camera"},
                {"گیلری", "gallery"}, {"سیٹنگ", "settings"}, {"سیٹنگز", "settings"}, {"میسج", "messages"},
                {"کیلکولیٹر", "calculator"}, {"پلے سٹور", "play store"}, {"گوگل", "google"}, {"فون", "phone"}};
        for (String[] p : a) APP_NAMES.put(p[0], p[1]);
    }
    private static final String[] OPEN_W = {"open", "opan", "ओपन", "kholo", "khol", "खोलो", "खोल", "kholen",
            "खोलें", "खोलिए", "chalu", "चालू", "کھولو", "کھول", "اوپن", "کھولیں", "chalao", "chala", "chalaiye",
            "चलाओ", "चला", "चलाइए", "چلاؤ", "چلاو", "چلا", "launch", "लॉन्च", "لانچ", "kholna", "खोलना", "کھولنا"};
    private static final String[] BACK_W = {"wapas jao", "वापस जाओ", "back karo", "बैक", "go back", "peeche"};
    // gestures by voice: notification panel, swipe left/right, scroll down/up
    private static final String[] NOTIF_W = {"notification", "नोटिफिकेशन", "नोटिफ़िकेशन", "نوٹیفکیشن", "نوٹیفیکیشن",
            "panel neeche", "पैनल नीचे", "پینل نیچے"};
    private static final String[] LEFT_W = {"swipe left", "left swipe", "left karo", "लेफ्ट करो", "लेफ्ट स्वाइप",
            "स्वाइप लेफ्ट", "لیفٹ کرو", "لیفٹ سوائپ", "baen karo", "बाएं करो"};
    private static final String[] RIGHT_W = {"swipe right", "right swipe", "right karo", "राइट करो", "राइट स्वाइप",
            "स्वाइप राइट", "رائٹ کرو", "رائٹ سوائپ", "daen karo", "दाएं करो"};
    private static final String[] DOWN_W = {"scroll down", "scroll karo", "neeche scroll", "scroll neeche", "neeche karo",
            "नीचे करो", "नीचे स्क्रॉल", "स्क्रॉल करो", "स्क्रॉल नीचे", "نیچے کرو", "سکرول کرو", "سکرول نیچے", "aage karo"};
    private static final String[] UP_W = {"scroll up", "upar scroll", "scroll upar", "upar karo", "ऊपर करो",
            "ऊपर स्क्रॉल", "स्क्रॉल ऊपर", "اوپر کرو", "سکرول اوپر"};
    private static final String[] HOME_W = {"home screen", "होम स्क्रीन", "home pe", "होम पे", "band karo app",
            "app band", "ऐप बंद", "बंद करो",
            "home par", "होम पर", "ہوم سکرین", "ہوم اسکرین", "ہوم پہ", "ہوم پر", "go home", "home jao", "होम जाओ",
            "ہوم جاؤ", "होम स्क्रीन"};

    // Hindi letters -> Roman Urdu ("इंग्लिश" -> "inglish", "स्टोरी" -> "stori"); other text unchanged
    private static final java.util.Map<Character, String> CONS = new java.util.HashMap<Character, String>();
    private static final java.util.Map<Character, String> VOW = new java.util.HashMap<Character, String>();
    private static final java.util.Map<Character, String> MATRA = new java.util.HashMap<Character, String>();
    static {
        String[][] c = {{"क","k"},{"ख","kh"},{"ग","g"},{"घ","gh"},{"ङ","n"},{"च","ch"},{"छ","chh"},{"ज","j"},{"झ","jh"},
                {"ञ","n"},{"ट","t"},{"ठ","th"},{"ड","d"},{"ढ","dh"},{"ण","n"},{"त","t"},{"थ","th"},{"द","d"},{"ध","dh"},
                {"न","n"},{"प","p"},{"फ","f"},{"ब","b"},{"भ","bh"},{"म","m"},{"य","y"},{"र","r"},{"ल","l"},{"व","v"},
                {"श","sh"},{"ष","sh"},{"स","s"},{"ह","h"},{"\u0958","q"},{"\u0959","kh"},{"\u095a","gh"},
                {"\u095b","z"},{"\u095c","r"},{"\u095d","rh"},{"\u095e","f"}};
        for (String[] p : c) CONS.put(p[0].charAt(0), p[1]);
        String[][] v = {{"अ","a"},{"आ","aa"},{"इ","i"},{"ई","ee"},{"उ","u"},{"ऊ","oo"},{"ए","e"},{"ऐ","ai"},
                {"ओ","o"},{"औ","au"},{"ऋ","ri"},{"ऑ","o"}};
        for (String[] p : v) VOW.put(p[0].charAt(0), p[1]);
        String[][] m = {{"ा","a"},{"ि","i"},{"ी","i"},{"ु","u"},{"ू","u"},{"े","e"},{"ै","ai"},{"ो","o"},
                {"ौ","au"},{"ृ","ri"},{"ॉ","o"}};
        for (String[] p : m) MATRA.put(p[0].charAt(0), p[1]);
    }

    static String roman(String t) {
        if (t == null) return "";
        StringBuilder o = new StringBuilder();
        int n = t.length();
        for (int i = 0; i < n; i++) {
            char ch = t.charAt(i);
            String cc = CONS.get(ch);
            if (cc != null) {
                o.append(cc);
                char nx = i + 1 < n ? t.charAt(i + 1) : ' ';
                if (nx == '\u093c') { i++; nx = i + 1 < n ? t.charAt(i + 1) : ' '; }    // nukta
                if (MATRA.containsKey(nx)) { o.append(MATRA.get(nx)); i++; }
                else if (nx == '\u094d') { i++; }                                       // halant
                else if (nx >= '\u0900' && nx <= '\u097f' && nx != '\u0902' && nx != '\u0901')
                    o.append('a');                                                   // short a inside a word
            } else if (VOW.containsKey(ch)) o.append(VOW.get(ch));
            else if (ch == '\u0902' || ch == '\u0901') o.append('n');
            else if (ch == '\u0903') o.append('h');
            else if (ch == '\u0964') o.append('.');
            else if (ch >= '\u0966' && ch <= '\u096f') o.append((char) ('0' + (ch - '\u0966')));
            else if (ch == '\u093c') { }
            else o.append(ch);
        }
        return o.toString();
    }

    // sound key: first letter + consonants ("brave"/"brew" -> "brv", "chrome"/"krom" -> "krm")
    private static String soundKey(String x) {
        x = x.toLowerCase(java.util.Locale.ROOT).replaceAll("[^a-z]", "");
        x = x.replace("ph", "f").replace("ck", "k").replace("q", "k").replace("c", "k")
                .replace("w", "v").replace("z", "j").replace("x", "ks");
        if (x.length() == 0) return "";
        return x.charAt(0) + x.substring(1).replaceAll("[aeiouyh]", "");
    }

    // ---- app names it has learned: what he said -> the app's real name (kept on the phone) ----
    private static android.content.SharedPreferences names() {
        return AffiDo.app == null ? null : AffiDo.app.getSharedPreferences("affi_app_names2", 0);
    }

    private static String learned(String spoken) {
        try {
            android.content.SharedPreferences p = names();
            return p == null ? null : p.getString(soundKey(roman(spoken)), null);
        } catch (Throwable e) { return null; }
    }

    private static void learn(String spoken, String label) {
        try {
            android.content.SharedPreferences p = names();
            String k = soundKey(roman(spoken));
            if (p != null && k.length() > 1) p.edit().putString(k, label).apply();
        } catch (Throwable ignored) { }
    }

    /** Reads every app on the phone once, so each name is known before he says it. */
    private static volatile boolean scanned = false;
    private static void scanApps() {
        if (scanned) return;
        scanned = true;
        try {
            android.content.Context c = AffiDo.app;
            android.content.SharedPreferences p = names();
            if (c == null || p == null) return;
            android.content.pm.PackageManager pm = c.getPackageManager();
            android.content.Intent main = new android.content.Intent(android.content.Intent.ACTION_MAIN)
                    .addCategory(android.content.Intent.CATEGORY_LAUNCHER);
            android.content.SharedPreferences.Editor e = p.edit();
            for (android.content.pm.ResolveInfo ri : pm.queryIntentActivities(main, 0)) {
                String label = String.valueOf(ri.loadLabel(pm));
                String k = soundKey(label);
                if (k.length() > 1 && !p.contains(k)) e.putString(k, label);
            }
            e.apply();
        } catch (Throwable ignored) { }
    }

    private static String tryOpen(String label, boolean homeFirst) {
        String r = AffiDo.openApp(label, homeFirst);
        return r != null && r.startsWith("opened") ? r.substring(7) : null;
    }

    /** Sound keys one letter apart ("albb" ~ "alpb"). */
    private static boolean near(String a, String b) {
        if (Math.abs(a.length() - b.length()) > 1) return false;
        int[][] d = new int[a.length() + 1][b.length() + 1];
        for (int i = 0; i <= a.length(); i++) d[i][0] = i;
        for (int j = 0; j <= b.length(); j++) d[0][j] = j;
        for (int i = 1; i <= a.length(); i++)
            for (int j = 1; j <= b.length(); j++)
                d[i][j] = Math.min(Math.min(d[i - 1][j] + 1, d[i][j - 1] + 1),
                        d[i - 1][j - 1] + (a.charAt(i - 1) == b.charAt(j - 1) ? 0 : 1));
        return d[a.length()][b.length()] <= 1;
    }

    /** True when what he said really sounds like the app's name (so it is safe to remember). */
    private static boolean related(String spoken, String label) {
        String a = soundKey(roman(spoken));
        if (a.length() < 2) return false;
        for (String part : (label + " " + label.replace(" ", "")).split("[\\s.\\-:]+")) {
            String b = soundKey(part);
            if (b.length() < 2) continue;
            if (a.equals(b) || (a.length() >= 3 && b.startsWith(a)) || (b.length() >= 3 && a.startsWith(b)) || near(a, b))
                return true;
        }
        return false;
    }

    /** Opens the app whose name sounds like what he said; returns its label or null. */
    private static String openBySound(String spoken) {
        try {
            scanApps();
            String before = AffiAccess.currentPkg();
            boolean other = before != null && before.length() > 0 && !before.contains("org.affi");
            // another app in front: openApp goes home first, but only once the app is found
            String got = null;
            String known = learned(spoken);
            if (known != null && AffiDo.namesStore(known) && !AffiDo.namesStore(roman(spoken))
                    && !AffiDo.namesStore(spoken)) known = null;      // an old wrong match to the Play Store
            if (known != null) got = tryOpen(known, other);
            if (got == null) got = tryOpen(spoken, other);
            if (got == null && !roman(spoken).equals(spoken)) got = tryOpen(roman(spoken), other);
            if (got == null) {
                android.content.Context c = AffiDo.app;
                if (c == null) return null;
                String want = soundKey(roman(spoken));
                if (want.length() < 2) return null;
                android.content.pm.PackageManager pm = c.getPackageManager();
                android.content.Intent main = new android.content.Intent(android.content.Intent.ACTION_MAIN)
                        .addCategory(android.content.Intent.CATEGORY_LAUNCHER);
                String bestLabel = null; double best = 0;
                for (android.content.pm.ResolveInfo ri : pm.queryIntentActivities(main, 0)) {
                    String label = String.valueOf(ri.loadLabel(pm));
                    String k = soundKey(label);
                    if (k.length() == 0) continue;
                    if ("com.android.vending".equals(ri.activityInfo.packageName) && !AffiDo.namesStore(spoken)
                            && !AffiDo.namesStore(roman(spoken)) && !k.equals(want)) continue;
                    double sc = k.equals(want) ? 1.0 : (k.startsWith(want) && want.length() >= 3 ? 0.9
                            : (want.startsWith(k) && k.length() >= 3 ? 0.85 : 0));
                    if (sc == 0 && want.length() >= 4 && near(k, want)) sc = 0.86;
                    for (String part : label.split("[\\s.\\-:]+")) {        // "Alibaba.com", "Daraz Online Shopping"
                        String pk = soundKey(part);
                        if (pk.length() >= 3 && (pk.equals(want) || (want.length() >= 4 && near(pk, want))))
                            sc = Math.max(sc, pk.equals(want) ? 0.95 : 0.87);
                    }
                    if (sc > best) { best = sc; bestLabel = label; }
                }
                if (bestLabel != null && best >= 0.85) got = tryOpen(bestLabel, other);
            }
            if (got != null && related(spoken, got)) learn(spoken, got);   // never remember a wrong match
            return got;
        } catch (Throwable ignored) { }
        return null;
    }

    /** Called every second: when he has finished a sentence, act on read / search by ourselves. */
    private static void checkHeard() {
        String t;
        synchronized (jHeard) {
            if (jHeard.length() == 0 || System.currentTimeMillis() - jHeardAt < 900) return;
            t = jHeard.toString();
            jHeard.setLength(0);
        }
        String low = t.toLowerCase(java.util.Locale.ROOT);
        // --- "gas kahan sasti hai, location laga do": prices read from Google Maps, then the way there
        if (AffiGas.asked(low)) {
            final boolean way = AffiGas.wantsWay(low);
            if (AffiGas.running()) { if (way) AffiGas.alsoNavigate(); return; }
            lastAuto = System.currentTimeMillis();
            sendNudge("(System: ShutUp is checking gas prices near him in Google Maps now, about 20 seconds. Only say that you"
                    + " are checking; no price and no tool yet.)");
            new Thread(new Runnable() { public void run() {
                sendNudge("(System: " + AffiGas.cheapest(way) + ")");
            } }).start();
            return;
        }
        if (AffiGas.running() && AffiGas.wantsWay(low)) { AffiGas.alsoNavigate(); return; }   // said in two parts
        boolean search = false, read = false;
        for (String w : SEARCH_W) if (low.contains(w)) { search = true; break; }
        if (search) lastSearchWord = System.currentTimeMillis();
        if (!search) for (String w : READ_W) if (low.contains(w)) { read = true; break; }
        // --- "yaad rakho X": saved on the phone right away (ShutUp shows it under Memories)
        String[] REM = {"yaad rakho", "yaad rakhna", "yad rakho", "याद रखो", "याद रखना", "یاد رکھو", "یاد رکھنا", "remember"};
        for (String w : REM) {
            int ri = low.indexOf(w);
            if (ri >= 0) {
                String fact = (low.substring(0, ri) + " " + low.substring(ri + w.length())).trim();
                fact = roman(fact).replaceAll("\\s+", " ").trim();
                if (fact.length() > 2) {
                    saveMemory(fact);
                    sendNudge("(System: ShutUp saved this to his memories: '" + fact
                        + "'. Tell him in a few words that you will remember it.)");
                }
                return;
            }
        }
        // --- gestures: notification panel, swipe left / right, scroll down / up
        String[][] gw = {NOTIF_W, LEFT_W, RIGHT_W, UP_W, DOWN_W};
        final String[] gcmd = {"notifications", "swipeleft", "swiperight", "scrollup", "scrolldown"};
        String[] gsay = {"opened the notification panel", "swiped left", "swiped right", "scrolled up", "scrolled down"};
        for (int gi = 0; gi < gw.length; gi++) {
            for (String w : gw[gi]) if (low.contains(w)) {
                final String c = gcmd[gi];
                bg.post(new Runnable() { public void run() { AffiAccess.run(c); } });
                sendNudge("(System: ShutUp " + gsay[gi] + " for him. Just say 'theek hai'.)");
                return;
            }
        }
        // --- open an app ("brave kholo", "chrome open karo"), back, home: done here, not by Gemini
        String clean = " " + low.replaceAll("[.,!?\u0964\u061f]", " ").replaceAll("\\s+", " ").trim() + " ";
        int oi = -1; String ow = null;
        for (String w : OPEN_W) {
            int i = clean.lastIndexOf(" " + w + " ");
            if (i > oi) { oi = i; ow = w; }
        }
        if (oi >= 0 && search && AffiDo.findSite(low) >= 0) oi = -1;   // "play store kholo aur X search": search there directly
        if (oi >= 0) {
            String[] before = clean.substring(0, oi).trim().split(" ");
            if (oi == 0 || clean.substring(0, oi).trim().length() == 0) {      // "open alibaba" / "kholo daraz"
                String after = clean.substring(Math.min(clean.length(), oi + ow.length() + 2)).trim();
                String[] aw = after.split(" ");
                java.util.List<String> keep = new java.util.ArrayList<String>();
                for (String w : aw) {
                    if (w.length() == 0) continue;
                    boolean isSearch = false;
                    for (String sw : SEARCH_W) if (w.contains(sw)) isSearch = true;
                    if (isSearch || w.equals("aur") || w.equals("और") || w.equals("اور") || w.equals("and")) break;
                    keep.add(w);
                    if (keep.size() >= 3) break;
                }
                before = keep.toArray(new String[0]);
            }
            StringBuilder nm = new StringBuilder();
            for (int i = Math.max(0, before.length - 3); i < before.length; i++) {
                String w = before[i];
                if (w.length() == 0 || NAME_STOP.contains(w)) continue;
                if (APP_NAMES.containsKey(w)) w = APP_NAMES.get(w);
                nm.append(w).append(' ');
            }
            final String name = nm.toString().trim();
            if (name.length() > 0 && System.currentTimeMillis() - lastAuto > 2500) {
                lastAuto = System.currentTimeMillis();
                final boolean thenSearch = search, thenRead = read;
                final String lowF = name + " " + clean.substring(Math.min(clean.length(), oi + ow.length() + 1));
                new Thread(new Runnable() {
                    public void run() {
                        String got = openBySound(name);
                        if (got == null) {
                            String nmR = roman(name).trim();
                            // nothing is opened here: misheard words used to throw him into the Play Store
                            sendNudge("(System: no app called '" + nmR + "' was found on his phone, so nothing was opened."
                                + " If he really asked for an app, tell him in one short line to say the name again, or to"
                                + " say '<name> install karo'. If he was only talking, just answer him. Do NOT open the"
                                + " Play Store.)");
                            return;
                        }
                        if (!thenSearch && !thenRead)
                            sendNudge("(System: ShutUp has opened " + got + " for him. Say in a few words that it is open.)");
                        if (thenSearch || thenRead) {
                            lastAuto = 0;
                            synchronized (jHeard) { jHeard.append(lowF); jHeardAt = 0; }
                        }
                    }
                }).start();
                return;              // search / read (if asked) runs on the next check, after the app is open
            }
        }
        for (String w : BACK_W) if (low.contains(w)) {
            bg.post(new Runnable() { public void run() { AffiAccess.run("back"); } });
            sendNudge("(System: ShutUp pressed Back for him. Just say 'theek hai'.)");
            return;
        }
        for (String w : HOME_W) if (low.contains(w)) {
            bg.post(new Runnable() { public void run() { AffiAccess.run("home"); } });
            sendNudge("(System: ShutUp went to the home screen for him. Just say 'theek hai'.)");
            return;
        }
        if (!search && !read) return;
        if (System.currentTimeMillis() - lastAuto < 4000) return;
        lastAuto = System.currentTimeMillis();
        wantPkg = (low.contains("brave") || low.contains("ब्रेव") || low.contains("ब्रू") || low.contains("brew"))
                ? "com.brave.browser"
                : (low.contains("chrome") || low.contains("क्रोम")) ? "com.android.chrome" : "";
        if (search) {
            int site = AffiDo.findSite(low);
            String src = site >= 0 ? AffiDo.withoutSite(site, low) : low;
            StringBuilder q = new StringBuilder();
            for (String w : src.replaceAll("[.,!?\u0964\u061f]", " ").split("\\s+")) {
                if (w.length() == 0 || STOP.contains(w)) continue;
                q.append(w).append(' ');
            }
            String qs = roman(q.toString().trim()).replaceAll("(?i)(^| )(per|app|in|ایپ)( |$)", " ").replaceAll("\\s+", " ").trim();
            if (qs.length() == 0) return;
            wantSite = site;
            eyes(null, "phone_action", "search_read", qs);
        } else {
            eyes(null, "phone_action", "read_screen", "");
        }
    }

    private static volatile int wantSite = -1;

    private static void eyes(final String id, final String name, final String act, final String q0) {
        int s0 = wantSite;
        wantSite = -1;
        if (s0 < 0 && act.equals("search_read")) s0 = AffiDo.findSite(q0);
        final int site = s0;
        final String q = site >= 0 ? AffiDo.withoutSite(site, q0)
                .replaceAll("(?i)(^| )(pe|par|per|mein|me|on|in|app)( |$)", " ").replaceAll("\\s+", " ").trim() : q0;
        new Thread(new Runnable() {
            public void run() {
                try {
                    String where = "";
                    if (act.equals("search_read") && q.length() > 0 && site >= 0) {
                        where = AffiDo.searchOn(site, q);
                        Thread.sleep(3500);
                    } else if (act.equals("search_read") && q.length() > 0 && searchIn(q, wantPkg)) {
                        Thread.sleep(3500);
                    } else if (act.equals("search_read") && q.length() > 0) {
                        final java.util.concurrent.CountDownLatch done = new java.util.concurrent.CountDownLatch(1);
                        JSONObject call = new JSONObject().put("args", new JSONObject().put("a", "search").put("q", q));
                        AffiDo.runAsync(call, new AffiDo.Callback() {
                            public void done(String r) { done.countDown(); }
                        });
                        done.await(3, TimeUnit.SECONDS);
                        Thread.sleep(3500);                     // let the results page load
                    }
                    String text = "";
                    try { text = AffiAccess.screenText(); } catch (Throwable ignored) { }
                    boolean pic = false;
                    if (sendPictures && AffiShot.take()) {
                        for (int i = 0; i < 30 && "busy".equals(AffiShot.state()); i++) Thread.sleep(100);
                        if ("ok".equals(AffiShot.state())) {
                            sendImage(AffiShot.b64());
                            pic = true;
                        }
                    }
                    String res;
                    if (AffiAccess.instance == null)
                        res = "Accessibility (ShutUp) is off - ask him to turn it on in Settings > Accessibility.";
                    else if (text.length() == 0 && !pic)
                        res = "Could not read this screen (maybe a banking/password app).";
                    else
                        res = (pic ? "A picture of his screen was just sent to you - look at it. " : "")
                            + "Text on the screen: " + (text.length() > 2500 ? text.substring(0, 2500) : text)
                            + " -- Now tell him out loud what is there / read it to him, in his language.";
                    if (id == null) sendNudge("(System: he asked you to " + (act.equals("search_read")
                            ? "search '" + q + "'" + (where.length() > 0 ? " (" + where + ")" : "")
                              + " - the results page is open now. " : "read his screen. ")
                            + res + ")");
                    else sendToolResult(id, name, res);
                } catch (Exception e) {
                    if (id == null) sendNudge("(System: reading his screen failed - tell him briefly.)");
                    else sendToolResult(id, name, "screen read failed: " + e.getMessage());
                }
            }
        }).start();
    }

    /** A picture (JPEG, base64) of his screen, so Gemini can see it. */
    public static void sendImage(String b64) {
        try {
            WebSocket w = ws;
            if (w == null || b64 == null || b64.length() == 0) return;
            JSONObject img = new JSONObject().put("realtimeInput", new JSONObject()
                    .put("video", new JSONObject().put("data", b64).put("mimeType", "image/jpeg")));
            w.send(img.toString());
        } catch (Exception ignored) { }
    }

    // saved so a dropped call can come back by itself (same conversation)
    private static String cKey, cModel, cVoice, cSys, cTools;
    private static volatile String resumeHandle = null;
    private static volatile int retries = 0;
    private static final android.os.Handler bg = new android.os.Handler(android.os.Looper.getMainLooper());

    public static synchronized void start(String key, String model, String voice,
                                          String systemText, String toolsJson) {
        stop();
        cKey = key; cModel = model; cVoice = voice; cSys = systemText; cTools = toolsJson;
        resumeHandle = null;
        retries = 0;
        plainTried = false;
        error = "";
        running = true;
        lastTalk = System.currentTimeMillis();
        greetPending = true;
        nudges = 0;
        lastHim = lastHer = System.currentTimeMillis();
        connect();
    }

    private static synchronized void connect() {
        if (!running) return;
        st = "connecting";
        if (http == null) {
            http = new OkHttpClient.Builder().readTimeout(0, TimeUnit.MILLISECONDS)
                    .connectTimeout(10, TimeUnit.SECONDS)
                    .pingInterval(15, TimeUnit.SECONDS).build();
        }
        String url = "wss://generativelanguage.googleapis.com/ws/"
                + "google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent?key=" + cKey;
        final String setup = buildSetup(cModel, cVoice, cSys, cTools);
        final int sid = ++session;
        ws = http.newWebSocket(new Request.Builder().url(url).build(), new WebSocketListener() {
            @Override public void onOpen(WebSocket s, Response r) { s.send(setup); }
            @Override public void onMessage(WebSocket s, String text) { if (sid == session) handle(text); }
            @Override public void onMessage(WebSocket s, okio.ByteString b) { if (sid == session) handle(b.utf8()); }
            @Override public void onFailure(WebSocket s, Throwable t, Response r) {
                if (sid != session) return;
                String e = String.valueOf(t.getMessage());
                if (r != null) e = "http " + r.code() + " " + e;
                dropped(e, r != null && (r.code() == 400 || r.code() == 401 || r.code() == 403));
            }
            @Override public void onClosing(WebSocket s, int code, String reason) {
                if (sid != session) return;
                try { s.close(1000, null); } catch (Exception ignored) { }
            }
            @Override public void onClosed(WebSocket s, int code, String reason) {
                if (sid != session) return;
                dropped("closed " + code + " " + reason, code == 1007 || code == 1008);
            }
        });
    }

    /** The call dropped: come back by itself (with the same conversation) unless it's fatal. */
    private static volatile boolean plainTried = false;

    private static void dropped(String why, boolean fatal) {
        if (!running) return;
        ws = null;
        if (fatal && !plainTried) {
            // Gemini refused something (1007/1008): try once more the plain way that
            // always worked (no fine tuning, no resume handle) instead of dying
            plainTried = true;
            fatal = false;
            advanced = false;
            resumeHandle = null;
        }
        if (fatal || retries >= 1000) {          // keeps coming back, 24 hours
            error = why;
            st = "error";
            cleanupAudio();
            return;
        }
        retries++;
        st = "connecting";                    // Python sees a normal "connecting", not an error
        long wait = Math.min(8000, 300L * (1L << Math.min(retries, 5)));
        bg.postDelayed(new Runnable() {
            public void run() { connect(); }
        }, wait);
    }

    /** Gemini says the session will end soon: open a new one now, carry on talking. */
    private static void renew() {
        final WebSocket old = ws;
        session++;                              // old socket's messages are ignored now
        ws = null;
        bg.post(new Runnable() {
            public void run() {
                connect();
                try { if (old != null) old.close(1000, "renew"); } catch (Exception ignored) { }
            }
        });
    }

    private static String buildSetup(String model, String voice, String systemText, String toolsJson) {
        try {
            JSONObject gen = new JSONObject();
            gen.put("responseModalities", new JSONArray().put("AUDIO"));
            gen.put("speechConfig", new JSONObject().put("voiceConfig", new JSONObject()
                    .put("prebuiltVoiceConfig", new JSONObject().put("voiceName", voice))));
            JSONObject setup = new JSONObject();
            setup.put("model", model.startsWith("models/") ? model : "models/" + model);
            setup.put("generationConfig", gen);
            String sys = systemText + " He talks slowly and mixes Urdu, Punjabi and English: "
                    + "wait for him to finish, understand the meaning even if words are unclear, and "
                    + "ask him to repeat only when you really could not understand. Do phone jobs "
                    + "at once with the tools, no confirmation questions. Do exactly what he says, nothing else. "
                    + "Never open Google or a web search unless he clearly says search / dhoondo / talash: "
                    + "for questions, answer from your own knowledge. When he says to open an app, ShutUp opens it "
                    + "itself - do not call a tool for it and do not open a browser instead.";
            try { sys = sys + AffiAgent.memoryBlock(); } catch (Throwable ignored) { }
            setup.put("systemInstruction", new JSONObject().put("parts",
                    new JSONArray().put(new JSONObject().put("text", sys))));
            if (advanced) {
                // he speaks slowly: catch soft starts, don't cut him in a short pause (~0.8 s)
                JSONObject aad = new JSONObject()
                        .put("startOfSpeechSensitivity", "START_SENSITIVITY_HIGH")
                        .put("endOfSpeechSensitivity", "END_SENSITIVITY_HIGH")
                        .put("prefixPaddingMs", 200)
                        .put("silenceDurationMs", 480);   // same as MYRA: answers right after he stops  // answer right after he stops
                setup.put("realtimeInputConfig", new JSONObject()
                        .put("automaticActivityDetection", aad)
                        .put("activityHandling", "START_OF_ACTIVITY_INTERRUPTS"));
                setup.put("contextWindowCompression", new JSONObject()
                        .put("slidingWindow", new JSONObject()));
            }
            if (advanced) {
                JSONObject res = new JSONObject();
                if (resumeHandle != null) res.put("handle", resumeHandle);
                setup.put("sessionResumption", res);
            }
            setup.put("inputAudioTranscription", new JSONObject());
            setup.put("outputAudioTranscription", new JSONObject());
            JSONArray tools = (toolsJson != null && toolsJson.length() > 2) ? new JSONArray(toolsJson) : new JSONArray();
            try {
                JSONObject holder = null;
                for (int i = 0; i < tools.length(); i++)
                    if (tools.optJSONObject(i) != null && tools.getJSONObject(i).has("functionDeclarations")) { holder = tools.getJSONObject(i); break; }
                if (holder == null) { holder = new JSONObject().put("functionDeclarations", new JSONArray()); tools.put(holder); }
                JSONArray fd = holder.getJSONArray("functionDeclarations");
                java.util.Set<String> have = new java.util.HashSet<String>();
                for (int i = 0; i < fd.length(); i++) have.add(fd.getJSONObject(i).optString("name"));
                JSONArray mine = AffiAgent.liveTools();
                for (int i = 0; i < mine.length(); i++) if (!have.contains(mine.getJSONObject(i).optString("name"))) fd.put(mine.getJSONObject(i));
            } catch (Throwable ignored) { }
            if (tools.length() > 0) setup.put("tools", tools);
            return new JSONObject().put("setup", setup).toString();
        } catch (Exception e) {
            return "{}";
        }
    }

    private static void handle(String text) {
        try {
            JSONObject m = new JSONObject(text);
            if (m.has("setupComplete")) {
                st = "live";
                retries = 0;
                if (rec == null || out == null) startAudio();   // a reconnect keeps the same audio
                if (greetPending) {
                    greetPending = false;
                    bg.postDelayed(new Runnable() { public void run() {
                        sendNudge("(System: the call just started. Greet him yourself in ONE short "
                            + "warm line in Roman Urdu, e.g. 'Haan ji, kya haal hai? Main sun rahi hoon.' "
                            + "Then stop and listen.)");
                    } }, 400);
                }
                startNudger();
                return;
            }
            JSONObject ru = m.optJSONObject("sessionResumptionUpdate");
            if (ru != null) {
                if (ru.optBoolean("resumable", true) && ru.optString("newHandle", "").length() > 0)
                    resumeHandle = ru.optString("newHandle");
                return;
            }
            if (m.has("goAway")) {
                renew();
                return;
            }
            if (m.has("toolCall")) {
                JSONArray calls = m.getJSONObject("toolCall").optJSONArray("functionCalls");
                if (calls != null) for (int i = 0; i < calls.length(); i++) doTool(calls.getJSONObject(i));
                return;
            }
            JSONObject sc = m.optJSONObject("serverContent");
            if (sc == null) return;
            if (sc.optBoolean("interrupted")) {
                playQ.clear();
                if (out != null) { try { out.pause(); out.flush(); out.play(); } catch (Exception ignored) { } }
            }
            JSONObject it = sc.optJSONObject("inputTranscription");
            if (it != null && isStop(it.optString("text"))) {
                // he said stop: cut her voice now and drop the rest of this answer
                hushUntil = System.currentTimeMillis() + 6000;
                playQ.clear();
                if (out != null) { try { out.pause(); out.flush(); out.play(); } catch (Exception ignored) { } }
            }
            if (sc.optBoolean("turnComplete") && hushUntil > 0) hushUntil = Math.min(hushUntil, System.currentTimeMillis() + 300);
            if (it != null) AffiAgent.diaryHim(clean(it.optString("text")));
            if (sc.optJSONObject("outputTranscription") != null) AffiAgent.diaryHer(clean(sc.optJSONObject("outputTranscription").optString("text")));
            if (sc.optBoolean("turnComplete")) AffiAgent.diaryTurn();
            if (it != null) { String ht = clean(it.optString("text")); if (ht.trim().length() > 0) { lastHim = System.currentTimeMillis(); nudges = 0; heardPiece(ht); } synchronized (AffiLive.class) { heard.append(ht); } }
            JSONObject ot = sc.optJSONObject("outputTranscription");
            if (ot != null) synchronized (AffiLive.class) { said.append(clean(ot.optString("text"))); }
            JSONObject turn = sc.optJSONObject("modelTurn");
            if (turn != null) {
                JSONArray parts = turn.optJSONArray("parts");
                if (parts != null) for (int i = 0; i < parts.length(); i++) {
                    JSONObject d = parts.getJSONObject(i).optJSONObject("inlineData");
                    if (d != null) {
                        // never write on the network thread: the player thread plays it
                        if (System.currentTimeMillis() < hushUntil) continue;   // he said "bas karo"
                        playQ.offer(Base64.decode(d.optString("data"), Base64.DEFAULT));
                        lastTalk = System.currentTimeMillis();
                        lastHer = lastTalk;
                    }
                }
            }
        } catch (Exception e) {
            error = "msg: " + e.getMessage();
        }
    }

    private static volatile long lastToolRes = 0;
    private static volatile boolean toolNudged = true;

    public static void sendToolResult(String id, String name, String result) {
        if (result != null && result.length() > 3000) result = result.substring(0, 3000);
        lastToolRes = System.currentTimeMillis();
        toolNudged = false;
        try {
            JSONObject resp = new JSONObject().put("id", id).put("name", name)
                    .put("response", new JSONObject().put("result", result));
            JSONObject msg = new JSONObject().put("toolResponse", new JSONObject()
                    .put("functionResponses", new JSONArray().put(resp)));
            if (ws != null) ws.send(msg.toString());
        } catch (Exception ignored) { }
    }

    /** Text typed in the app, sent into the same live conversation. */
    public static void sendText(String text) {
        try {
            JSONObject turn = new JSONObject().put("role", "user").put("parts",
                    new JSONArray().put(new JSONObject().put("text", text)));
            JSONObject msg = new JSONObject().put("clientContent", new JSONObject()
                    .put("turns", new JSONArray().put(turn)).put("turnComplete", true));
            if (ws != null) ws.send(msg.toString());
        } catch (Exception ignored) { }
    }

    private static volatile boolean btOn = false;
    private static volatile boolean headset = false;

    /** If Bluetooth earbuds/headset are connected, route the call (mic + voice) to them. */
    private static android.media.AudioDeviceInfo useEarbuds() {
        btOn = false;
        headset = false;
        micName = "phone";
        try {
            android.content.Context c = AffiDo.app;
            if (c == null) return null;
            android.media.AudioManager am = (android.media.AudioManager) c.getSystemService(android.content.Context.AUDIO_SERVICE);
            // wired hands-free / USB headset: use its mic directly
            for (android.media.AudioDeviceInfo i : am.getDevices(android.media.AudioManager.GET_DEVICES_INPUTS)) {
                int t = i.getType();
                if (t == android.media.AudioDeviceInfo.TYPE_WIRED_HEADSET || t == 22 /* TYPE_USB_HEADSET */) {
                    micName = "handsfree";
                    headset = true;
                    return i;
                }
            }
            if (android.os.Build.VERSION.SDK_INT >= 31) {
                for (android.media.AudioDeviceInfo d : am.getAvailableCommunicationDevices()) {
                    if (d.getType() == android.media.AudioDeviceInfo.TYPE_BLUETOOTH_SCO
                            || d.getType() == 26 /* TYPE_BLE_HEADSET */) {
                        if (am.setCommunicationDevice(d)) {
                            for (int w = 0; w < 30; w++) {            // up to 3 s for the earbuds mic
                                android.media.AudioDeviceInfo cur = am.getCommunicationDevice();
                                if (cur != null && cur.getId() == d.getId()) break;
                                try { Thread.sleep(100); } catch (Exception ignored) { }
                            }
                            try { Thread.sleep(400); } catch (Exception ignored) { }
                            btOn = true;
                            micName = "earbuds";
                            for (android.media.AudioDeviceInfo i : am.getDevices(android.media.AudioManager.GET_DEVICES_INPUTS))
                                if (i.getType() == d.getType()) return i;
                            return null;
                        }
                    }
                }
            } else {
                for (android.media.AudioDeviceInfo i : am.getDevices(android.media.AudioManager.GET_DEVICES_INPUTS)) {
                    if (i.getType() == android.media.AudioDeviceInfo.TYPE_BLUETOOTH_SCO) {
                        am.setMode(android.media.AudioManager.MODE_IN_COMMUNICATION);
                        am.startBluetoothSco();
                        am.setBluetoothScoOn(true);
                        for (int w = 0; w < 30 && !am.isBluetoothScoOn(); w++) {
                            try { Thread.sleep(100); } catch (Exception ignored) { }
                        }
                        try { Thread.sleep(400); } catch (Exception ignored) { }
                        btOn = true;
                        micName = "earbuds";
                        return i;
                    }
                }
            }
        } catch (Throwable ignored) { }
        return null;
    }

    private static void releaseEarbuds() {
        if (!btOn) return;
        btOn = false;
        try {
            android.media.AudioManager am = (android.media.AudioManager) AffiDo.app.getSystemService(android.content.Context.AUDIO_SERVICE);
            if (android.os.Build.VERSION.SDK_INT >= 31) am.clearCommunicationDevice();
            else { am.setBluetoothScoOn(false); am.stopBluetoothSco(); am.setMode(android.media.AudioManager.MODE_NORMAL); }
        } catch (Throwable ignored) { }
    }

    /** Text that makes her speak by herself (sent as live input, not as a chat turn). */
    public static void nudge(String text) { sendNudge(text); }
    public static String lastError() { return error; }
    public static String key() { return cKey; }

    private static void sendNudge(String text) {
        try {
            WebSocket w = ws;
            if (w == null || !"live".equals(st)) return;
            JSONObject msg = new JSONObject().put("realtimeInput", new JSONObject().put("text", text));
            w.send(msg.toString());
            lastNudge = System.currentTimeMillis();
            lastTalk = lastNudge;
        } catch (Exception ignored) { }
    }

    private static Thread nudger;
    private static volatile long lastWatch = 0;
    private static volatile int lastScreenHash = 0;
    public static volatile boolean watchOn = true;
    public static void setWatch(boolean on) { watchOn = on; }
    private static final String[] RISK = {"you have won", "you won", "congratulations", "lottery",
            "prize", "claim now", "otp", "one time password", "verification code", "do not share",
            "password", "pin code", "cvv", "card number", "bank account", "virus", "infected",
            "your phone is", "urgent", "suspended", "blocked", "verify your account", "wire",
            "gift card", "crypto", "investment", "double your", "error", "failed", "not responding",
            "jeet", "inaam", "mubarak ho", "lucky draw", "account band"};

    /** Watches the screen while the call is on: if a new page has scam / warning words, she tells him. */
    private static void watchScreen() {
        try {
            if (!watchOn || AffiAccess.instance == null || !"live".equals(st) || !playQ.isEmpty()) return;
            if (AffiDo.isPrivate(AffiAccess.currentPkg())) return;
            String pkg = AffiAccess.currentPkg();
            if (pkg != null && pkg.contains("org.affi")) return;          // ShutUp itself
            String t = AffiAccess.screenText();
            if (t == null || t.length() < 20) return;
            int h = t.hashCode();
            if (h == lastScreenHash) return;
            lastScreenHash = h;
            String low = t.toLowerCase(java.util.Locale.ROOT);
            String hit = null;
            for (String w : RISK) if (low.contains(w)) { hit = w; break; }
            if (hit == null) return;
            sendNudge("(System: you are watching his screen. A new screen just appeared with '" + hit
                + "' on it. Screen text: " + (t.length() > 1500 ? t.substring(0, 1500) : t)
                + " -- If anything looks wrong, risky, a scam, an error or a warning, tell him in one or "
                + "two short lines what it says and where. If it is harmless, say nothing.)");
        } catch (Throwable ignored) { }
    }

    /** If both are quiet for a while she starts talking again herself (max 2 times in a row). */
    private static synchronized void startNudger() {
        if (nudger != null && nudger.isAlive()) return;
        nudger = new Thread(new Runnable() {
            public void run() {
                while (running) {
                    try { Thread.sleep(1000); } catch (Exception e) { return; }
                    long now = System.currentTimeMillis();
                    lastTalk = now;                                   // call mode: never sleeps
                    try { checkHeard(); } catch (Throwable ignored) { }
                    if (now - lastWatch > 3000) { lastWatch = now; watchScreen(); }
                    if (!toolNudged && now - lastToolRes > 5000 && lastHer < lastToolRes
                            && "live".equals(st) && playQ.isEmpty()) {
                        toolNudged = true;
                        sendNudge("(System: you got the tool result. Now tell him the answer out loud "
                            + "in his language, short and clear.)");
                        continue;
                    }
                    if (!chatty || !"live".equals(st) || !playQ.isEmpty()) continue;
                    if (now - lastHim < 14000 || now - lastHer < 14000 || now - lastNudge < 25000) continue;
                    if (nudges >= 2) continue;
                    nudges++;
                    sendNudge("(System: he has been quiet. Say ONE short natural line yourself in his "
                        + "language - a friendly question, a fun fact or a new light topic, matching the "
                        + "mood of the talk so far. Then stop and listen.)");
                }
            }
        });
        nudger.setDaemon(true);
        nudger.start();
    }

    private static void startAudio() {
        try {
            int outBuf = AudioTrack.getMinBufferSize(24000, AudioFormat.CHANNEL_OUT_MONO,
                    AudioFormat.ENCODING_PCM_16BIT);
            out = new AudioTrack(new AudioAttributes.Builder()
                    .setUsage(btOn ? AudioAttributes.USAGE_VOICE_COMMUNICATION : AudioAttributes.USAGE_ASSISTANT)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build(),
                    new AudioFormat.Builder().setSampleRate(24000)
                            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                            .setChannelMask(AudioFormat.CHANNEL_OUT_MONO).build(),
                    Math.max(outBuf * 4, 48000), AudioTrack.MODE_STREAM, 0);   // ~0.5 s: no gaps
            out.play();
            playQ.clear();
            playThread = new Thread(new Runnable() {
                public void run() {
                    while (running) {
                        try {
                            byte[] pcm = playQ.poll(200, TimeUnit.MILLISECONDS);
                            AudioTrack o = out;
                            if (pcm != null && o != null) o.write(pcm, 0, pcm.length);
                        } catch (Exception ignored) { }
                    }
                }
            });
            playThread.start();
            int inBuf = Math.max(AudioRecord.getMinBufferSize(16000, AudioFormat.CHANNEL_IN_MONO,
                    AudioFormat.ENCODING_PCM_16BIT), 6400);
            android.media.AudioDeviceInfo bt = useEarbuds();
            rec = new AudioRecord(headset ? MediaRecorder.AudioSource.MIC : MediaRecorder.AudioSource.VOICE_COMMUNICATION, 16000,
                    AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, inBuf);
            if (bt != null) { try { rec.setPreferredDevice(bt); } catch (Exception ignored) { } }
            // only the echo canceller stays (so she doesn't hear herself); noise
            // suppression / auto-gain / noise gate are OFF - soft and far voices pass
            boolean onHead = btOn || headset;
            try { if (AcousticEchoCanceler.isAvailable()) { AcousticEchoCanceler ec = AcousticEchoCanceler.create(rec.getAudioSessionId()); if (ec != null) ec.setEnabled(!onHead); } } catch (Exception ignored) { }
            try { if (NoiseSuppressor.isAvailable()) { NoiseSuppressor ns = NoiseSuppressor.create(rec.getAudioSessionId()); if (ns != null) ns.setEnabled(!onHead); /* owner 20 Dec: noise filter for outside sound on the phone mic / loudspeaker; earbuds keep their own (unchanged) */ } } catch (Exception ignored) { }
            try { if (AutomaticGainControl.isAvailable()) { AutomaticGainControl ag = AutomaticGainControl.create(rec.getAudioSessionId()); if (ag != null) ag.setEnabled(false); } } catch (Exception ignored) { }
            rec.startRecording();
            micThread = new Thread(new Runnable() {
                public void run() {
                    byte[] buf = new byte[1280];                    // 40 ms, faster reaction
                    while (running && rec != null) {
                        int n = rec.read(buf, 0, buf.length);
                        if (n <= 0) continue;
                        long sum = 0;
                        for (int i = 0; i + 1 < n; i += 2) {
                            short v = (short) ((buf[i] & 0xff) | (buf[i + 1] << 8));
                            sum += (long) v * v;
                        }
                        int raw = (int) Math.sqrt(sum / Math.max(1, n / 2));
                        // digital boost: quiet / far voice is raised up to 4x, loud stays as is
                        float want = raw < 120 ? 1f : Math.max(1f, Math.min(4f, 2500f / raw));
                        gain = want < gain ? want : gain * 0.95f + want * 0.05f;
                        if (gain > 1.05f) {
                            for (int i = 0; i + 1 < n; i += 2) {
                                int v = (short) ((buf[i] & 0xff) | (buf[i + 1] << 8));
                                v = (int) (v * gain);
                                if (v > 32767) v = 32767; else if (v < -32768) v = -32768;
                                buf[i] = (byte) v; buf[i + 1] = (byte) (v >> 8);
                            }
                        }
                        level = (int) (raw * gain);
                        if (raw > 1200) lastHim = System.currentTimeMillis();
                        if (level > 900) lastTalk = System.currentTimeMillis();
                        // noise gate: learn the room's background level, send steady
                        // background noise as silence so Gemini only hears his voice
                        if (raw < noiseFloor * 2.5) noiseFloor = noiseFloor * 0.98 + raw * 0.02;
                        else noiseFloor = noiseFloor * 0.999 + raw * 0.001;
                        if (noiseFloor < 30) noiseFloor = 30;
                        long now = System.currentTimeMillis();
                        // tiny fixed gate (not the old filter): only when it is really quiet for
                        // 0.4 s is pure silence sent, so Gemini knows he stopped and answers.
                        // Any voice, even soft/far (raw >= 110), always passes.
                        if (raw >= Math.min(400.0, Math.max(110.0, noiseFloor * 1.8))) lastVoice = now;
                        if (now - lastVoice > 400) java.util.Arrays.fill(buf, 0, n, (byte) 0);
                        // barrier: on the loudspeaker her own voice must not come back into the mic.
                        // While she is speaking (and 0.3 s after) the mic sends silence, unless he
                        // talks loudly over her. Earbuds/hands-free don't need this (no echo there).
                        if (!btOn && !headset && (!playQ.isEmpty() || now - lastHer < 700) && raw < 2500)
                            java.util.Arrays.fill(buf, 0, n, (byte) 0);
                        try {
                            String b64 = Base64.encodeToString(buf, 0, n, Base64.NO_WRAP);
                            JSONObject msg = new JSONObject().put("realtimeInput", new JSONObject()
                                    .put("audio", new JSONObject().put("data", b64)
                                            .put("mimeType", "audio/pcm;rate=16000")));
                            // audio only after Gemini accepted the setup on THIS socket
                            // (audio sent before setup = 1007 "content type not supported")
                            WebSocket w = ws;
                            if (w != null && "live".equals(st)) w.send(msg.toString());
                        } catch (Exception ignored) { }
                    }
                }
            });
            micThread.start();
        } catch (Exception e) {
            error = "audio: " + e.getMessage();
            st = "error";
        }
    }

    private static void cleanupAudio() {
        running = false;
        try { if (rec != null) { rec.stop(); rec.release(); } } catch (Exception ignored) { }
        rec = null;
        try { if (out != null) { out.stop(); out.release(); } } catch (Exception ignored) { }
        out = null;
        releaseEarbuds();
    }

    public static synchronized void stop() {
        session++;
        running = false;
        bg.removeCallbacksAndMessages(null);
        playQ.clear();
        try { if (ws != null) ws.close(1000, "bye"); } catch (Exception ignored) { }
        ws = null;
        cleanupAudio();
        st = "off";
    }
}
