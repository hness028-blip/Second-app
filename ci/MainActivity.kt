package com.shutup.second

import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        /** Used by the notification's Exit button to tell the app to leave the room. */
        var channel: MethodChannel? = null

        /** may this version use the mic while it is not on the screen? (service type "microphone" in the manifest) */
        fun bgMic(c: android.content.Context): Boolean {
            if (Build.VERSION.SDK_INT < 30) return true
            return try {
                val i = c.packageManager.getServiceInfo(android.content.ComponentName(c, KeepAliveService::class.java), 0)
                (i.foregroundServiceType and android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE) != 0
            } catch (e: Exception) {
                false
            }
        }

        fun exitRoom() {
            Handler(Looper.getMainLooper()).post {
                try { channel?.invokeMethod("exitRoom", null) } catch (e: Exception) { }
            }
        }
    }

    private var snd: android.media.MediaPlayer? = null

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        // battery (owner 25 Dec): 60 pictures a second are enough; phones with a 90 / 120 Hz screen drew everything twice
        try {
            val p = window.attributes
            p.preferredRefreshRate = 60f
            window.attributes = p
        } catch (e: Exception) { }
    }

    private var recWatch: android.media.AudioManager.AudioRecordingCallback? = null

    override fun onDestroy() {
        try {
            if (Build.VERSION.SDK_INT >= 24) recWatch?.let {
                (getSystemService(android.content.Context.AUDIO_SERVICE) as android.media.AudioManager).unregisterAudioRecordingCallback(it)
            }
        } catch (e: Exception) { }
        recWatch = null
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "second/keepalive")
        channel = ch
        // another app starts / stops recording (a WhatsApp voice message ...): lib/rtc.dart lends it the mic at once
        try {
            if (Build.VERSION.SDK_INT >= 24 && recWatch == null) {
                val w = object : android.media.AudioManager.AudioRecordingCallback() {
                    override fun onRecordingConfigChanged(configs: MutableList<android.media.AudioRecordingConfiguration>?) {
                        try { channel?.invokeMethod("rec", null) } catch (e: Exception) { }
                    }
                }
                (getSystemService(android.content.Context.AUDIO_SERVICE) as android.media.AudioManager)
                    .registerAudioRecordingCallback(w, Handler(Looper.getMainLooper()))
                recWatch = w
            }
        } catch (e: Exception) { }
        // a fresh app start is never inside a room: stop a room service left over from before (it held the mic)
        try { stopService(Intent(this, KeepAliveService::class.java)) } catch (e: Exception) { }
        ch.setMethodCallHandler { call, result ->
            if (call.method == "toBack") {
                // Back on the home screen: hide the app instead of closing it, so opening it again
                // comes straight back to where you were (and a room keeps going)
                moveTaskToBack(true)
                result.success(true)
                return@setMethodCallHandler
            }
            if (call.method == "screenOn") {
                // inside a room the screen never goes dark by itself (owner 21 Dec: screen-off muted people)
                val on = call.argument<Boolean>("on") ?: false
                runOnUiThread {
                    try {
                        if (on) window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        else window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } catch (e: Exception) { }
                }
                result.success(true)
                return@setMethodCallHandler
            }
            if (call.method == "bgMic") {
                result.success(bgMic(this))
                return@setMethodCallHandler
            }
            if (call.method == "callState") {
                // a phone (SIM) call ringing / on, or another app (WhatsApp ...) recording a call?
                val am = getSystemService(android.content.Context.AUDIO_SERVICE) as android.media.AudioManager
                var rec = 0
                val src = ArrayList<Int>() // what each recorder is for: 7 = a call, 1 = a voice message ...
                var off = 0 // recorders that Android gives only silence: an app behind the others, not a call
                try {
                    if (Build.VERSION.SDK_INT >= 24) for (c in am.activeRecordingConfigurations) {
                        if (c.clientAudioSource in 1997..1999) continue; // the phone itself ("Hey Google", radio): nobody talks there
                        rec++
                        src.add(c.clientAudioSource)
                        if (Build.VERSION.SDK_INT >= 29 && c.isClientSilenced) off++
                    }
                } catch (e: Exception) { }
                result.success(mapOf("mode" to am.mode, "rec" to rec, "src" to src, "off" to off, "sdk" to Build.VERSION.SDK_INT))
                return@setMethodCallHandler
            }
            if (call.method == "wifi") {
                // is the internet free of charge (Wi-Fi)? lib/giftfilms.dart brings the gift films ahead of time only then
                var free = false
                try {
                    val cm = getSystemService(android.content.Context.CONNECTIVITY_SERVICE) as android.net.ConnectivityManager
                    free = !cm.isActiveNetworkMetered
                } catch (e: Exception) { }
                result.success(free)
                return@setMethodCallHandler
            }
            if (call.method == "snd") {
                // a gift sound outside a room (the worldwide lion): as media, once; never over a phone / WhatsApp call
                var ok = false
                try {
                    val am = getSystemService(android.content.Context.AUDIO_SERVICE) as android.media.AudioManager
                    val rec = if (Build.VERSION.SDK_INT >= 24) am.activeRecordingConfigurations.size else 0
                    if (am.mode == android.media.AudioManager.MODE_NORMAL && rec == 0) {
                        val key = io.flutter.FlutterInjector.instance().flutterLoader().getLookupKeyForAsset(call.argument<String>("path")!!)
                        val p = android.media.MediaPlayer()
                        p.setAudioAttributes(android.media.AudioAttributes.Builder().setUsage(android.media.AudioAttributes.USAGE_GAME)
                            .setContentType(android.media.AudioAttributes.CONTENT_TYPE_SONIFICATION).build())
                        assets.openFd(key).use { p.setDataSource(it.fileDescriptor, it.startOffset, it.length) }
                        val v = (call.argument<Double>("vol") ?: 0.6).toFloat()
                        p.setVolume(v, v)
                        p.setOnCompletionListener { it.release(); if (snd === it) snd = null }
                        p.setOnErrorListener { m, _, _ -> m.release(); if (snd === m) snd = null; true }
                        p.prepare()
                        try { snd?.release() } catch (e: Exception) { }
                        snd = p
                        p.start()
                        ok = true
                    }
                } catch (e: Exception) { }
                result.success(ok)
                return@setMethodCallHandler
            }
            if (call.method == "webpFrame") {
                // one picture (RGBA) -> WebP, in the background: frames of moving DPs (lib/movingpic.dart)
                val rgba = call.argument<ByteArray>("rgba")
                val w = call.argument<Int>("w") ?: 0
                val h = call.argument<Int>("h") ?: 0
                val q = call.argument<Int>("q") ?: 60
                Thread {
                    var out: ByteArray? = null
                    try {
                        val b = android.graphics.Bitmap.createBitmap(w, h, android.graphics.Bitmap.Config.ARGB_8888)
                        b.copyPixelsFromBuffer(java.nio.ByteBuffer.wrap(rgba!!))
                        val s = java.io.ByteArrayOutputStream()
                        @Suppress("DEPRECATION")
                        val f = if (Build.VERSION.SDK_INT >= 30) android.graphics.Bitmap.CompressFormat.WEBP_LOSSY else android.graphics.Bitmap.CompressFormat.WEBP
                        if (b.compress(f, q, s)) out = s.toByteArray()
                        b.recycle()
                    } catch (e: Throwable) { }
                    Handler(Looper.getMainLooper()).post { result.success(out) }
                }.start()
                return@setMethodCallHandler
            }
            if (call.method == "videoFrames") {
                // the first 6 seconds of a video as small WebP pictures, without sound (own video on the profile card, lib/procard.dart)
                val path = call.argument<String>("path") ?: ""
                val most = call.argument<Int>("most") ?: 600000
                Thread {
                    var out: Map<String, Any>? = null
                    val pics = ArrayList<android.graphics.Bitmap>()
                    val m = android.media.MediaMetadataRetriever()
                    try {
                        m.setDataSource(path)
                        val len = (m.extractMetadata(android.media.MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull() ?: 0L).coerceAtMost(6000L)
                        val step = 100L
                        var w = 0
                        var h = 0
                        var t = 0L
                        while (t < len) {
                            val o = android.media.MediaMetadataRetriever.OPTION_CLOSEST
                            val b = if (Build.VERSION.SDK_INT >= 27) m.getScaledFrameAtTime(t * 1000, o, 720, 720) else m.getFrameAtTime(t * 1000, o)
                            t += step
                            if (b == null) continue
                            if (w == 0) {
                                // as wide as the card needs, never a long strip: the card shows its middle
                                w = minOf(400, b.width) / 2 * 2
                                h = (w * (b.height.toFloat() / b.width).coerceIn(0.6f, 1.3f)).toInt() / 2 * 2
                            }
                            val k = maxOf(w.toFloat() / b.width, h.toFloat() / b.height)
                            val c = android.graphics.Bitmap.createBitmap(w, h, android.graphics.Bitmap.Config.ARGB_8888)
                            val mx = android.graphics.Matrix()
                            mx.setScale(k, k)
                            mx.postTranslate((w - b.width * k) / 2f, (h - b.height * k) / 2f)
                            android.graphics.Canvas(c).drawBitmap(b, mx, android.graphics.Paint(android.graphics.Paint.FILTER_BITMAP_FLAG))
                            if (b !== c) b.recycle()
                            pics.add(c)
                        }
                        @Suppress("DEPRECATION")
                        val f = if (Build.VERSION.SDK_INT >= 30) android.graphics.Bitmap.CompressFormat.WEBP_LOSSY else android.graphics.Bitmap.CompressFormat.WEBP
                        // big and clear first, smaller until it fits
                        for (a in listOf(1f to 62, 1f to 48, 0.85f to 46, 0.7f to 42, 0.6f to 32, 0.5f to 24)) {
                            if (pics.size < 2) break
                            val sw = (w * a.first).toInt()
                            val sh = (h * a.first).toInt()
                            val files = ArrayList<ByteArray>()
                            var sum = 0
                            for (p in pics) {
                                val q = if (sw == w) p else android.graphics.Bitmap.createScaledBitmap(p, sw, sh, true)
                                val s = java.io.ByteArrayOutputStream()
                                q.compress(f, a.second, s)
                                if (q !== p) q.recycle()
                                files.add(s.toByteArray())
                                sum += s.size() + 32
                                if (sum > most) break
                            }
                            if (sum <= most) {
                                out = mapOf("files" to files, "w" to sw, "h" to sh, "ms" to step.toInt())
                                break
                            }
                        }
                    } catch (e: Throwable) { }
                    pics.forEach { it.recycle() }
                    try { m.release() } catch (e: Throwable) { }
                    val r = out
                    Handler(Looper.getMainLooper()).post { result.success(r) }
                }.start()
                return@setMethodCallHandler
            }
            if (call.method == "copyPic") {
                // a chat picture on the phone's clipboard: other apps can paste it
                var ok = false
                try {
                    val bytes = call.argument<ByteArray>("bytes")!!
                    val dir = java.io.File(cacheDir, "copied")
                    dir.mkdirs()
                    dir.listFiles()?.forEach { it.delete() }
                    val f = java.io.File(dir, "picture_" + System.currentTimeMillis() + "." + (call.argument<String>("ext") ?: "jpg"))
                    f.writeBytes(bytes)
                    val uri = androidx.core.content.FileProvider.getUriForFile(this, "$packageName.flutter.image_provider", f)
                    val cm = getSystemService(android.content.Context.CLIPBOARD_SERVICE) as android.content.ClipboardManager
                    cm.setPrimaryClip(android.content.ClipData.newUri(contentResolver, "picture", uri))
                    ok = true
                } catch (e: Exception) { }
                result.success(ok)
                return@setMethodCallHandler
            }
            if (call.method == "device") {
                // a fixed ID for this phone (same for every account on it) + the phone model
                val id = android.provider.Settings.Secure.getString(contentResolver, android.provider.Settings.Secure.ANDROID_ID) ?: ""
                result.success(mapOf("id" to id, "model" to (Build.MANUFACTURER + " " + Build.MODEL)))
                return@setMethodCallHandler
            }
            try {
                val i = Intent(this, KeepAliveService::class.java)
                // listening only = media playback type (no microphone in use); on a mic = microphone type
                i.putExtra("mic", (call.argument<Boolean>("mic") ?: false))
                if (call.method == "start") {
                    if (Build.VERSION.SDK_INT >= 26) startForegroundService(i) else startService(i)
                } else {
                    stopService(i)
                }
                result.success(true)
            } catch (e: Exception) {
                result.success(false)
            }
        }
    }
}
