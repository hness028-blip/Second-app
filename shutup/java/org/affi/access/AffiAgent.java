package org.affi.access;

import android.util.Base64;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileWriter;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.net.URLEncoder;

/**
 * ShutUp's own engineer ("agent"). Runs in the background with Gemini (text, function calling):
 * it reads and changes the owner's apps in GitHub (Second, SHUT UP Control, ShutUp itself, the server),
 * starts their builds, reads build errors and fixes them, does owner jobs in Second (VIP, gold, roles)
 * and reads ShutUp's own crash log. It also gives Live a permanent memory, weather and a web answer.
 * Nothing here touches the microphone or the voice.
 */
public class AffiAgent {
    static final String SERVER = "https://shutup.hness028.workers.dev";
    static final String REPO = "/repos/hness028-blip/Second-app";
    static final String[] MODELS = {"gemini-flash-latest", "gemini-3.8-flash", "gemini-3.6-flash", "gemini-2.5-flash"};
    static volatile String goodModel = null;

    public static volatile String status = "idle";
    public static volatile String lastResult = "";
    private static volatile boolean busy = false;
    private static final StringBuilder log = new StringBuilder();

    // ------------------------------------------------------------------ files
    static File dir() { return AffiDo.app != null ? AffiDo.app.getFilesDir() : new File("."); }

    static String readFile(File f) {
        try {
            if (!f.exists()) return "";
            InputStream in = new FileInputStream(f);
            ByteArrayOutputStream b = new ByteArrayOutputStream();
            byte[] buf = new byte[8192]; int n;
            while ((n = in.read(buf)) > 0) b.write(buf, 0, n);
            in.close();
            return b.toString("UTF-8");
        } catch (Throwable e) { return ""; }
    }

    static void append(String name, String line) {
        try {
            FileWriter w = new FileWriter(new File(dir(), name), true);
            w.write(line.replace("\n", " ").trim() + "\n");
            w.close();
        } catch (Throwable ignored) { }
    }

    /** a file anywhere under the app's files folder (Kivy keeps its own files one level down) */
    static File find(String name) {
        File d = dir();
        File f = new File(d, name);
        if (f.exists()) return f;
        File[] kids = d.listFiles();
        if (kids != null) for (File k : kids) if (k.isDirectory()) {
            File g = new File(k, name);
            if (g.exists()) return g;
        }
        File p = d.getParentFile();
        if (p != null) {
            File[] ps = p.listFiles();
            if (ps != null) for (File k : ps) if (k.isDirectory()) {
                File g = new File(k, name);
                if (g.exists()) return g;
            }
        }
        return f;
    }

    // ------------------------------------------------------------------ permanent memory + conversation diary
    public static void remember(String fact) {
        if (fact == null || fact.trim().length() < 2) return;
        String day = new java.text.SimpleDateFormat("yyyy-MM-dd").format(new java.util.Date());
        append("forever_memory.txt", day + ": " + fact.trim());
    }

    private static final StringBuilder dHim = new StringBuilder(), dHer = new StringBuilder();
    public static void diaryHim(String t) { synchronized (dHim) { dHim.append(t); } }
    public static void diaryHer(String t) { synchronized (dHim) { dHer.append(t); } }

    /** one finished turn goes into the diary file (kept to the last ~400 lines) */
    public static void diaryTurn() {
        String h, s;
        synchronized (dHim) { h = dHim.toString().trim(); s = dHer.toString().trim(); dHim.setLength(0); dHer.setLength(0); }
        if (h.length() == 0 && s.length() == 0) return;
        String t = new java.text.SimpleDateFormat("MM-dd HH:mm").format(new java.util.Date());
        if (h.length() > 0) append("live_diary.txt", t + " He: " + h);
        if (s.length() > 0) append("live_diary.txt", t + " You: " + s);
        try {
            File f = new File(dir(), "live_diary.txt");
            if (f.length() > 120000) {
                String all = readFile(f);
                String keep = all.substring(all.length() - 80000);
                keep = keep.substring(keep.indexOf('\n') + 1);
                FileWriter w = new FileWriter(f, false); w.write(keep); w.close();
            }
        } catch (Throwable ignored) { }
    }

    static String tail(String s, int max) {
        if (s.length() <= max) return s;
        s = s.substring(s.length() - max);
        int i = s.indexOf('\n');
        return i >= 0 ? s.substring(i + 1) : s;
    }

