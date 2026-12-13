package com.waitylyou.keep_accounts_app

import android.content.Context
import android.content.Intent
import android.app.Activity
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import androidx.core.content.FileProvider
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import java.util.concurrent.Executors

/** Reads GitHub Releases and hands verified APKs to Android's package installer. */
object AppUpdateManager {
    private const val OWNER = "admintertar"
    private const val REPOSITORY = "keep_accounts_app"
    private const val EXPECTED_PACKAGE = "com.waitylyou.keep_accounts_app"
    private const val RELEASES_API = "https://api.github.com/repos/$OWNER/$REPOSITORY/releases/latest"
    private const val CONNECT_TIMEOUT_MS = 12_000
    private const val READ_TIMEOUT_MS = 30_000
    private const val MAX_APK_BYTES = 300L * 1024 * 1024
    private const val UPDATE_CHECK_PREFERENCES = "app_update_checks"
    private const val LAST_AUTOMATIC_CHECK = "last_automatic_check"
    private val executor = Executors.newSingleThreadExecutor()
    @Volatile private var downloadInProgress = false
    @Volatile private var downloadCancelled = false
    @Volatile private var downloadedBytes = 0L
    @Volatile private var expectedDownloadBytes = 0L
    private val proxyPrefixes = listOf(
        "https://gh-proxy.com/",
        "https://gh-proxy.org/",
    )

    fun currentAppInfo(context: Context): Map<String, Any> {
        val info = packageInfo(context, context.packageName)
        return mapOf(
            "versionName" to (info.versionName ?: ""),
            "versionCode" to versionCode(info),
        )
    }

    fun shouldCheckAutomatically(context: Context): Boolean {
        val preferences = context.getSharedPreferences(
            UPDATE_CHECK_PREFERENCES,
            Context.MODE_PRIVATE,
        )
        val now = System.currentTimeMillis()
        val previousCheck = preferences.getLong(LAST_AUTOMATIC_CHECK, 0L)
        return now - previousCheck >= 24L * 60 * 60 * 1000
    }

    fun markAutomaticCheckComplete(context: Context) {
        context.getSharedPreferences(UPDATE_CHECK_PREFERENCES, Context.MODE_PRIVATE)
            .edit()
            .putLong(LAST_AUTOMATIC_CHECK, System.currentTimeMillis())
            .apply()
    }

    fun checkForUpdate(context: Context, callback: (Result<Map<String, Any>>) -> Unit) {
        executor.execute {
            val result = runCatching { checkForUpdateBlocking(context) }
            callback(result)
        }
    }

    fun download(
        context: Context,
        manifest: Map<*, *>,
        callback: (Result<File>) -> Unit,
    ) {
        executor.execute {
            downloadInProgress = true
            downloadCancelled = false
            downloadedBytes = 0L
            expectedDownloadBytes = (manifest["sizeBytes"] as? Number)?.toLong() ?: 0L
            val result = runCatching {
                downloadBlocking(context, manifest)
            }
            downloadInProgress = false
            callback(result)
        }
    }

    fun downloadProgress(): Map<String, Any> = mapOf(
        "downloading" to downloadInProgress,
        "downloadedBytes" to downloadedBytes,
        "totalBytes" to expectedDownloadBytes,
    )

    fun cancelDownload() {
        downloadCancelled = true
    }

    private fun checkForUpdateBlocking(context: Context): Map<String, Any> {
        val currentVersionCode = versionCode(packageInfo(context, context.packageName))
        var lastError: Exception? = null
        releaseEndpoints().forEach { endpoint ->
            try {
                val release = getJson(endpoint)
                if (release.optBoolean("draft") || release.optBoolean("prerelease")) {
                    return mapOf("status" to "unavailable", "available" to false)
                }
                val assets = release.optJSONArray("assets")
                    ?: return mapOf("status" to "unavailable", "available" to false)
                val manifestAsset = (0 until assets.length())
                    .mapNotNull { assets.optJSONObject(it) }
                    .firstOrNull { it.optString("name") == "update.json" }
                    ?: error("Release is missing update.json")
                val manifestUrl = manifestAsset.getString("browser_download_url")
                check(
                    manifestUrl.startsWith(
                        "https://github.com/$OWNER/$REPOSITORY/releases/download/",
                    ),
                ) { "Unexpected update manifest URL" }
                val manifest = getJsonWithFallback(manifestUrl)
                validateManifest(manifest)
                val latestVersionCode = manifest.getLong("versionCode")
                if (latestVersionCode <= currentVersionCode) {
                    return mapOf("status" to "current", "available" to false)
                }
                val apkUrl = assetUrl(assets, manifest.getString("apkName"))
                return mapOf(
                    "status" to "available",
                    "available" to true,
                    "versionName" to manifest.getString("versionName"),
                    "versionCode" to latestVersionCode,
                    "apkName" to manifest.getString("apkName"),
                    "sizeBytes" to manifest.getLong("sizeBytes"),
                    "sha256" to manifest.getString("sha256"),
                    "releaseNotes" to release.optString("body"),
                    "releaseUrl" to release.optString("html_url"),
                    "apkUrl" to apkUrl,
                )
            } catch (error: Exception) {
                lastError = error
            }
        }
        if (lastError != null) throw lastError
        return mapOf("status" to "current", "available" to false)
    }

