package com.waitylyou.keep_accounts_app

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

/** Stores parsed payment candidates and their review status on-device. */
object PaymentNotificationStore {
    private const val PREFERENCES = "payment_notifications"
    private const val CANDIDATES = "candidates"
    private const val LEGACY_LATEST = "latest"
    private const val MAX_CANDIDATES = 100
    private const val AUTO_RECORD = "auto_record"
    private const val LISTENER_STATUS = "listener_status"
    private const val LISTENER_CONNECTED_AT = "listener_connected_at"
    private const val LISTENER_DISCONNECTED_AT = "listener_disconnected_at"
    private const val LAST_CANDIDATE_POST_TIME = "last_candidate_post_time"
    private const val CATEGORIES = "categories"
    private const val MERCHANT_MAPPINGS = "merchant_mappings"
    private val defaultCategories = listOf("餐饮", "交通", "购物", "娱乐", "医疗", "教育", "住房", "其他")
    private val lock = Any()

    fun isAutoRecordEnabled(context: Context): Boolean = synchronized(lock) {
        context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            .getBoolean(AUTO_RECORD, true)
    }

    fun setAutoRecordEnabled(context: Context, enabled: Boolean): Boolean = synchronized(lock) {
        context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            .edit()
            .putBoolean(AUTO_RECORD, enabled)
            .commit()
    }

    /** Persist service callbacks for diagnostics without treating an old timestamp as live state. */
    fun recordListenerConnection(context: Context, connected: Boolean) = synchronized(lock) {
        val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
        val now = System.currentTimeMillis()
        val editor = preferences.edit()
            .putString(LISTENER_STATUS, if (connected) "connected" else "disconnected")
        if (connected) editor.putLong(LISTENER_CONNECTED_AT, now)
        else editor.putLong(LISTENER_DISCONNECTED_AT, now)
        editor.apply()
    }

    /** Record the last accepted-source callback for the listener diagnostics screen. */
    fun recordCandidateReceived(context: Context, postedAt: Long) = synchronized(lock) {
        context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            .edit()
            .putLong(LAST_CANDIDATE_POST_TIME, postedAt)
            .apply()
    }

    fun listenerDiagnostics(context: Context): Map<String, Any?> = synchronized(lock) {
        val values = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
        mapOf(
            "status" to values.getString(LISTENER_STATUS, "unknown").orEmpty(),
            "connectedAt" to values.getLong(LISTENER_CONNECTED_AT, 0L),
            "disconnectedAt" to values.getLong(LISTENER_DISCONNECTED_AT, 0L),
            "lastCandidateAt" to values.getLong(LAST_CANDIDATE_POST_TIME, 0L),
        )
    }

    fun categories(context: Context): List<String> = synchronized(lock) {
        val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
        val raw = preferences.getString(CATEGORIES, null) ?: return defaultCategories
        val values = runCatching { JSONArray(raw) }.getOrNull() ?: return defaultCategories
        val saved = buildList {
            for (index in 0 until values.length()) {
                val category = values.optString(index).trim()
                if (category.isNotEmpty() && category !in this) add(category)
            }
        }
        saved.ifEmpty { defaultCategories }
    }

    fun saveCategories(context: Context, categories: List<String>): Boolean = synchronized(lock) {
        val cleaned = categories.map(String::trim)
        if (cleaned.isEmpty() || cleaned.any(String::isEmpty)) return false
        val uniqueCategories = cleaned.distinct()
        val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
        val rawMappings = preferences.getString(MERCHANT_MAPPINGS, null)
        val updatedMappings = rawMappings?.let { raw ->
            val mappings = runCatching { JSONArray(raw) }.getOrNull() ?: JSONArray()
            JSONArray().apply {
                for (index in 0 until mappings.length()) {
                    val mapping = mappings.optJSONObject(index) ?: continue
                    if (mapping.optString("category") in uniqueCategories) put(mapping)
                }
            }
        }

        val editor = preferences.edit().putString(CATEGORIES, JSONArray(uniqueCategories).toString())
        if (updatedMappings != null) editor.putString(MERCHANT_MAPPINGS, updatedMappings.toString())
        editor.commit()
    }