    /** added to Live's instructions on every (re)connect, so she never forgets */
    public static String memoryBlock() {
        StringBuilder b = new StringBuilder();
        if (ownerPass().length() > 0) b.append(" YOUR ENGINEER POWERS: he owns the voice-chat app Second, the owner app SHUT UP Control, the server, "
                + "and you (ShutUp). With the tool shutup_agent you can look at and change any of them, fix bugs (also your "
                + "own), build new versions, check builds, and do owner jobs in Second (VIP, gold, roles, settings). "
                + "Whenever he asks for any job about his apps or code, or about your own errors, call shutup_agent with the full "
                + "job in his words; tell him in one line you started, and report when it is done. agent_status tells what "
                + "it is doing. Use weather for weather and web_answer for anything current (news, prices, scores, facts "
                + "you are not sure of) - these do not open any app. When he tells you something about himself, his people, "
                + "plans or wishes, call remember_forever. ");
        b.append(" WEATHER: for every weather / mausam question call the weather tool (not affi_tool, not a browser); "
                + "with no city named send an empty place. For news / prices / anything current call web_answer. ");
        b.append(" FREE HAND: you are a full AI, not a command list. Answer ANY question on any subject (how things work, work, "
                + "cars, health, law, cooking, religion, business, coding, study) from your own knowledge, like an expert friend; "
                + "for anything that changes with time or that you are unsure of use web_answer first, and if you still do not "
                + "know, say so - never invent. Understand what he MEANS even when words are misheard or incomplete. When he gives a "
                + "job, work out the steps yourself and finish the whole job with your tools without asking him about each step; for "
                + "example a place near him: phone_action maps, then read_screen, then tell him the best one. Only one limit: start a "
                + "phone job only when he asked for it, do that job and nothing extra, and before sending a message, calling, "
                + "paying or deleting be sure who and what he means. ");
        b.append(" GAS: for the cheapest gas / petrol near him call cheap_gas, with navigate yes when he wants the location set. ");
        String mem = tail(readFile(new File(dir(), "forever_memory.txt")), 6000);
        if (mem.length() > 0) b.append(" THINGS YOU REMEMBER FOREVER (from him, newest last): ").append(mem.replace("\n", " | "));
        String diary = tail(readFile(new File(dir(), "live_diary.txt")), 7000);
        if (diary.length() > 0) b.append(" YOUR EARLIER CONVERSATION WITH HIM (newest last; you remember all of it, never say he "
                + "did not ask something that is here): ").append(diary.replace("\n", " | "));
        if (lastResult.length() > 0) b.append(" LAST ENGINEER JOB RESULT: ").append(lastResult);
        return b.toString();
    }

    // ------------------------------------------------------------------ Live tools
    public static JSONArray liveTools() {
        JSONArray a = new JSONArray();
        try {
            if (ownerPass().length() > 0) a.put(fn("shutup_agent", "Your engineer. Give it ANY job about his apps (Second, SHUT UP Control, ShutUp itself, "
                    + "the server): add or change a feature, fix a bug or crash (also your own), build a new version, check a "
                    + "build, give VIP / gold / a role to an ID, change app settings, explain what the code does. It works in "
                    + "the background and reports back.", "task", "the full job in his words, with every detail"));
            if (ownerPass().length() > 0) a.put(fn("agent_status", "What the engineer is doing now and its last result.", null, null));
            a.put(fn("remember_forever", "Save a fact about him (name, people, plans, likes, wishes) forever.", "fact",
                    "the fact, one short line"));
            a.put(fn("find_file", "Find a file on his phone (photos, videos, documents, downloads, APKs) by part of its name; "
                    + "for files of his apps' code use shutup_agent.", "name", "part of the file name"));
            a.put(fn("weather", "ALWAYS use this for weather / mausam (never affi_tool, never a browser): now, today and tomorrow. "
                    + "If he names no city, send an empty place - his own city is used.", "place", "city name, or empty for his city"));
            a.put(fn("cheap_gas", "Cheapest gas / petrol near him: reads the prices from Google Maps on his phone and can start "
                    + "navigation there. ALWAYS use this for 'gas kahan sasti hai' (not web_answer, not maps). Takes about "
                    + "20 seconds.", "navigate", "yes when he wants the location / way set, else no"));
            a.put(fn("web_answer", "Live answer from Google search for anything current or anything you are unsure of. "
                    + "Opens nothing on the phone.", "question", "the full question"));
        } catch (Exception ignored) { }
        return a;
    }

    static JSONObject fn(String name, String desc, String arg, String argDesc) throws Exception {
        JSONObject f = new JSONObject().put("name", name).put("description", desc);
        if (arg != null) {
            f.put("parameters", new JSONObject().put("type", "OBJECT")
                    .put("properties", new JSONObject().put(arg, new JSONObject().put("type", "STRING").put("description", argDesc)))
                    .put("required", new JSONArray().put(arg)));
        }
        return f;
    }

    public static boolean isMine(String name) {
        return "shutup_agent".equals(name) || "agent_status".equals(name) || "remember_forever".equals(name)
                || "weather".equals(name) || "web_answer".equals(name) || "find_file".equals(name)
                || "cheap_gas".equals(name);
    }

