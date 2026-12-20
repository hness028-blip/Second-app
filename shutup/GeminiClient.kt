package com.aftab.affi
const val API_KEY = ""
import org.json.JSONArray
import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.io.OutputStreamWriter
import java.net.HttpURLConnection
import java.net.URL
import kotlin.concurrent.thread

object GeminiClient {

    const val API_KEY = ""

    private const val MODEL = "gemini-2.0-flash"

    fun ask(
        userText: String,
        onResult: (String) -> Unit,
        onError: (String) -> Unit
    ) {
        thread {
            try {
                val url = URL(
                    "https://generativelanguage.googleapis.com/v1beta/models/$MODEL:generateContent"
                )
                val conn = url.openConnection() as HttpURLConnection
                conn.requestMethod = "POST"
                conn.setRequestProperty("Content-Type", "application/json")
                conn.setRequestProperty("x-goog-api-key", API_KEY)
                conn.doOutput = true
                conn.connectTimeout = 15_000
                conn.readTimeout = 30_000

                val part = JSONObject().put("text", userText)
                val content = JSONObject().put("parts", JSONArray().put(part))
                val body = JSONObject().put("contents", JSONArray().put(content))

                OutputStreamWriter(conn.outputStream).use { it.write(body.toString()) }

                val code = conn.responseCode
                val stream = if (code in 200..299) conn.inputStream else conn.errorStream
                val responseText = BufferedReader(InputStreamReader(stream)).use { it.readText() }

                if (code !in 200..299) {
                    onError("Gemini error $code: $responseText")
                    return@thread
                }

                val json = JSONObject(responseText)
                val reply = json.getJSONArray("candidates")
                    .getJSONObject(0)
                    .getJSONObject("content")
                    .getJSONArray("parts")
                    .getJSONObject(0)
                    .getString("text")

                onResult(reply.trim())
            } catch (e: Exception) {
                onError("Network error: ${e.message}")
            }
        }
    }
}