    fun merchantMappings(context: Context): List<Map<String, String>> = synchronized(lock) {
        val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
        val raw = preferences.getString(MERCHANT_MAPPINGS, null) ?: return emptyList()
        val values = runCatching { JSONArray(raw) }.getOrNull() ?: return emptyList()
        buildList {
            for (index in 0 until values.length()) {
                val mapping = values.optJSONObject(index) ?: continue
                val keyword = mapping.optString("keyword").trim()
                val category = mapping.optString("category").trim()
                if (keyword.isNotEmpty() && category in categories(context)) {
                    add(mapOf("keyword" to keyword, "category" to category))
                }
            }
        }
    }

    fun saveMerchantMappings(
        context: Context,
        mappings: List<Map<String, String>>,
    ): Boolean = synchronized(lock) {
        val validCategories = categories(context).toSet()
        val normalized = mappings.map { mapping ->
            mapping["keyword"]?.trim().orEmpty() to mapping["category"]?.trim().orEmpty()
        }
        if (normalized.any { (keyword, category) ->
                keyword.isEmpty() || category !in validCategories
            }
        ) return false

        val seenKeywords = mutableSetOf<String>()
        val json = JSONArray()
        normalized.forEach { (keyword, category) ->
            if (seenKeywords.add(keyword.lowercase(java.util.Locale.ROOT))) {
                json.put(JSONObject().put("keyword", keyword).put("category", category))
            }
        }
        context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            .edit()
            .putString(MERCHANT_MAPPINGS, json.toString())
            .commit()
    }

    fun save(context: Context, payment: ParsedPaymentNotification) {
        synchronized(lock) {
            val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            val storedCandidates = preferences.getString(CANDIDATES, null)
            val candidates = if (storedCandidates == null) {
                migrateLegacyCandidate(preferences)
            } else {
                readCandidates(storedCandidates)
            }.toMutableList()
            val existingIndex = candidates.indexOfFirst {
                val sameNotification = payment.notificationKey.isNotBlank() &&
                    it.optString("notificationKey") == payment.notificationKey &&
                    kotlin.math.abs(it.optLong("postedAt") - payment.postedAt) <= 30_000L &&
                    it.optLong("amountCents", -1L) == payment.amountCents &&
                    it.optString("title") == payment.title &&
                    it.optString("text") == payment.text
                sameNotification || it.optString("dedupeKey") == payment.dedupeKey
            }
            val status = if (existingIndex >= 0) {
                candidates[existingIndex].optString("status", CandidateStatus.PENDING.name)
            } else {
                CandidateStatus.PENDING.name
            }
            if (status == CandidateStatus.IGNORED.name) return
            val stableDedupeKey = if (existingIndex >= 0) {
                candidates[existingIndex].optString("dedupeKey", payment.dedupeKey)
            } else {
                payment.dedupeKey
            }
            val candidate = payment.toJson(status, stableDedupeKey)

            if (isAutoRecordEnabled(context)) {
                candidate.put("status", CandidateStatus.CONFIRMED.name)
                val storedEntries = preferences.getString(LEDGER_ENTRIES, null)
                val entries = (if (storedEntries == null) {
                    migrateLegacyLedgerEntries(context, preferences)
                } else {
                    readLedgerEntries(storedEntries)
                }).toMutableList()
                val entryId = stableDedupeKey
                val existingEntryIndex = entries.indexOfFirst {
                    it.optString("id") == entryId ||
                        it.optString("candidateKey") == stableDedupeKey
                }
                if (existingEntryIndex < 0) {
                    entries.add(0, payment.toLedgerEntry(context, stableDedupeKey))
                }

                if (existingIndex >= 0) {
                    candidates[existingIndex] = candidate
                } else {
                    candidates.add(candidate)
                }

                val sortedCandidates = trimCandidates(candidates)
                val saved = preferences.edit()
                    .putString(CANDIDATES, JSONArray(sortedCandidates).toString())
                    .putString(LEDGER_ENTRIES, JSONArray(entries).toString())
                    .commit()
                if (!saved) {
                    candidate.put("status", CandidateStatus.PENDING.name)
                    val retryCandidates = candidates.toMutableList()
                    if (existingIndex >= 0) {
                        retryCandidates[existingIndex] = candidate
                    } else {
                        retryCandidates.add(candidate)
                    }
                    preferences.edit()
                        .putString(CANDIDATES, JSONArray(trimCandidates(retryCandidates)).toString())
                        .commit()
                    return
                }
                return
            }

            if (existingIndex >= 0) {
                candidates[existingIndex] = candidate
            } else {
                candidates.add(candidate)
            }

            val trimmed = trimCandidates(candidates)
            preferences.edit().putString(CANDIDATES, JSONArray(trimmed).toString()).commit()
        }
    }