    /** a Live tool call: answered at once (slow work answers when ready) */
    public static void liveCall(final String id, final String name, final JSONObject args, final String key) {
        final String a0 = args == null ? "" : args.optString(
                "task", args.optString("fact", args.optString("place", args.optString("question", args.optString("name", "")))));
        if ("remember_forever".equals(name)) { remember(a0); AffiLive.sendToolResult(id, name, "saved forever"); return; }
        if ("agent_status".equals(name)) {
            AffiLive.sendToolResult(id, name, "now: " + status + (lastResult.length() > 0 ? " | last result: " + lastResult : ""));
            return;
        }
        if ("shutup_agent".equals(name)) {
            String r = start(a0, key);
            AffiLive.sendToolResult(id, name, r);
            return;
        }
        new Thread(new Runnable() { public void run() {
            String r;
            try { r = "cheap_gas".equals(name) ? AffiGas.cheapest(args != null && args.optString("navigate").toLowerCase().startsWith("y"))
                    : "find_file".equals(name) ? phoneFind(a0) : "weather".equals(name) ? weather(a0) : webAnswer(a0, key); }
            catch (Throwable e) { r = "could not get it: " + e.getMessage(); }
            AffiLive.sendToolResult(id, name, r);
        } }).start();
    }

    // ------------------------------------------------------------------ http
    static String http(String method, String url, String body, int timeoutSec) throws Exception {
        HttpURLConnection c = (HttpURLConnection) new URL(url).openConnection();
        c.setRequestMethod(method);
        c.setConnectTimeout(10000);
        c.setReadTimeout(timeoutSec * 1000);
        c.setRequestProperty("User-Agent", "ShutUp");
        if (body != null) {
            c.setDoOutput(true);
            c.setRequestProperty("Content-Type", "application/json");
            OutputStream o = c.getOutputStream();
            o.write(body.getBytes("UTF-8"));
            o.close();
        }
        int code = c.getResponseCode();
        InputStream in = code >= 400 ? c.getErrorStream() : c.getInputStream();
        ByteArrayOutputStream b = new ByteArrayOutputStream();
        if (in != null) { byte[] buf = new byte[8192]; int n; while ((n = in.read(buf)) > 0) b.write(buf, 0, n); in.close(); }
        String s = b.toString("UTF-8");
        if (code >= 400) throw new Exception("http " + code + " " + (s.length() > 300 ? s.substring(0, 300) : s));
        return s;
    }

    static String enc(String s) { try { return URLEncoder.encode(s, "UTF-8"); } catch (Exception e) { return s; } }

    static String weather(String place) throws Exception {
        if (place == null || place.trim().isEmpty()) place = myCity();
        if (place == null || place.trim().isEmpty()) return "Ask him which city.";
        JSONObject g = new JSONObject(http("GET", "https://geocoding-api.open-meteo.com/v1/search?count=1&name=" + enc(place.trim()), null, 20));
        JSONArray rs = g.optJSONArray("results");
        if (rs == null || rs.length() == 0) return "City not found: " + place;
        JSONObject p = rs.getJSONObject(0);
        try { FileWriter fw = new FileWriter(new File(dir(), "weather_city.txt"), false); fw.write(place.trim()); fw.close(); } catch (Throwable ignored) { }
        String u = "https://api.open-meteo.com/v1/forecast?latitude=" + p.optDouble("latitude") + "&longitude=" + p.optDouble("longitude")
                + "&current=temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m"
                + "&daily=temperature_2m_max,temperature_2m_min,precipitation_probability_max,weather_code&forecast_days=2&timezone=auto";
        JSONObject w = new JSONObject(http("GET", u, null, 20));
        JSONObject cur = w.getJSONObject("current");
        JSONObject d = w.getJSONObject("daily");
        return p.optString("name") + ", " + p.optString("country") + ": now " + cur.optDouble("temperature_2m") + "C (feels "
                + cur.optDouble("apparent_temperature") + "C), " + wcode(cur.optInt("weather_code")) + ", humidity "
                + cur.optInt("relative_humidity_2m") + "%, wind " + cur.optDouble("wind_speed_10m") + " km/h. Today "
                + d.getJSONArray("temperature_2m_min").optDouble(0) + " to " + d.getJSONArray("temperature_2m_max").optDouble(0)
                + "C, rain chance " + d.getJSONArray("precipitation_probability_max").optInt(0) + "%. Tomorrow "
                + d.getJSONArray("temperature_2m_min").optDouble(1) + " to " + d.getJSONArray("temperature_2m_max").optDouble(1)
                + "C, " + wcode(d.getJSONArray("weather_code").optInt(1)) + ".";
    }

    /** his city from the last weather he asked, else from his internet connection */
    static String myCity() {
        String last = readFile(new File(dir(), "weather_city.txt")).trim();
        if (last.length() > 0) return last;
        try {
            JSONObject j = new JSONObject(http("GET", "https://ipwho.is/", null, 15));
            return j.optString("city", "");
        } catch (Exception e) { return ""; }
    }

