package com.waitylyou.keep_accounts_app

import android.app.NotificationManager
import android.app.ActivityManager
import android.os.Handler
import android.os.Looper
import android.content.ComponentName
import android.content.Intent
import android.net.Uri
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
        const val APP_VERSION_INFO = "appVersionInfo"
        const val CHECK_FOR_APP_UPDATE = "checkForAppUpdate"
        const val DOWNLOAD_AND_INSTALL_UPDATE = "downloadAndInstallUpdate"
        const val OPEN_UPDATE_INSTALLER = "openUpdateInstaller"
        const val REQUEST_UPDATE_INSTALL_PERMISSION = "requestUpdateInstallPermission"
        const val APP_UPDATE_DOWNLOAD_PROGRESS = "appUpdateDownloadProgress"
        const val CANCEL_APP_UPDATE_DOWNLOAD = "cancelAppUpdateDownload"
        const val OPEN_APP_RELEASE_PAGE = "openAppReleasePage"
        const val SHOULD_CHECK_APP_UPDATE_AUTOMATICALLY = "shouldCheckAppUpdateAutomatically"
        const val MARK_AUTOMATIC_APP_UPDATE_CHECK_COMPLETE = "markAutomaticAppUpdateCheckComplete"
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var verifiedUpdateFile: java.io.File? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    IS_ACCESS_GRANTED -> result.success(isNotificationAccessGranted())
                    LISTENER_DIAGNOSTICS -> result.success(
                        listenerDiagnostics(),
                    )
                    APP_VERSION_INFO -> result.success(AppUpdateManager.currentAppInfo(this))
                    SHOULD_CHECK_APP_UPDATE_AUTOMATICALLY -> result.success(
                        AppUpdateManager.shouldCheckAutomatically(this),
                    )
                    MARK_AUTOMATIC_APP_UPDATE_CHECK_COMPLETE -> {
                        AppUpdateManager.markAutomaticCheckComplete(this)
                        result.success(null)
                    }
                    CHECK_FOR_APP_UPDATE -> AppUpdateManager.checkForUpdate(this) { update ->
                        mainHandler.post {
                            update.fold(
                                onSuccess = result::success,
                                onFailure = { result.error("update_unavailable", it.message, null) },
                            )
                        }
                    }
                    DOWNLOAD_AND_INSTALL_UPDATE -> {
                        val manifest = call.arguments as? Map<*, *>
                        if (manifest == null) {
                            result.error("invalid_arguments", "update manifest is required", null)
                        } else {
                            AppUpdateManager.download(this, manifest) { downloaded ->
                                mainHandler.post {
                                    downloaded.fold(
                                        onSuccess = { file ->
                                            verifiedUpdateFile = file
                                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                                                !packageManager.canRequestPackageInstalls()
                                            ) {
                                                result.success(mapOf("status" to "permission_required"))
                                            } else {
                                                runCatching {
                                                    AppUpdateManager.openInstaller(this, file)
                                                }.onSuccess {
                                                    result.success(mapOf("status" to "installer_opened"))
                                                }.onFailure { error ->
                                                    result.error("installer_unavailable", error.message, null)
                                                }
                                            }
                                        },
                                        onFailure = { error ->
                                            val code = if (error.message?.contains("hash", true) == true ||
                                                error.message?.contains("signer", true) == true ||
                                                error.message?.contains("APK", true) == true ||
                                                error.message?.contains("size", true) == true ||
                                                error.message?.contains("version", true) == true ||
                                                error.message?.contains("package name", true) == true
                                            ) "verification_failed" else "download_failed"
                                            result.error(code, error.message, null)
                                        },
                                    )
                                }
                            }
                        }
                    }
                    OPEN_UPDATE_INSTALLER -> {
                        val file = verifiedUpdateFile
                        if (file == null || !file.exists()) {
                            result.error("update_file_missing", "Download the update first", null)
                        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            !packageManager.canRequestPackageInstalls()
                        ) {
                            result.success(false)
                        } else {
                            runCatching {
                                AppUpdateManager.openInstaller(this, file)
                            }.onSuccess {
                                result.success(true)
                            }.onFailure { error ->
                                result.error("installer_unavailable", error.message, null)
                            }
                        }
                    }
                    APP_UPDATE_DOWNLOAD_PROGRESS -> result.success(AppUpdateManager.downloadProgress())
                    CANCEL_APP_UPDATE_DOWNLOAD -> {
                        AppUpdateManager.cancelDownload()
                        result.success(null)
                    }
                    OPEN_APP_RELEASE_PAGE -> {
                        runCatching {
                            startActivity(
                                Intent(
                                    Intent.ACTION_VIEW,
                                    Uri.parse("https://github.com/admintertar/keep_accounts_app/releases/latest"),
                                ),
                            )
                        }.onSuccess {
                            result.success(true)
                        }.onFailure { error ->
                            result.error("browser_unavailable", error.message, null)
                        }
                    }
                    REQUEST_UPDATE_INSTALL_PERMISSION -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            !packageManager.canRequestPackageInstalls()
                        ) {
                            val intent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES)
                                .setData(android.net.Uri.parse("package:$packageName"))
                            openSystemSettings(intent, Intent(Settings.ACTION_SETTINGS))
                            result.success(false)
                        } else {
                            result.success(true)
                        }
                    }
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