    private fun trimCandidates(candidates: List<JSONObject>): List<JSONObject> {
        val sorted = candidates.sortedByDescending { it.optLong("postedAt") }
        val keepAllPending = sorted.filter {
            it.optString("status") == CandidateStatus.PENDING.name
        }
        val retainedOther = sorted
            .filter { it.optString("status") != CandidateStatus.PENDING.name }
            .take((MAX_CANDIDATES - keepAllPending.size).coerceAtLeast(0))
        return (keepAllPending + retainedOther).sortedByDescending { it.optLong("postedAt") }
    }

    fun all(context: Context): List<Map<String, Any?>> = synchronized(lock) {
        val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
        val stored = preferences.getString(CANDIDATES, null)
        val candidates = if (stored == null) migrateLegacyCandidate(preferences) else readCandidates(stored)
        candidates
            .sortedByDescending { it.optLong("postedAt") }
            .map(::toMap)
    }

    fun updateStatus(context: Context, dedupeKey: String, status: CandidateStatus): Boolean =
        synchronized(lock) {
            val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            val candidates = readCandidates(preferences.getString(CANDIDATES, null))
            val candidate = candidates.firstOrNull { it.optString("dedupeKey") == dedupeKey }
                ?: return false
            if (candidate.optString("status") == CandidateStatus.IGNORED.name &&
                status != CandidateStatus.IGNORED
            ) return false
            candidate.put("status", status.name)
            preferences.edit().putString(CANDIDATES, JSONArray(candidates).toString()).commit()
        }

    /** Persist the confirmed candidate and corresponding ledger row together. */
    fun confirmAndSaveLedgerEntry(
        context: Context,
        dedupeKey: String,
        entry: Map<String, Any?>,
    ): Boolean = synchronized(lock) {
        val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
        val candidates = readCandidates(preferences.getString(CANDIDATES, null)).toMutableList()
        val candidate = candidates.firstOrNull { it.optString("dedupeKey") == dedupeKey }
            ?: return false
        if (candidate.optString("status") == CandidateStatus.IGNORED.name) return false
        candidate.put("status", CandidateStatus.CONFIRMED.name)

        val storedEntries = preferences.getString(LEDGER_ENTRIES, null)
        val entries = (if (storedEntries == null) {
            migrateLegacyLedgerEntries(context, preferences)
        } else {
            readLedgerEntries(storedEntries)
        }).toMutableList()
        val entryId = entry["id"]?.toString().orEmpty().ifBlank { dedupeKey }
        val entryJson = entry.toJson()
        val existingIndex = entries.indexOfFirst {
            it.optString("id") == entryId || it.optString("candidateKey") == dedupeKey
        }
        if (existingIndex >= 0) entries[existingIndex] = entryJson else entries.add(0, entryJson)

        preferences.edit()
            .putString(CANDIDATES, JSONArray(candidates).toString())
            .putString(LEDGER_ENTRIES, JSONArray(entries).toString())
            .commit()
    }

