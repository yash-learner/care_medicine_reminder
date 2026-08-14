package network.ohc.caremedicinereminder.alarm

import android.util.Log
import java.io.OutputStreamWriter
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder

object DoseActionClient {
    fun post(baseUrl: String, pathAndQuery: String, form: Map<String, String> = emptyMap()): Boolean {
        val url = URL(baseUrl.trimEnd('/') + pathAndQuery)
        val connection = (url.openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            connectTimeout = 15_000
            readTimeout = 15_000
            doOutput = form.isNotEmpty()
            setRequestProperty("Accept", "application/json")
            setRequestProperty("Content-Type", "application/x-www-form-urlencoded")
        }
        return try {
            if (form.isNotEmpty()) {
                val body = form.entries.joinToString("&") { (key, value) ->
                    "${URLEncoder.encode(key, "UTF-8")}=${URLEncoder.encode(value, "UTF-8")}"
                }
                OutputStreamWriter(connection.outputStream).use { it.write(body) }
            }
            val code = connection.responseCode
            code in 200..299
        } catch (error: Exception) {
            Log.w(TAG, "POST $pathAndQuery failed", error)
            false
        } finally {
            connection.disconnect()
        }
    }

    fun fetchCalendar(baseUrl: String): String? {
        val url = URL(baseUrl.trimEnd('/') + "/android/alarms.json")
        val connection = (url.openConnection() as HttpURLConnection).apply {
            requestMethod = "GET"
            connectTimeout = 15_000
            readTimeout = 15_000
            setRequestProperty("Accept", "application/json")
        }
        return try {
            if (connection.responseCode !in 200..299) return null
            connection.inputStream.bufferedReader().use { it.readText() }
        } catch (error: Exception) {
            Log.w(TAG, "GET calendar failed", error)
            null
        } finally {
            connection.disconnect()
        }
    }

    private const val TAG = "DoseActionClient"
}