    static String wcode(int c) {
        if (c == 0) return "clear sky";
        if (c <= 3) return "some clouds";
        if (c <= 48) return "fog";
        if (c <= 57) return "drizzle";
        if (c <= 67) return "rain";
        if (c <= 77) return "snow";
        if (c <= 82) return "rain showers";
        if (c <= 86) return "snow showers";
        return "thunderstorm";
    }

    /** Gemini call that tries the newest model first and remembers the one that works */
    private static volatile String serverKey = null;
    static JSONObject gemini(String key, JSONObject req) throws Exception {
        // Live's own key works; a bad / empty key falls back to the owner's server key
        String lk = AffiLive.key();
        if (lk != null && lk.length() > 20) key = lk;
        if ((key == null || key.length() < 20) && serverKey != null) key = serverKey;
        if (key == null || key.length() < 20) key = fetchServerKey();
        try { return gemini1(key, req); }
        catch (Exception e) {
            if (String.valueOf(e.getMessage()).contains("API_KEY_INVALID") || String.valueOf(e.getMessage()).contains("API key not valid")) {
                String k2 = fetchServerKey();
                if (k2.length() > 20 && !k2.equals(key)) return gemini1(k2, req);
            }
            throw e;
        }
    }

    static String fetchServerKey() {
        try {
            String k = http("GET", SERVER + "/key", null, 20).trim();
            if (k.length() > 20 && !k.contains(" ")) serverKey = k;
        } catch (Exception ignored) { }
        return serverKey == null ? "" : serverKey;
    }

    static JSONObject gemini1(String key, JSONObject req) throws Exception {
        if (goodModel == null) {                      // the model that worked last time (saved), so no searching
            String m = readFile(new File(dir(), "agent_model.txt")).trim();
            if (m.length() > 0) goodModel = m;
        }
        Exception last = null;
        String[] order = goodModel != null ? new String[]{goodModel} : MODELS;
        for (int round = 0; round < 2; round++) {
            for (String m : order) {
                try {
                    String r = http("POST", "https://generativelanguage.googleapis.com/v1beta/models/" + m
                            + ":generateContent?key=" + key, req.toString(), 180);
                    if (!m.equals(goodModel)) {
                        try { FileWriter fw = new FileWriter(new File(dir(), "agent_model.txt"), false); fw.write(m); fw.close(); } catch (Throwable ignored) { }
                    }
                    goodModel = m;
                    return new JSONObject(r);
                } catch (Exception e) {
                    last = e;
                    String t = String.valueOf(e.getMessage());
                    if (t.contains("http 429") || t.contains("http 503")) { Thread.sleep(1500); }
                }
            }
            order = MODELS;
            goodModel = null;
        }
        throw last;
    }

    static String webAnswer(String q, String key) throws Exception {
        JSONObject req = new JSONObject()
                .put("contents", new JSONArray().put(new JSONObject().put("role", "user").put("parts",
                        new JSONArray().put(new JSONObject().put("text", q + "\n(Answer short and exact, with today's facts.)")))))
                .put("tools", new JSONArray().put(new JSONObject().put("google_search", new JSONObject())));
        String t = text(gemini(key, req));
        return t.length() > 1500 ? t.substring(0, 1500) : t;
    }

    static String text(JSONObject r) {
        StringBuilder b = new StringBuilder();
        JSONArray cs = r.optJSONArray("candidates");
        if (cs == null || cs.length() == 0) return "";
        JSONObject c = cs.optJSONObject(0).optJSONObject("content");
        JSONArray ps = c == null ? null : c.optJSONArray("parts");
        if (ps != null) for (int i = 0; i < ps.length(); i++) b.append(ps.optJSONObject(i).optString("text", ""));
        return b.toString().trim();
    }

    // ------------------------------------------------------------------ the engineer
    /** owner mode only: password saved AND owner mode switched on in ShutUp */
    static String ownerPass() {
        try {
            JSONObject s = new JSONObject(readFile(find("affi_settings.json")));
            if (!s.optBoolean("owner_ok", false)) return "";
            return s.optString("owner_pass", "");
        } catch (Throwable e) { return ""; }
    }

    public static synchronized String start(final String task, final String key) {
        if (busy) return "The engineer is still busy with: " + status + ". Tell him it will start his new job after this one.";
        final String pass = ownerPass();
        if (pass.length() == 0) return "Not started: this works only in owner mode.";
        busy = true;
        status = "starting: " + task;
        new Thread(new Runnable() { public void run() {
            String r;
            try { r = runJob(task, key, pass); }
            catch (Throwable e) { r = "Engineer stopped with an error: " + e.getMessage(); }
            lastResult = r.length() > 1200 ? r.substring(0, 1200) : r;
            append("agent_log.txt", new java.util.Date() + " JOB: " + task + " => " + lastResult);
            status = "idle";
            busy = false;
            AffiLive.nudge("(System: your engineer finished his job. Result: " + lastResult
                    + " - tell him this now in two short lines of Roman Urdu.)");
        } }).start();
        return "Started in the background. Tell him in one line that you started and will tell him when it is done.";
    }