    private fun downloadBlocking(context: Context, manifest: Map<*, *>): File {
        val apkName = manifest["apkName"] as? String ?: error("Missing APK name")
        val apkUrl = manifest["apkUrl"] as? String ?: error("Missing APK URL")
        val sizeBytes = (manifest["sizeBytes"] as? Number)?.toLong() ?: error("Missing APK size")
        val sha256 = manifest["sha256"] as? String ?: error("Missing APK hash")
        val versionCode = (manifest["versionCode"] as? Number)?.toLong()
            ?: error("Missing APK version")
        check(apkName.matches(Regex("[A-Za-z0-9._-]+\\.apk"))) { "Invalid APK name" }
        check(sizeBytes in 1..MAX_APK_BYTES) { "Invalid APK size" }
        check(sha256.matches(Regex("[a-fA-F0-9]{64}"))) { "Invalid APK hash" }
        check(apkUrl.startsWith("https://github.com/$OWNER/$REPOSITORY/releases/download/")) {
            "Unexpected release asset URL"
        }
        val file = File(context.cacheDir, "updates/$apkName")
        file.parentFile?.mkdirs()
        downloadToFile(apkUrl, file, sizeBytes)
        check(file.length() == sizeBytes) { "Downloaded size does not match" }
        check(sha256(file).equals(sha256, ignoreCase = true)) { "APK hash does not match" }
        verifyApk(context, file, versionCode)
        return file
    }

    fun openInstaller(activity: Activity, file: File) {
        val uri = FileProvider.getUriForFile(
            activity,
            "${activity.packageName}.updates",
            file,
        )
        val intent = Intent(Intent.ACTION_VIEW)
            .setDataAndType(uri, "application/vnd.android.package-archive")
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        activity.startActivity(intent)
    }