    fun ledgerEntries(context: Context): List<Map<String, Any?>> = synchronized(lock) {
        val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
        val saved = preferences.getString(LEDGER_ENTRIES, null)
        val entries = if (saved == null) migrateLegacyLedgerEntries(context, preferences) else readLedgerEntries(saved)
        entries.map { it.ledgerEntryToMap() }
    }

    fun saveLedgerEntries(context: Context, entries: List<Map<String, Any?>>): Boolean =
        synchronized(lock) {
            val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            val storedEntries = preferences.getString(LEDGER_ENTRIES, null)
            val ledger = (if (storedEntries == null) {
                migrateLegacyLedgerEntries(context, preferences)
            } else {
                readLedgerEntries(storedEntries)
            }).toMutableList()

            entries.forEach { entry ->
                val entryJson = entry.toJson()
                val entryId = entry["id"]?.toString().orEmpty()
                val candidateKey = entry["candidateKey"]?.toString().orEmpty()
                val existingIndex = ledger.indexOfFirst { existing ->
                    (candidateKey.isNotBlank() && existing.optString("candidateKey") == candidateKey) ||
                        (entryId.isNotBlank() && existing.optString("id") == entryId)
                }
                if (existingIndex >= 0) {
                    ledger[existingIndex] = entryJson
                } else {
                    ledger.add(entryJson)
                }
            }

            preferences.edit()
                .putString(LEDGER_ENTRIES, JSONArray(ledger).toString())
                .commit()
        }

    private fun migrateLegacyLedgerEntries(
        context: Context,
        preferences: android.content.SharedPreferences,
    ): List<JSONObject> {
        val legacyPreferences = context.getSharedPreferences("ledger_entries", Context.MODE_PRIVATE)
        val raw = legacyPreferences.getString("entries", null) ?: return emptyList()
        val entries = readLedgerEntries(raw)
        if (preferences.edit().putString(LEDGER_ENTRIES, JSONArray(entries).toString()).commit()) {
            legacyPreferences.edit().remove("entries").commit()
        }
        return entries
    }

    private fun migrateLegacyCandidate(preferences: android.content.SharedPreferences): List<JSONObject> {
        val legacy = preferences.getString(LEGACY_LATEST, null) ?: return emptyList()
        val candidate = runCatching { JSONObject(legacy) }.getOrNull() ?: return emptyList()
        if (!candidate.has("status")) candidate.put("status", CandidateStatus.PENDING.name)
        val candidates = listOf(candidate)
        preferences.edit()
            .putString(CANDIDATES, JSONArray(candidates).toString())
            .remove(LEGACY_LATEST)
            .apply()
        return candidates
    }

    private fun readCandidates(raw: String?): List<JSONObject> {
        if (raw.isNullOrBlank()) return emptyList()
        val array = runCatching { JSONArray(raw) }.getOrNull() ?: return emptyList()
        return buildList {
            for (index in 0 until array.length()) {
                val candidate = array.optJSONObject(index) ?: continue
                if (!candidate.has("status")) {
                    candidate.put("status", CandidateStatus.PENDING.name)
                }
                add(candidate)
            }
        }
    }

    private fun readLedgerEntries(raw: String?): List<JSONObject> {
        if (raw.isNullOrBlank()) return emptyList()
        val array = runCatching { JSONArray(raw) }.getOrNull() ?: return emptyList()
        return buildList {
            for (index in 0 until array.length()) {
                val entry = array.optJSONObject(index) ?: continue
                add(entry)
            }
        }
    }

    private fun Map<String, Any?>.toJson() = JSONObject().apply {
        forEach { (key, value) -> put(key, value ?: JSONObject.NULL) }
    }

    private fun JSONObject.ledgerEntryToMap(): Map<String, Any?> = buildMap {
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
        put("timeEpochMillis", if (isNull("timeEpochMillis")) null else optLong("timeEpochMillis"))
    }