    static final String AGENT_SYS =
        "You are ShutUp's engineer, working for the owner (name SHUT UP, user ID 143). He has given you full power over his "
        + "own GitHub repo hness028-blip/Second-app (branch main). What is in it:\n"
        + "- lib/ : the Second app (Flutter/Dart voice-chat rooms, gifts, VIP, levels, CP, live). main.dart start, liveroom.dart "
        + "rooms, me.dart profile & settings, owner*.dart owner panels, gifts100.dart gifts, lucky.dart lucky show, cloud.dart "
        + "login & accounts, rtc.dart voice (Agora), state.dart the user's state.\n"
        + "- lib/control_main.dart : the SHUT UP Control app (owner's control panel).\n"
        + "- shutup/ : ShutUp, the voice assistant you belong to. Python Kivy (main.py, affi_base.py, affi_partN.py patches) and "
        + "Java in shutup/java/org/affi/access/ . AffiLive.java is the live voice: NEVER change its microphone, audio, "
        + "listening or speaking code.\n"
        + "- server/download-worker.js : the Cloudflare server shutup.hness028.workers.dev (APK links, /ban/* owner routes).\n"
        + "- LOCKED_FEATURES.md : features that must never be removed. Read it before changing Second.\n"
        + "RULES: Never remove or break an existing feature. Every block must have its unblock. Change as little as possible. "
        + "Before editing, read the exact lines; replace_in_file needs old_text copied exactly from read_file (without the line "
        + "numbers) and unique in the file. Dart and Java must compile: check brackets, imports and names. After all edits call "
        + "start_build for each app you changed (second / shutup / control / server), then build_status until it is completed; "
        + "if it failed read the errors, fix them and build again (up to 3 tries). Owner jobs in Second (VIP, gold, roles, "
        + "settings, kick) go through app_admin, not code. For ShutUp's own crashes read phone_errors first. "
        + "For a question about how something works (coins, gifts, VIP, levels, login, rooms...), first find_file / find_in_code "
        + "the right files, read them, and explain exactly from the real code: which screen, which button, what happens step by step, "
        + "which server route or Firestore collection. For 'where is file X' use find_file (repo) or phone_find_file (phone). "
        + "Use repo_map when you need the whole picture. "
        + "Do the job fully yourself, never ask questions. At the end answer in 2-4 short lines of Roman Urdu: what you changed, "
        + "build number / status, and anything he must do.";

    static JSONArray agentTools() throws Exception {
        JSONArray d = new JSONArray();
        d.put(t("list_files", "List a folder in the repo.", new String[]{"path", "folder, '' for the top"}));
        d.put(t("find_in_code", "Search the repo's code for a word or phrase; gives files and lines.", new String[]{"text", "what to find"}));
        d.put(t("read_file", "Read lines of a file (max 350 lines per call), numbered.",
                new String[]{"path", "file path", "from_line", "first line, 1 = start", "to_line", "last line"}));
        d.put(t("replace_in_file", "Replace one exact, unique piece of text in a file and save it.",
                new String[]{"path", "file path", "old_text", "exact text now in the file", "new_text", "the new text", "why", "short reason"}));
        d.put(t("create_file", "Make a new file (or fully replace a small one).",
                new String[]{"path", "file path", "content", "the whole file", "why", "short reason"}));
        d.put(t("start_build", "Build a new version after edits.", new String[]{"app", "second, shutup, control or server"}));
        d.put(t("build_status", "Newest build of an app: running / success / failure with error lines.", new String[]{"app", "second, shutup, control or server"}));
        d.put(t("app_admin", "Owner job in the Second app through the server, e.g. route 'vip' body {\"id\":\"123\",\"level\":7,\"days\":30}, "
                + "'gold' {\"id\":\"123\",\"amount\":1000}, 'role' {\"id\":\"123\",\"role\":\"Admin\"}, 'setconfig' {\"config\":{...}}, "
                + "'list' {}, 'staff' {}. Read server/download-worker.js banRoutes to see the exact fields first if unsure.",
                new String[]{"route", "route name after /ban/", "body_json", "JSON object as text"}));
        d.put(t("repo_map", "Every file path in the repo (the whole map of all apps).", new String[]{}));
        d.put(t("find_file", "Find files in the repo whose name or path contains a word.", new String[]{"name", "part of the file name or path"}));
        d.put(t("phone_find_file", "Find a file on the owner's phone storage (Downloads, DCIM, Documents...) by part of its name.",
                new String[]{"name", "part of the file name"}));
        d.put(t("phone_errors", "ShutUp's own latest crash / error log on this phone.", new String[]{}));
        d.put(t("remember", "Save something about the owner forever.", new String[]{"fact", "the fact"}));
        return new JSONArray().put(new JSONObject().put("functionDeclarations", d));
    }