    private fun verifyApk(context: Context, file: File, expectedVersionCode: Long) {
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            @Suppress("DEPRECATION")
            PackageManager.GET_SIGNATURES
        }
        val apkInfo = packageManagerGetArchiveInfo(context.packageManager, file.absolutePath, flags)
            ?: error("Downloaded file is not an APK")
        check(apkInfo.packageName == EXPECTED_PACKAGE) { "APK package name does not match" }
        check(versionCode(apkInfo) == expectedVersionCode) { "APK version does not match" }
        val installedInfo = packageInfo(context, context.packageName, flags)
        check(versionCode(apkInfo) > versionCode(installedInfo)) {
            "APK version is not newer than installed application"
        }
        val installedSignatures = signatures(installedInfo)
        val apkSignatures = signatures(apkInfo)
        check(installedSignatures.isNotEmpty() && installedSignatures == apkSignatures) {
            "APK signer does not match installed application"
        }
    }

    private fun signatures(info: PackageInfo): Set<String> {
        val signatures = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.signingInfo?.apkContentsSigners
        } else {
            @Suppress("DEPRECATION")
            info.signatures
        } ?: return emptySet()
        return signatures.map { signature ->
            MessageDigest.getInstance("SHA-256")
                .digest(signature.toByteArray())
                .joinToString("") { "%02x".format(it) }
        }.toSet()
    }

    private fun validateManifest(manifest: JSONObject) {
        check(manifest.optInt("schemaVersion") == 1) { "Unsupported update manifest" }
        check(manifest.optString("packageName") == EXPECTED_PACKAGE) { "Package name does not match" }
        check(manifest.optString("apkName").matches(Regex("[A-Za-z0-9._-]+\\.apk"))) {
            "Invalid APK name"
        }
        check(manifest.optLong("versionCode") > 0) { "Invalid version code" }
        check(manifest.optLong("sizeBytes") in 1..MAX_APK_BYTES) { "Invalid APK size" }
        check(manifest.optString("sha256").matches(Regex("[a-fA-F0-9]{64}"))) {
            "Invalid APK hash"
        }
    }

    private fun assetUrl(assets: org.json.JSONArray, name: String): String {
        val asset = (0 until assets.length())
            .mapNotNull { assets.optJSONObject(it) }
            .firstOrNull { it.optString("name") == name }
            ?: error("APK asset not found")
        val url = asset.getString("browser_download_url")
        check(url.startsWith("https://github.com/$OWNER/$REPOSITORY/releases/download/")) {
            "Unexpected release asset URL"
        }
        return url
    }

    private fun releaseEndpoints(): List<String> = proxyPrefixes.map { prefix ->
        prefix + RELEASES_API
    } + RELEASES_API

    private fun getJson(url: String): JSONObject {
        val connection = openConnection(url)
        check(connection.responseCode in 200..299) { "Update service request failed" }
        return connection.inputStream.bufferedReader().use { reader ->
            JSONObject(reader.readText())
        }
    }

    private fun getJsonWithFallback(url: String): JSONObject {
        var lastError: Exception? = null
        jsonUrls(url).forEach { candidate ->
            try {
                return getJson(candidate)
            } catch (error: Exception) {
                lastError = error
            }
        }
        throw lastError ?: IllegalStateException("Update service unavailable")
    }

    private fun jsonUrls(url: String): List<String> = when {
        url.startsWith(RELEASES_API) -> releaseEndpoints()
        url.startsWith("https://github.com/") -> proxyPrefixes.map { it + url } + url
        else -> listOf(url)
    }

    private fun downloadToFile(url: String, file: File, expectedSize: Long) {
        var error: Exception? = null
        downloadUrls(url).forEach { candidate ->
            try {
                check(!downloadCancelled) { "Download cancelled" }
                downloadedBytes = 0L
                val connection = openConnection(candidate)
                val finalHost = connection.url.host.lowercase()
                check(isAllowedDownloadHost(finalHost)) { "Unexpected download host" }
                check(connection.responseCode in 200..299) { "Download failed" }
                val contentLength = connection.contentLengthLong
                if (contentLength > 0) check(contentLength == expectedSize) {
                    "APK size does not match manifest"
                }
                connection.inputStream.use { input ->
                    FileOutputStream(file).use { output ->
                        val buffer = ByteArray(DEFAULT_BUFFER_SIZE)
                        var total = 0L
                        while (true) {
                            check(!downloadCancelled) { "Download cancelled" }
                            val count = input.read(buffer)
                            if (count < 0) break
                            total += count
                            check(total <= expectedSize) { "APK exceeds expected size" }
                            output.write(buffer, 0, count)
                            downloadedBytes = total
                        }
                    }
                }
                return
            } catch (failure: Exception) {
                file.delete()
                if (downloadCancelled) throw failure
                error = failure
            }
        }
        throw error ?: IllegalStateException("Download failed")
    }

    private fun downloadUrls(url: String): List<String> = proxyPrefixes.map { prefix ->
        prefix + url
    } + url

    private fun isAllowedDownloadHost(host: String): Boolean =
        host == "github.com" ||
            host == "api.github.com" ||
            host == "gh-proxy.com" ||
            host == "gh-proxy.org" ||
            host.endsWith(".githubusercontent.com") ||
            host.endsWith(".amazonaws.com")

    private fun openConnection(address: String): HttpURLConnection {
        var currentUrl = URL(address)
        repeat(6) { redirectCount ->
            check(currentUrl.protocol == "https") { "Insecure update URL" }
            check(isAllowedDownloadHost(currentUrl.host.lowercase())) {
                "Unexpected update host"
            }
            val connection = currentUrl.openConnection() as HttpURLConnection
            connection.connectTimeout = CONNECT_TIMEOUT_MS
            connection.readTimeout = READ_TIMEOUT_MS
            connection.instanceFollowRedirects = false
            connection.setRequestProperty(
                "Accept",
                "application/vnd.github+json, application/json",
            )
            connection.setRequestProperty("User-Agent", "KeepAccounts-Android")
            val status = connection.responseCode
            if (status in 300..399) {
                check(redirectCount < 5) { "Too many update redirects" }
                val location = connection.getHeaderField("Location")
                    ?: error("Update redirect is missing its destination")
                currentUrl = URL(currentUrl, location)
                connection.disconnect()
            } else {
                return connection
            }
        }
        error("Too many update redirects")
    }

    private fun sha256(file: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        file.inputStream().buffered().use { input ->
            val buffer = ByteArray(DEFAULT_BUFFER_SIZE)
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                digest.update(buffer, 0, count)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) }
    }

    private fun packageInfo(context: Context, packageName: String, flags: Int = 0): PackageInfo =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            context.packageManager.getPackageInfo(
                packageName,
                PackageManager.PackageInfoFlags.of(flags.toLong()),
            )
        } else {
            @Suppress("DEPRECATION")
            context.packageManager.getPackageInfo(packageName, flags)
        }

    private fun packageManagerGetArchiveInfo(
        packageManager: PackageManager,
        path: String,
        flags: Int,
    ): PackageInfo? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
        packageManager.getPackageArchiveInfo(path, PackageManager.PackageInfoFlags.of(flags.toLong()))
    } else {
        @Suppress("DEPRECATION")
        packageManager.getPackageArchiveInfo(path, flags)
    }

    private fun versionCode(info: PackageInfo): Long =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) info.longVersionCode
        else @Suppress("DEPRECATION") info.versionCode.toLong()
}