    private fun toMap(candidate: JSONObject): Map<String, Any?> = buildMap {
        put("sourcePackage", candidate.optString("sourcePackage"))
        put("title", candidate.optString("title"))
        put("text", candidate.optString("text"))
        put("amountCents", if (candidate.isNull("amountCents")) null else candidate.optLong("amountCents"))
        put("direction", candidate.optString("direction"))
        put("postedAt", candidate.optLong("postedAt"))
        put("notificationKey", candidate.optString("notificationKey"))
        put("dedupeKey", candidate.optString("dedupeKey"))
        put("status", candidate.optString("status", CandidateStatus.PENDING.name))
    }

    private fun ParsedPaymentNotification.toJson(status: String, stableDedupeKey: String) = JSONObject().apply {
        put("sourcePackage", sourcePackage)
        put("title", title)
        put("text", text)
        put("amountCents", amountCents ?: JSONObject.NULL)
        put("direction", direction.name)
        put("postedAt", postedAt)
        put("notificationKey", notificationKey)
        put("dedupeKey", stableDedupeKey)
        put("status", status)
    }

    private fun ParsedPaymentNotification.toLedgerEntry(
        context: Context,
        dedupeKey: String,
    ) = JSONObject().apply {
        val merchant = merchantName()
        put("id", dedupeKey)
        put("merchant", merchant)
        put("amount", (amountCents ?: 0L).toDouble() / 100.0)
        put("category", categoryName(context, merchant))
        put("time", java.text.SimpleDateFormat("M月d日 HH:mm", java.util.Locale.SIMPLIFIED_CHINESE)
            .format(java.util.Date(postedAt)))
        put("timeEpochMillis", postedAt)
        put("channel", PaymentNotificationParser.sourceName(sourcePackage) ?: sourcePackage)
        put("source", "automatic")
        put("pending", false)
        put("type", when (direction) {
            PaymentDirection.INCOME -> "income"
            PaymentDirection.REFUND -> "refund"
            else -> "expense"
        })
        put("note", "$title $text".trim())
        put("candidateKey", dedupeKey)
    }

    private fun ParsedPaymentNotification.merchantName(): String {
        val genericTitles = setOf("微信支付", "支付宝", "美团", "支付成功", "付款成功", "交易提醒")
        if (title.isNotBlank() && title !in genericTitles) return title.take(24)

        val merchant = Regex("(?:向|支付给|付款给|商户[：:])\\s*[【「]?([^】」,，。；;\\s]{1,24})")
            .find(text)
            ?.groupValues
            ?.getOrNull(1)
            ?.trim()
        return merchant?.takeIf(String::isNotBlank)
            ?: PaymentNotificationParser.sourceName(sourcePackage)
            ?: "未命名记录"
    }

    private fun ParsedPaymentNotification.categoryName(context: Context, merchant: String): String {
        val matchingText = "$merchant $title $text"
        val mappedCategory = merchantMappings(context)
            .asSequence()
            .filter { mapping ->
                matchingText.contains(mapping.getValue("keyword"), ignoreCase = true)
            }
            .sortedByDescending { mapping -> mapping.getValue("keyword").length }
            .map { mapping -> mapping.getValue("category") }
            .firstOrNull()
        if (mappedCategory != null) return mappedCategory

        val content = "$title $text"
        return when {
            Regex("餐|外卖|咖啡|奶茶|餐厅|美食|超市|盒马|便利店|美团|饿了么").containsMatchIn(content) -> "餐饮"
            Regex("滴滴|打车|地铁|公交|出行|加油|停车|高德").containsMatchIn(content) -> "交通"
            Regex("淘宝|天猫|京东|拼多多|购物|商城|买").containsMatchIn(content) -> "购物"
            Regex("电影|音乐|游戏|会员|娱乐|视频").containsMatchIn(content) -> "娱乐"
            Regex("医院|药店|医疗|诊所").containsMatchIn(content) -> "医疗"
            Regex("培训|课程|学校|教育|学费").containsMatchIn(content) -> "教育"
            Regex("房租|物业|水费|电费|燃气|住房").containsMatchIn(content) -> "住房"
            else -> "其他"
        }
    }

    private const val LEDGER_ENTRIES = "ledger_entries"
}

enum class CandidateStatus {
    PENDING,
    CONFIRMED,
    IGNORED,
}
