package com.waitylyou.keep_accounts_app

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

/** Stores confirmed and manually entered ledger rows on the device. */
object LedgerEntryStore {
    private const val PREFERENCES = "ledger_entries"
    private const val ENTRIES = "entries"

    fun all(context: Context): List<Map<String, Any?>> {
        val raw = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            .getString(ENTRIES, null)
            ?: return emptyList()
        val json = runCatching { JSONArray(raw) }.getOrNull() ?: return emptyList()
        return buildList {
            for (index in 0 until json.length()) {
                val entry = json.optJSONObject(index) ?: continue
                add(entry.toMap())
            }
        }
    }

    fun replace(context: Context, entries: List<Map<String, Any?>>) {
        val json = JSONArray()
        entries.forEach { entry ->
            json.put(JSONObject().apply {
                entry.forEach { (key, value) -> put(key, value ?: JSONObject.NULL) }
            })
        }
        context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            .edit()
            .putString(ENTRIES, json.toString())
            .apply()
    }

    private fun JSONObject.toMap(): Map<String, Any?> = buildMap {
        put("id", optString("id"))
        put("merchant", optString("merchant"))
        put("amount", optDouble("amount"))
        put("category", optString("category"))
        put("time", optString("time"))
        put("channel", optString("channel"))
        put("source", optString("source"))
        put("pending", optBoolean("pending"))
        put("type", optString("type"))
        put("note", optString("note"))
        put("candidateKey", if (isNull("candidateKey")) null else optString("candidateKey"))
    }
}