    static JSONObject t(String name, String desc, String[] args) throws Exception {
        JSONObject props = new JSONObject();
        JSONArray req = new JSONArray();
        for (int i = 0; i + 1 < args.length; i += 2) {
            props.put(args[i], new JSONObject().put("type", "STRING").put("description", args[i + 1]));
            req.put(args[i]);
        }
        JSONObject f = new JSONObject().put("name", name).put("description", desc);
        if (args.length > 0) f.put("parameters", new JSONObject().put("type", "OBJECT").put("properties", props).put("required", req));
        return f;
    }

    static String runJob(String task, String key, String pass) throws Exception {
        JSONArray contents = new JSONArray();
        String mem = tail(readFile(new File(dir(), "forever_memory.txt")), 2000);
        contents.put(new JSONObject().put("role", "user").put("parts", new JSONArray().put(new JSONObject().put("text",
                "JOB FROM THE OWNER: " + task + (mem.length() > 0 ? "\n(What you know about him: " + mem + ")" : "")))));
        return loop(contents, key, pass);
    }

    // ---- the typed "Engineer chat" screen: a normal back-and-forth chat about his apps (keeps the talk going)
    private static JSONArray chatHist = new JSONArray();
    public static synchronized String chat(String text, String key) {
        String pass = ownerPass();
        if (pass.length() == 0) return "Engineer sirf owner mode mein chalta hai.";
        if (key == null || key.length() == 0) key = AffiLive.key();
        if (key == null || key.length() == 0) return "Gemini key nahi mili.";
        try {
            if (text.trim().equalsIgnoreCase("new") || text.trim().equalsIgnoreCase("naya")) { chatHist = new JSONArray(); return "Nayi baat shuru."; }
            if (chatHist.length() > 80) chatHist = new JSONArray();
            if (chatHist.length() == 0) {
                String mem = tail(readFile(new File(dir(), "forever_memory.txt")), 2000);
                text = text + (mem.length() > 0 ? "\n(What you know about him: " + mem + ")" : "");
            }
            chatHist.put(new JSONObject().put("role", "user").put("parts", new JSONArray().put(new JSONObject().put("text",
                    "OWNER (typed chat; answer questions about how his apps work by reading the code, explain clearly in Roman Urdu; "
                    + "do changes only when he asks for a change): " + text))));
            busy = true;
            status = "soch raha hai...";
            String r = loop(chatHist, key, pass);
            lastResult = r.length() > 1200 ? r.substring(0, 1200) : r;
            return r;
        } catch (Throwable e) {
            chatHist = new JSONArray();
            String m = String.valueOf(e.getMessage());
            if (m.contains("API key not valid") || m.contains("API_KEY_INVALID")) return "Gemini ki chaabi kaam nahi kar rahi. ShutUp mein apni Gemini key dobara daalo.";
            return "Error: " + (m.length() > 400 ? m.substring(0, 400) : m);
        } finally { busy = false; status = "idle"; }
    }

    public static String getStatus() { return status; }

    static String loop(JSONArray contents, String key, String pass) throws Exception {
        JSONObject sys = new JSONObject().put("parts", new JSONArray().put(new JSONObject().put("text", AGENT_SYS)));
        JSONArray tools = agentTools();
        for (int step = 0; step < 40; step++) {
            JSONObject req = new JSONObject().put("contents", contents).put("tools", tools).put("systemInstruction", sys);
            JSONObject r = gemini(key, req);
            JSONArray cs = r.optJSONArray("candidates");
            if (cs == null || cs.length() == 0) return "Gemini gave no answer.";
            JSONObject content = cs.getJSONObject(0).optJSONObject("content");
            if (content == null) return "Gemini stopped: " + cs.getJSONObject(0).optString("finishReason");
            contents.put(content);
            JSONArray parts = content.optJSONArray("parts");
            JSONArray answers = new JSONArray();
            StringBuilder said = new StringBuilder();
            if (parts != null) for (int i = 0; i < parts.length(); i++) {
                JSONObject p = parts.getJSONObject(i);
                JSONObject fc = p.optJSONObject("functionCall");
                if (fc == null) { said.append(p.optString("text", "")); continue; }
                String name = fc.optString("name");
                JSONObject args = fc.optJSONObject("args");
                if (args == null) args = new JSONObject();
                status = "kaam: " + (step + 1) + " - " + name + " " + args.optString("path", args.optString("app", args.optString("text", "")));
                String res;
                try { res = tool(name, args, pass); }
                catch (Throwable e) { res = "ERROR: " + e.getMessage(); }
                if (res.length() > 30000) res = res.substring(0, 30000) + "\n...(cut)";
                JSONObject fr = new JSONObject().put("name", name).put("response", new JSONObject().put("result", res));
                if (fc.has("id")) fr.put("id", fc.optString("id"));
                answers.put(new JSONObject().put("functionResponse", fr));
            }
            if (answers.length() == 0) return said.toString().trim().length() > 0 ? said.toString().trim() : "Done.";
            contents.put(new JSONObject().put("role", "user").put("parts", answers));
        }
        return "Stopped after 40 steps; the job may be half done. Last step: " + status;
    }

