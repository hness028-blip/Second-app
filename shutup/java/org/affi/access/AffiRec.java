package org.affi.access;

import android.media.AudioFormat;
import android.media.AudioRecord;
import android.media.MediaRecorder;
import android.media.audiofx.AcousticEchoCanceler;
import android.media.audiofx.AutomaticGainControl;
import android.media.audiofx.NoiseSuppressor;

import java.io.FileOutputStream;
import java.io.ByteArrayOutputStream;

/**
 * AFFI's "Gemini ear": records ONE sentence from the mic and saves it as a WAV
 * file, so Gemini itself can hear it (any language, mixed languages, accents).
 * It waits for speech, records while he talks and stops after a short silence.
 *
 * Python: AffiRec.start(path) then poll AffiRec.state():
 *   "wait"  - listening, nothing said yet
 *   "talk"  - he is talking, recording
 *   "done"  - a sentence is saved at path
 *   "none"  - nothing was said (timeout) - just start again
 *   "error" - mic problem (see AffiRec.error)
 */
public class AffiRec {
    private static final int RATE = 16000;
    private static volatile String st = "idle";
    private static volatile boolean stopFlag = false;
    private static volatile int level = 0;
    public static volatile String error = "";
    private static Thread worker;

    private static volatile double sensMult = 2.8;
    private static volatile int sensMin = 450;

    /** 0 = low (only loud, close talk), 1 = normal, 2 = high (hears soft voice). */
    public static void setSensitivity(int level) {
        if (level <= 0) { sensMult = 3.6; sensMin = 700; }
        else if (level >= 2) { sensMult = 2.0; sensMin = 260; }
        else { sensMult = 2.8; sensMin = 450; }
    }

    public static String state() { return st; }
    public static int level() { return level; }

    public static synchronized void stop() {
        stopFlag = true;
        st = "idle";
    }

    public static synchronized void start(final String path, final int waitMs,
                                          final int silenceMs, final int maxMs) {
        stopFlag = true;
        if (worker != null) {
            try { worker.join(500); } catch (Exception ignored) { }
        }
        stopFlag = false;
        st = "wait";
        worker = new Thread(new Runnable() {
            public void run() { record(path, waitMs, silenceMs, maxMs); }
        });
        worker.start();
    }

    private static void record(String path, int waitMs, int silenceMs, int maxMs) {
        AudioRecord ar = null;
        try {
            int min = AudioRecord.getMinBufferSize(RATE, AudioFormat.CHANNEL_IN_MONO,
                    AudioFormat.ENCODING_PCM_16BIT);
            int buf = Math.max(min, RATE / 5 * 2);
            ar = new AudioRecord(MediaRecorder.AudioSource.VOICE_RECOGNITION, RATE,
                    AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, buf);
            if (ar.getState() != AudioRecord.STATE_INITIALIZED) {
                error = "mic not ready";
                st = "error";
                return;
            }
            try { if (NoiseSuppressor.isAvailable()) NoiseSuppressor.create(ar.getAudioSessionId()).setEnabled(true); } catch (Exception ignored) { }
            try { if (AcousticEchoCanceler.isAvailable()) AcousticEchoCanceler.create(ar.getAudioSessionId()).setEnabled(true); } catch (Exception ignored) { }
            try { if (AutomaticGainControl.isAvailable()) AutomaticGainControl.create(ar.getAudioSessionId()).setEnabled(true); } catch (Exception ignored) { }
            ar.startRecording();
            short[] frame = new short[RATE / 50];            // 20 ms
            ByteArrayOutputStream pcm = new ByteArrayOutputStream();
            ByteArrayOutputStream pre = new ByteArrayOutputStream();   // 0.4 s before speech
            double floor = 0;
            int frames = 0, quietMs = 0, talkMs = 0, waitedMs = 0;
            boolean talking = false;
            while (!stopFlag) {
                int n = ar.read(frame, 0, frame.length);
                if (n <= 0) continue;
                double sum = 0;
                for (int i = 0; i < n; i++) sum += (double) frame[i] * frame[i];
                double rms = Math.sqrt(sum / n);
                level = (int) rms;
                byte[] bytes = new byte[n * 2];
                for (int i = 0; i < n; i++) {
                    bytes[i * 2] = (byte) (frame[i] & 0xff);
                    bytes[i * 2 + 1] = (byte) ((frame[i] >> 8) & 0xff);
                }
                frames++;
                if (frames <= 15) {                          // first 0.3 s: learn the room noise
                    floor = floor == 0 ? rms : floor * 0.8 + rms * 0.2;
                    continue;
                }
                double loud = Math.max(floor * sensMult, sensMin);
                if (!talking) {
                    waitedMs += 20;
                    pre.write(bytes, 0, bytes.length);
                    if (pre.size() > RATE * 2 * 4 / 10) {    // keep only the last 0.4 s
                        byte[] all = pre.toByteArray();
                        pre.reset();
                        pre.write(all, all.length - RATE * 2 * 4 / 10, RATE * 2 * 4 / 10);
                    }
                    if (rms > loud) {
                        talking = true;
                        st = "talk";
                        pcm.write(pre.toByteArray(), 0, pre.size());
                    } else {
                        floor = floor * 0.97 + rms * 0.03;   // follow slow room-noise changes
                        if (waitMs > 0 && waitedMs > waitMs) { st = "none"; return; }
                    }
                    continue;
                }
                pcm.write(bytes, 0, bytes.length);
                talkMs += 20;
                if (rms > loud * 0.7) quietMs = 0; else quietMs += 20;
                if (quietMs >= silenceMs || talkMs >= maxMs) break;
            }
            if (stopFlag) { st = "idle"; return; }
            if (talkMs - quietMs < 350) { st = "none"; return; }   // just a click or cough
            writeWav(path, pcm.toByteArray());
            st = "done";
        } catch (Exception e) {
            error = String.valueOf(e.getMessage());
            st = "error";
        } finally {
            if (ar != null) {
                try { ar.stop(); } catch (Exception ignored) { }
                try { ar.release(); } catch (Exception ignored) { }
            }
        }
    }

    private static void writeWav(String path, byte[] data) throws Exception {
        FileOutputStream out = new FileOutputStream(path);
        int total = data.length + 36;
        byte[] h = new byte[44];
        put(h, 0, "RIFF"); le32(h, 4, total); put(h, 8, "WAVE"); put(h, 12, "fmt ");
        le32(h, 16, 16); le16(h, 20, 1); le16(h, 22, 1); le32(h, 24, RATE);
        le32(h, 28, RATE * 2); le16(h, 32, 2); le16(h, 34, 16); put(h, 36, "data");
        le32(h, 40, data.length);
        out.write(h);
        out.write(data);
        out.close();
    }

    private static void put(byte[] b, int at, String s) {
        for (int i = 0; i < 4; i++) b[at + i] = (byte) s.charAt(i);
    }

    private static void le32(byte[] b, int at, int v) {
        b[at] = (byte) v; b[at + 1] = (byte) (v >> 8); b[at + 2] = (byte) (v >> 16); b[at + 3] = (byte) (v >> 24);
    }

    private static void le16(byte[] b, int at, int v) {
        b[at] = (byte) v; b[at + 1] = (byte) (v >> 8);
    }
}
