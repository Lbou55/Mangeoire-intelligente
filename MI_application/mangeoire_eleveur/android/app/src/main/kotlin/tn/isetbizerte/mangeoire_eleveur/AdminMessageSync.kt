package tn.isetbizerte.mangeoire_eleveur

import android.content.Context
import android.util.Log
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.time.Instant
import java.time.OffsetDateTime

/** Polls unread admin messages and turns new records into Android notifications. */
internal object AdminMessageSync {
    private const val TAG = "MangeoireMessages"
    private const val PREFS = "admin_message_notifications"
    private const val TOKEN = "session_token"
    private const val LOGIN_AT = "login_at"
    private const val SEEN = "seen_ids"
    private val nonAdminTypes = setOf("appetite_low", "appetite_high", "task_completed")

    fun prepare(context: Context, token: String) {
        val prefs = context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (prefs.getString(TOKEN, null) != token) {
            prefs.edit().putString(TOKEN, token)
                .putLong(LOGIN_AT, System.currentTimeMillis())
                .remove(SEEN).apply()
        }
    }

    suspend fun check(context: Context): Int = withContext(Dispatchers.IO) {
        val app = context.applicationContext
        val config = Stockage.config(app) ?: return@withContext 0
        if (!Alertes.permissionAccordee(app)) return@withContext 0
        val prefs = app.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        prepare(app, config.token)
        val loginAt = prefs.getLong(LOGIN_AT, System.currentTimeMillis())
        val url = URL(config.baseUrl.trimEnd('/') + "/alerts?status=unread&limit=50")
        val connection = url.openConnection() as HttpURLConnection
        val body: String
        try {
            connection.requestMethod = "GET"
            connection.connectTimeout = 12_000
            connection.readTimeout = 20_000
            connection.setRequestProperty("Authorization", "Bearer ${config.token}")
            connection.setRequestProperty("Accept", "application/json")
            val code = connection.responseCode
            if (code == 401) {
                Log.w(TAG, "Alert check skipped: session expired")
                return@withContext 0
            }
            if (code !in 200..299) {
                Log.w(TAG, "Alert check failed with HTTP $code")
                return@withContext 0
            }
            body = connection.inputStream.bufferedReader(Charsets.UTF_8).use { it.readText() }
        } finally {
            connection.disconnect()
        }

        val root = org.json.JSONTokener(body).nextValue()
        val records = when (root) {
            is JSONArray -> root
            is JSONObject -> root.optJSONArray("alerts") ?: JSONArray()
            else -> JSONArray()
        }
        val currentIds = mutableSetOf<String>()
        val oldIds = mutableSetOf<String>()
        val already = prefs.getStringSet(SEEN, emptySet())?.toMutableSet() ?: mutableSetOf()
        val newIds = mutableSetOf<String>()
        var shown = 0
        for (index in 0 until records.length()) {
            val item = records.optJSONObject(index) ?: continue
            val id = item.optString("id").takeIf(String::isNotBlank)
                ?: item.optString("_id").takeIf(String::isNotBlank) ?: continue
            currentIds += id
            val type = item.optString("type")
            if (type in nonAdminTypes || id in already) continue
            val createdAt = timestamp(item.optString("created_at")) ?: continue
            if (createdAt < loginAt) { oldIds += id; continue }
            val message = item.optString("message").trim()
            if (message.isEmpty()) continue
            if (Alertes.afficherMessageAdmin(app, id, message)) {
                newIds += id
                shown++
            }
        }
        // Old unread alerts are silently treated as seen; failed displays remain retryable.
        prefs.edit().putStringSet(SEEN, HashSet((already intersect currentIds) + newIds + oldIds)).apply()
        Log.d(TAG, "Unread admin alerts=${currentIds.size}, notifications shown=$shown")
        shown
    }

    private fun timestamp(value: String): Long? = try {
        Instant.parse(value).toEpochMilli()
    } catch (_: Exception) {
        try { OffsetDateTime.parse(value).toInstant().toEpochMilli() } catch (_: Exception) { null }
    }
}