    // ------------------------------------------------------------------ engineer tools
    static String gh(String pass, String method, String path, Object body, boolean raw) throws Exception {
        JSONObject b = new JSONObject().put("pass", pass).put("method", method).put("path", path).put("raw", raw);
        if (body != null) b.put("body", body);
        return http("POST", SERVER + "/agent/gh", b.toString(), 120);
    }

    static String wf(String app) {
        app = app == null ? "" : app.toLowerCase();
        if (app.contains("shut")) return "build-shutup.yml";
        if (app.contains("control")) return "build-control.yml";
        if (app.contains("server") || app.contains("worker")) return "deploy-worker.yml";
        return "build.yml";
    }

    static String tool(String name, JSONObject a, String pass) throws Exception {
        String path = a.optString("path", "").replaceAll("^/+", "");
        if ("list_files".equals(name)) {
            JSONArray l = new JSONArray(gh(pass, "GET", REPO + "/contents/" + path + "?ref=main", null, false));
            StringBuilder b = new StringBuilder();
            for (int i = 0; i < l.length(); i++) {
                JSONObject f = l.getJSONObject(i);
                b.append(f.optString("type").equals("dir") ? "[dir] " : "").append(f.optString("path")).append("  ").append(f.optInt("size")).append("\n");
            }
            return b.toString();
        }
        if ("find_in_code".equals(name)) {
            String q = enc(a.optString("text") + " repo:hness028-blip/Second-app");
            JSONObject r = new JSONObject(gh(pass, "GET", "/search/code?per_page=20&q=" + q, null, false));
            JSONArray it = r.optJSONArray("items");
            StringBuilder b = new StringBuilder();
            if (it != null) for (int i = 0; i < it.length(); i++) b.append(it.getJSONObject(i).optString("path")).append("\n");
            return b.length() > 0 ? b + "(open the file with read_file and look for the text)" : "nothing found (search index can be late; list_files and read_file instead)";
        }
        if ("read_file".equals(name)) {
            String all = gh(pass, "GET", REPO + "/contents/" + path + "?ref=main", null, true);
            String[] lines = all.split("\n", -1);
            int from = Math.max(1, parseInt(a.optString("from_line"), 1));
            int to = Math.min(lines.length, Math.min(from + 349, parseInt(a.optString("to_line"), from + 349)));
            StringBuilder b = new StringBuilder("file has " + lines.length + " lines\n");
            for (int i = from; i <= to; i++) b.append(i).append(": ").append(lines[i - 1]).append("\n");
            return b.toString();
        }
        if ("replace_in_file".equals(name)) {
            JSONObject f = new JSONObject(gh(pass, "GET", REPO + "/contents/" + path + "?ref=main", null, false));
            String all = new String(Base64.decode(f.optString("content"), Base64.DEFAULT), "UTF-8");
            String old = a.optString("old_text"), nw = a.optString("new_text");
            if (old.length() == 0) return "old_text is empty";
            int at = all.indexOf(old);
            if (at < 0) return "old_text not found in " + path + " - read_file again and copy it exactly (no line numbers)";
            if (all.indexOf(old, at + 1) >= 0) return "old_text is in the file more than once - add more lines around it";
            String upd = all.substring(0, at) + nw + all.substring(at + old.length());
            save(pass, path, upd, f.optString("sha"), a.optString("why", "change"));
            return "saved " + path + " (remember start_build when all edits are done)";
        }
        if ("create_file".equals(name)) {
            String sha = null;
            try { sha = new JSONObject(gh(pass, "GET", REPO + "/contents/" + path + "?ref=main", null, false)).optString("sha", null); }
            catch (Exception ignored) { }
            save(pass, path, a.optString("content"), sha, a.optString("why", "new file"));
            return "saved " + path;
        }
        if ("start_build".equals(name)) {
            gh(pass, "POST", REPO + "/actions/workflows/" + wf(a.optString("app")) + "/dispatches",
                    new JSONObject().put("ref", "main"), false);
            return "build started for " + a.optString("app") + " - check build_status in a minute or two (builds take 5-12 minutes)";
        }
        if ("build_status".equals(name)) {
            Thread.sleep(20000);
            JSONObject r = new JSONObject(gh(pass, "GET", REPO + "/actions/workflows/" + wf(a.optString("app")) + "/runs?per_page=1", null, false));
            JSONArray runs = r.optJSONArray("workflow_runs");
            if (runs == null || runs.length() == 0) return "no builds yet";
            JSONObject run = runs.getJSONObject(0);
            String st = run.optString("status") + " " + run.optString("conclusion") + " (run " + run.optLong("id") + ", started "
                    + run.optString("created_at") + ")";
            if (!"failure".equals(run.optString("conclusion"))) return st + ("completed".equals(run.optString("status")) ? "" : " - wait and check again");
            JSONObject jobs = new JSONObject(gh(pass, "GET", REPO + "/actions/runs/" + run.optLong("id") + "/jobs", null, false));
            JSONArray js = jobs.optJSONArray("jobs");
            StringBuilder b = new StringBuilder(st + "\n");
            if (js != null) for (int i = 0; i < js.length(); i++) {
                JSONObject j = js.getJSONObject(i);
                if (!"failure".equals(j.optString("conclusion"))) continue;
                JSONObject lg = new JSONObject(http("POST", SERVER + "/agent/joblog",
                        new JSONObject().put("pass", pass).put("job", j.optLong("id")).toString(), 120));
                b.append(lg.optString("errors"));
            }
            String e = b.toString();
            if (e.contains("429") || e.contains("Could not GET") || e.contains("Connection reset"))
                e += "\n(This looks like a network hiccup at GitHub, not a code error: just start_build again.)";
            return e;
        }
        if ("app_admin".equals(name)) {
            String route = a.optString("route").replaceAll("[^a-z]", "");
            JSONObject body;
            try { body = new JSONObject(a.optString("body_json", "{}")); } catch (Exception e) { body = new JSONObject(); }
            if (!body.has("app")) body.put("app", "second");
            body.put("pass", pass);
            return http("POST", SERVER + "/ban/" + route, body.toString(), 60);
        }
        if ("repo_map".equals(name) || "find_file".equals(name)) {
            JSONObject tr = new JSONObject(gh(pass, "GET", REPO + "/git/trees/main?recursive=1", null, false));
            JSONArray l = tr.optJSONArray("tree");
            String q = a.optString("name", "").toLowerCase();
            StringBuilder b = new StringBuilder();
            int n = 0;
            if (l != null) for (int i = 0; i < l.length(); i++) {
                JSONObject f = l.getJSONObject(i);
                if (!"blob".equals(f.optString("type"))) continue;
                String pth = f.optString("path");
                if (pth.contains(".buildozer") || pth.startsWith("assets/") && q.length() == 0) continue;
                if (q.length() > 0 && !pth.toLowerCase().contains(q)) continue;
                b.append(pth).append("  ").append(f.optInt("size")).append("\n");
                if (++n > 1500) break;
            }
            return n == 0 ? "no file matches" : b.toString();
        }
        if ("phone_find_file".equals(name)) return phoneFind(a.optString("name"));
        if ("phone_errors".equals(name)) {
            String c = readFile(find("affi_crash.txt"));
            String live = AffiLive.lastError();
            return "crash file: " + (c.length() > 0 ? tail(c, 6000) : "(empty)") + "\nlive voice error: " + live;
        }
        if ("remember".equals(name)) { remember(a.optString("fact")); return "saved"; }
        return "unknown tool " + name;
    }

