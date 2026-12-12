package com.waitylyou.keep_accounts_app

import android.app.NotificationManager
import android.app.ActivityManager
import android.content.ComponentName
import android.content.Intent
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private companion object {
        const val CHANNEL = "com.waitylyou.keep_accounts_app/notifications"
        const val IS_ACCESS_GRANTED = "isNotificationAccessGranted"
        const val LISTENER_DIAGNOSTICS = "listenerDiagnostics"
        const val OPEN_ACCESS_SETTINGS = "openNotificationAccessSettings"
        const val OPEN_APP_SETTINGS = "openAppSettings"
        const val OPEN_BATTERY_SETTINGS = "openBatterySettings"
        const val LIST_PAYMENT_CANDIDATES = "listPaymentCandidates"
        const val UPDATE_PAYMENT_STATUS = "updatePaymentStatus"
        const val LIST_LEDGER_ENTRIES = "listLedgerEntries"
        const val SAVE_LEDGER_ENTRIES = "saveLedgerEntries"
        const val CONFIRM_PAYMENT_CANDIDATE = "confirmPaymentCandidate"
        const val IS_AUTO_RECORD_ENABLED = "isAutoRecordEnabled"
        const val SET_AUTO_RECORD_ENABLED = "setAutoRecordEnabled"
        const val LIST_CATEGORIES = "listCategories"
        const val SAVE_CATEGORIES = "saveCategories"
        const val LIST_MERCHANT_MAPPINGS = "listMerchantMappings"
        const val SAVE_MERCHANT_MAPPINGS = "saveMerchantMappings"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    IS_ACCESS_GRANTED -> result.success(isNotificationAccessGranted())
                    LISTENER_DIAGNOSTICS -> result.success(
                        listenerDiagnostics(),
                    )
                    IS_AUTO_RECORD_ENABLED -> result.success(
                        PaymentNotificationStore.isAutoRecordEnabled(this),
                    )
                    SET_AUTO_RECORD_ENABLED -> {
                        val enabled = call.arguments as? Boolean
                        if (enabled == null) {
                            result.error("invalid_arguments", "enabled boolean is required", null)
                        } else {
                            result.success(PaymentNotificationStore.setAutoRecordEnabled(this, enabled))
                        }
                    }
                    LIST_CATEGORIES -> result.success(PaymentNotificationStore.categories(this))
                    SAVE_CATEGORIES -> {
                        val categories = call.arguments as? List<*>
                        if (categories == null || categories.any { it !is String }) {
                            result.error("invalid_categories", "categories must be a list of strings", null)
                        } else {
                            result.success(
                                PaymentNotificationStore.saveCategories(
                                    this,
                                    categories.filterIsInstance<String>(),
                                ),
                            )
                        }
                    }
                    LIST_MERCHANT_MAPPINGS -> result.success(
                        PaymentNotificationStore.merchantMappings(this),
                    )
                    SAVE_MERCHANT_MAPPINGS -> {
                        val rawMappings = call.arguments as? List<*>
                        val mappings = rawMappings?.mapNotNull { rawMapping ->
                            val mapping = rawMapping as? Map<*, *> ?: return@mapNotNull null
                            val keyword = mapping["keyword"] as? String ?: return@mapNotNull null
                            val category = mapping["category"] as? String ?: return@mapNotNull null
                            mapOf("keyword" to keyword, "category" to category)
                        }
                        if (rawMappings == null || mappings == null || mappings.size != rawMappings.size) {
                            result.error("invalid_mappings", "mappings must contain keyword/category strings", null)
                        } else {
                            result.success(
                                PaymentNotificationStore.saveMerchantMappings(
                                    this,
                                    mappings,
                                ),
                            )
                        }
                    }
                    OPEN_ACCESS_SETTINGS -> {
                        openNotificationAccessSettings()
                        result.success(null)
                    }
                    OPEN_APP_SETTINGS -> {
                        openAppSettings()
                        result.success(null)
                    }
                    OPEN_BATTERY_SETTINGS -> {
                        openBatterySettings()
                        result.success(null)
                    }
                    LIST_PAYMENT_CANDIDATES -> result.success(PaymentNotificationStore.all(this))
                    LIST_LEDGER_ENTRIES -> result.success(PaymentNotificationStore.ledgerEntries(this))
                    SAVE_LEDGER_ENTRIES -> {
                        val entries = call.argument<List<Map<String, Any?>>>("entries")
                        if (entries == null) {
                            result.error("invalid_entries", "entries are required", null)
                        } else {
                            result.success(PaymentNotificationStore.saveLedgerEntries(this, entries))
                        }
                    }
                    CONFIRM_PAYMENT_CANDIDATE -> {
                        val dedupeKey = call.argument<String>("dedupeKey")
                        val entry = call.argument<Map<String, Any?>>("entry")
                        if (dedupeKey.isNullOrBlank() || entry == null) {
                            result.error("invalid_arguments", "dedupeKey and entry are required", null)
                        } else {
                            result.success(
                                PaymentNotificationStore.confirmAndSaveLedgerEntry(
                                    this,
                                    dedupeKey,
                                    entry,
                                ),
                            )
                        }
                    }
                    UPDATE_PAYMENT_STATUS -> {
                        val dedupeKey = call.argument<String>("dedupeKey")
                        val statusName = call.argument<String>("status")
                        if (dedupeKey.isNullOrBlank() || statusName.isNullOrBlank()) {
                            result.error("invalid_arguments", "dedupeKey and status are required", null)
                        } else {
                            val status = runCatching { CandidateStatus.valueOf(statusName) }.getOrNull()
                            if (status == null) {
                                result.error("invalid_status", "Unsupported candidate status", null)
                            } else {
                                result.success(
                                    PaymentNotificationStore.updateStatus(this, dedupeKey, status),
                                )
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun isNotificationAccessGranted(): Boolean {
        val component = ComponentName(this, PaymentNotificationListener::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            val manager = getSystemService(NotificationManager::class.java) ?: return false
            return manager.isNotificationListenerAccessGranted(component)
        }

        val enabledListeners = Settings.Secure.getString(
            contentResolver,
            "enabled_notification_listeners",
        ).orEmpty()
        return enabledListeners.split(':').any { value ->
            ComponentName.unflattenFromString(value) == component
        }
    }

    private fun listenerDiagnostics(): Map<String, Any?> {
        val diagnostics = PaymentNotificationStore.listenerDiagnostics(this).toMutableMap()
        val lastReportedStatus = diagnostics["status"] as? String
        diagnostics["status"] = when {
            PaymentNotificationListener.isConnected -> "connected"
            lastReportedStatus == "disconnected" -> "disconnected"
            else -> "unknown"
        }
        diagnostics["listenerCurrentlyConnected"] = PaymentNotificationListener.isConnected
        diagnostics["listenerReportedDisconnect"] = lastReportedStatus == "disconnected"
        diagnostics["notificationAccessGranted"] = isNotificationAccessGranted()
        diagnostics["manufacturer"] = Build.MANUFACTURER.orEmpty()
        diagnostics["backgroundRestricted"] = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            getSystemService(ActivityManager::class.java)?.isBackgroundRestricted()
        } else {
            null
        }
        diagnostics["ignoringBatteryOptimizations"] =
            getSystemService(PowerManager::class.java)
                ?.isIgnoringBatteryOptimizations(packageName)
        return diagnostics
    }

    private fun openNotificationAccessSettings() {
        val component = ComponentName(this, PaymentNotificationListener::class.java)
        val listIntent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val detailIntent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_DETAIL_SETTINGS)
                .putExtra(
                    Settings.EXTRA_NOTIFICATION_LISTENER_COMPONENT_NAME,
                    component.flattenToString(),
                )
            openSystemSettings(detailIntent, listIntent)
        } else {
            openSystemSettings(listIntent, Intent(Settings.ACTION_SETTINGS))
        }
    }

    private fun openAppSettings() {
        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
            .setData(android.net.Uri.fromParts("package", packageName, null))
        openSystemSettings(intent, Intent(Settings.ACTION_SETTINGS))
    }

    private fun openBatterySettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val intent = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
            openSystemSettings(intent, Intent(Settings.ACTION_SETTINGS))
        } else {
            openSystemSettings(Intent(Settings.ACTION_SETTINGS), Intent(Settings.ACTION_SETTINGS))
        }
    }

    private fun openSystemSettings(primary: Intent, fallback: Intent) {
        runCatching { startActivity(primary) }
            .onFailure { runCatching { startActivity(fallback) } }
    }
}