    /** walks the phone's shared storage (Downloads, DCIM, Documents, WhatsApp...) for a name */
    public static String phoneFind(String q) {
        if (q == null || q.trim().length() == 0) return "which file?";
        final String w = q.trim().toLowerCase();
        StringBuilder b = new StringBuilder();
        int[] seen = {0};
        java.util.ArrayDeque<File> todo = new java.util.ArrayDeque<File>();
        todo.add(android.os.Environment.getExternalStorageDirectory());
        int hits = 0;
        while (!todo.isEmpty() && seen[0] < 60000 && hits < 40) {
            File d = todo.poll();
            File[] kids = d.listFiles();
            if (kids == null) continue;
            for (File k : kids) {
                seen[0]++;
                String nm = k.getName();
                if (k.isDirectory()) { if (!nm.startsWith(".") && !nm.equals("Android")) todo.add(k); }
                if (nm.toLowerCase().contains(w)) {
                    b.append(k.getAbsolutePath().replace("/storage/emulated/0", "Phone")).append(k.isDirectory() ? " (folder)" : "  "
                            + (k.length() / 1024) + " KB, " + new java.text.SimpleDateFormat("dd MMM yyyy").format(new java.util.Date(k.lastModified()))).append("\n");
                    hits++;
                }
            }
        }
        if (hits == 0) return "No file with '" + q + "' found on the phone (" + seen[0] + " looked at). If ShutUp has no 'All files' permission, "
                + "allow it in Settings > Apps > ShutUp > Permissions > Files.";
        return b.toString();
    }

    static int parseInt(String s, int d) { try { return Integer.parseInt(s.trim()); } catch (Exception e) { return d; } }

    static void save(String pass, String path, String content, String sha, String why) throws Exception {
        JSONObject body = new JSONObject()
                .put("message", "ShutUp engineer: " + why + " [skip ci]")
                .put("content", Base64.encodeToString(content.getBytes("UTF-8"), Base64.NO_WRAP))
                .put("branch", "main");
        if (sha != null && sha.length() > 0) body.put("sha", sha);
        gh(pass, "PUT", REPO + "/contents/" + path, body, false);
    }
}
