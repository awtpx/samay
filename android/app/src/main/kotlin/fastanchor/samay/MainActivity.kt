package fastanchor.samay

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.security.KeyStore
import java.security.MessageDigest
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    companion object {
        private const val RELIABILITY_CHANNEL = "fastanchor.samay/device_reliability"
        private const val APK_UPDATER_CHANNEL = "fastanchor.samay/apk_updater"
        private const val APK_PROGRESS_CHANNEL = "fastanchor.samay/apk_download_progress"
        private const val HOME_WIDGET_CHANNEL = "fastanchor.samay/home_widget"
        private const val KEY_ALIAS = "samay_local_vault_key_v1"
        private const val KEYSTORE_PROVIDER = "AndroidKeyStore"
        private const val AES_MODE = "AES/GCM/NoPadding"
        private val TRUSTED_APK_HOSTS = setOf(
            "github.com",
            "objects.githubusercontent.com",
            "release-assets.githubusercontent.com",
            "github-releases.githubusercontent.com",
            "ynqykzhfetywtfekjgri.supabase.co"
        )
    }

    private var progressSink: EventChannel.EventSink? = null
    private var previewPlayer: MediaPlayer? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var pendingWidgetLaunchRoute: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        captureWidgetLaunchRoute(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        captureWidgetLaunchRoute(intent)
    }

    private fun captureWidgetLaunchRoute(launchIntent: Intent?) {
        val route = launchIntent?.getStringExtra(SamayHomeWidgetProvider.EXTRA_LAUNCH_ROUTE)
        if (!route.isNullOrBlank()) {
            pendingWidgetLaunchRoute = route
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, APK_PROGRESS_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    progressSink = events
                }

                override fun onCancel(arguments: Any?) {
                    progressSink = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, RELIABILITY_CHANNEL)
            .setMethodCallHandler { call, result ->
                handleReliabilityCall(call, result)
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, APK_UPDATER_CHANNEL)
            .setMethodCallHandler { call, result ->
                handleApkUpdaterCall(call, result)
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, HOME_WIDGET_CHANNEL)
            .setMethodCallHandler { call, result ->
                handleHomeWidgetCall(call, result)
            }
    }

    private fun handleHomeWidgetCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "updateWidgetSnapshot" -> {
                val json = call.argument<String>("snapshotJson") ?: "{}"
                SamayHomeWidgetProvider.saveSnapshotAndRefresh(applicationContext, json)
                result.success(true)
            }

            "consumeLaunchRoute" -> {
                val route = pendingWidgetLaunchRoute
                pendingWidgetLaunchRoute = null
                result.success(route)
            }

            "requestPinWidget" -> {
                val widgetType = (call.argument<String>("widgetType") ?: "summary").lowercase()
                val isTimetable = widgetType == "timetable"
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    try {
                        val manager = AppWidgetManager.getInstance(applicationContext)
                        if (manager != null && manager.isRequestPinAppWidgetSupported) {
                            val provider = if (isTimetable) {
                                ComponentName(applicationContext, SamayTimetableWidgetProvider::class.java)
                            } else {
                                ComponentName(applicationContext, SamayHomeWidgetProvider::class.java)
                            }
                            val callbackIntent = if (isTimetable) {
                                Intent(applicationContext, SamayTimetableWidgetProvider::class.java).apply {
                                    action = SamayTimetableWidgetProvider.ACTION_REFRESH_WIDGET
                                }
                            } else {
                                Intent(applicationContext, SamayHomeWidgetProvider::class.java).apply {
                                    action = SamayHomeWidgetProvider.ACTION_REFRESH_WIDGET
                                }
                            }
                            val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                            } else {
                                PendingIntent.FLAG_UPDATE_CURRENT
                            }
                            val successCallback = PendingIntent.getBroadcast(
                                applicationContext,
                                if (isTimetable) 9002 else 9001,
                                callbackIntent,
                                flags
                            )
                            val requested = manager.requestPinAppWidget(provider, null, successCallback)
                            result.success(if (requested) "pinned" else "unsupported")
                            return
                        }
                    } catch (_: Exception) {
                        result.success("error")
                        return
                    }
                }
                result.success("unsupported")
            }

            else -> result.notImplemented()
        }
    }

    private fun handleReliabilityCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getReliabilityStatus" -> {
                val nm = NotificationManagerCompat.from(this)
                val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
                val am = getSystemService(Context.ALARM_SERVICE) as? AlarmManager
                val ignoringBattery = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && pm != null) {
                    pm.isIgnoringBatteryOptimizations(packageName)
                } else {
                    true
                }
                val exactAllowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && am != null) {
                    am.canScheduleExactAlarms()
                } else {
                    true
                }
                val mfr = Build.MANUFACTURER.lowercase()
                val needsHint = mfr.contains("xiaomi") || mfr.contains("redmi") ||
                    mfr.contains("poco") || mfr.contains("oppo") ||
                    mfr.contains("realme") || mfr.contains("vivo") ||
                    mfr.contains("oneplus") || mfr.contains("huawei") ||
                    mfr.contains("honor")

                result.success(
                    mapOf(
                        "platform" to "android",
                        "androidApi" to Build.VERSION.SDK_INT,
                        "manufacturer" to Build.MANUFACTURER,
                        "brand" to Build.BRAND,
                        "notificationsAllowed" to nm.areNotificationsEnabled(),
                        "ignoringBatteryOptimizations" to ignoringBattery,
                        "exactAlarmsAllowed" to exactAllowed,
                        "needsAutoStartHint" to needsHint
                    )
                )
            }

            "requestExactAlarmPermission" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    try {
                        val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                            data = Uri.parse("package:$packageName")
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                        return
                    } catch (_: Exception) {}
                }
                result.success(false)
            }

            "openNotificationSettings" -> {
                try {
                    val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                        putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(intent)
                    result.success(true)
                } catch (_: Exception) {
                    result.success(false)
                }
            }

            "openAutoStartSettings" -> {
                result.success(launchOemAutoStartOrAppDetails())
            }

            "ensureCustomSoundChannel" -> {
                val channelId = call.argument<String>("channelId") ?: "deadline-alerts-custom"
                val channelName = call.argument<String>("channelName") ?: "Samay Custom Alerts"
                val soundUriStr = call.argument<String>("soundUri") ?: ""
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && soundUriStr.isNotBlank()) {
                    try {
                        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                        val attrs = AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build()
                        val soundUri = if (soundUriStr.startsWith("/")) {
                            Uri.fromFile(File(soundUriStr))
                        } else {
                            Uri.parse(soundUriStr)
                        }
                        val ch = NotificationChannel(
                            channelId,
                            channelName,
                            NotificationManager.IMPORTANCE_HIGH
                        ).apply {
                            setSound(soundUri, attrs)
                            enableVibration(true)
                        }
                        nm.createNotificationChannel(ch)
                        result.success(channelId)
                        return
                    } catch (_: Exception) {}
                }
                result.success(null)
            }

            "playNotificationSoundPreview" -> {
                val soundId = call.argument<String>("soundId") ?: "samay_chime"
                val customUri = call.argument<String>("customSoundUri")
                try {
                    previewPlayer?.release()
                    previewPlayer = null
                    val mp = MediaPlayer()
                    if (soundId == "custom" && !customUri.isNullOrBlank()) {
                        val uri = if (customUri.startsWith("/")) Uri.fromFile(File(customUri)) else Uri.parse(customUri)
                        mp.setDataSource(this, uri)
                    } else if (soundId == "default") {
                        val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                        mp.setDataSource(this, uri)
                    } else {
                        val resId = when (soundId) {
                            "samay_bell" -> R.raw.samay_bell
                            "samay_chime" -> R.raw.samay_chime
                            "samay_pulse" -> R.raw.samay_pulse
                            "samay_soft" -> R.raw.samay_soft
                            else -> 0
                        }
                        if (resId == 0) {
                            mp.release()
                            result.success(false)
                            return
                        }
                        val afd = resources.openRawResourceFd(resId)
                        mp.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                        afd.close()
                    }
                    mp.setOnCompletionListener { it.release() }
                    mp.prepare()
                    mp.start()
                    previewPlayer = mp
                    result.success(true)
                } catch (_: Exception) {
                    result.success(false)
                }
            }

            "encryptSecret" -> {
                val plaintext = call.argument<String>("plaintext") ?: ""
                try {
                    val key = getOrCreateAesKey()
                    val cipher = Cipher.getInstance(AES_MODE)
                    cipher.init(Cipher.ENCRYPT_MODE, key)
                    val iv = cipher.iv
                    val ciphertext = cipher.doFinal(plaintext.toByteArray(Charsets.UTF_8))
                    val combined = ByteArray(iv.size + ciphertext.size)
                    System.arraycopy(iv, 0, combined, 0, iv.size)
                    System.arraycopy(ciphertext, 0, combined, iv.size, ciphertext.size)
                    result.success("v1:" + Base64.encodeToString(combined, Base64.NO_WRAP))
                } catch (_: Exception) {
                    result.success(null)
                }
            }

            "decryptSecret" -> {
                val payload = call.argument<String>("payload") ?: ""
                if (!payload.startsWith("v1:")) {
                    result.success(null)
                    return
                }
                try {
                    val raw = Base64.decode(payload.substring(3), Base64.NO_WRAP)
                    if (raw.size <= 12) {
                        result.success(null)
                        return
                    }
                    val iv = raw.copyOfRange(0, 12)
                    val ciphertext = raw.copyOfRange(12, raw.size)
                    val key = getOrCreateAesKey()
                    val cipher = Cipher.getInstance(AES_MODE)
                    cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(128, iv))
                    val plainBytes = cipher.doFinal(ciphertext)
                    result.success(String(plainBytes, Charsets.UTF_8))
                } catch (_: Exception) {
                    result.success(null)
                }
            }

            else -> result.notImplemented()
        }
    }

    private fun getOrCreateAesKey(): SecretKey {
        val ks = KeyStore.getInstance(KEYSTORE_PROVIDER).apply { load(null) }
        val existing = ks.getKey(KEY_ALIAS, null) as? SecretKey
        if (existing != null) return existing
        val kg = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, KEYSTORE_PROVIDER)
        kg.init(
            KeyGenParameterSpec.Builder(
                KEY_ALIAS,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .build()
        )
        return kg.generateKey()
    }

    private fun launchOemAutoStartOrAppDetails(): Boolean {
        val intents = listOf(
            Intent().setComponent(ComponentName("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity")),
            Intent().setComponent(ComponentName("com.coloros.safecenter", "com.coloros.safecenter.permission.startup.StartupAppListActivity")),
            Intent().setComponent(ComponentName("com.oppo.safe", "com.oppo.safe.permission.startup.StartupAppListActivity")),
            Intent().setComponent(ComponentName("com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity")),
            Intent().setComponent(ComponentName("com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.BgStartUpManagerActivity")),
            Intent().setComponent(ComponentName("com.huawei.systemmanager", "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"))
        )
        for (intent in intents) {
            try {
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                if (packageManager.resolveActivity(intent, PackageManager.MATCH_DEFAULT_ONLY) != null) {
                    startActivity(intent)
                    return true
                }
            } catch (_: Exception) {}
        }
        return try {
            val details = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.parse("package:$packageName")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(details)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun handleApkUpdaterCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "canRequestPackageInstalls" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    result.success(packageManager.canRequestPackageInstalls())
                } else {
                    result.success(true)
                }
            }

            "openInstallUnknownAppsSettings" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    try {
                        val intent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES).apply {
                            data = Uri.parse("package:$packageName")
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                        return
                    } catch (_: Exception) {
                        try {
                            val fallback = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                data = Uri.parse("package:$packageName")
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(fallback)
                            result.success(true)
                            return
                        } catch (_: Exception) {}
                    }
                }
                result.success(false)
            }

            "shareCalendarIcs" -> {
                val fileName = (call.argument<String>("fileName") ?: "samay-deadlines.ics")
                    .replace(Regex("[^A-Za-z0-9._-]"), "_")
                val content = call.argument<String>("content") ?: ""
                try {
                    val dir = File(cacheDir, "calendar-exports").apply { mkdirs() }
                    val file = File(dir, fileName)
                    file.writeText(content, Charsets.UTF_8)
                    val uri = FileProvider.getUriForFile(this, "$packageName.apkupdate.provider", file)
                    val intent = Intent(Intent.ACTION_VIEW).apply {
                        setDataAndType(uri, "text/calendar")
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(Intent.createChooser(intent, "Add to Calendar"))
                    result.success(true)
                } catch (_: Exception) {
                    result.success(false)
                }
            }

            "openLocalFile" -> {
                val filePath = call.argument<String>("filePath") ?: ""
                val mimeType = call.argument<String>("mimeType") ?: "*/*"
                if (filePath.isBlank() || filePath.lowercase().endsWith(".apk")) {
                    result.success(false)
                    return
                }
                try {
                    val file = File(filePath).canonicalFile
                    val filesRoot = filesDir.canonicalPath
                    val cacheRoot = cacheDir.canonicalPath
                    if (!file.path.startsWith(filesRoot) && !file.path.startsWith(cacheRoot)) {
                        result.success(false)
                        return
                    }
                    val uri = FileProvider.getUriForFile(this, "$packageName.apkupdate.provider", file)
                    val intent = Intent(Intent.ACTION_VIEW).apply {
                        setDataAndType(uri, mimeType)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(intent)
                    result.success(true)
                } catch (_: Exception) {
                    result.success(false)
                }
            }

            "installApkFile" -> {
                val filePath = call.argument<String>("filePath") ?: ""
                val file = File(filePath)
                if (!file.exists()) {
                    result.error("NO_FILE", "APK file not found", null)
                    return
                }
                val resMap = verifyAndLaunchApkInstaller(file)
                result.success(resMap)
            }

            "downloadAndInstallApk" -> {
                val urlStr = call.argument<String>("url") ?: ""
                val fileName = (call.argument<String>("fileName") ?: "Samay-update.apk")
                    .replace(Regex("[^A-Za-z0-9._-]"), "_")
                thread {
                    var activeConn: HttpURLConnection? = null
                    try {
                        val destDir = File(cacheDir, "apk-updates").apply { mkdirs() }
                        val destFile = File(destDir, fileName)
                        val partFile = File(destDir, "$fileName.part")
                        var currentUrl = urlStr
                        var redirects = 0
                        lateinit var conn: HttpURLConnection
                        while (redirects < 6) {
                            val parsed = URL(currentUrl)
                            if (parsed.protocol != "https" || !TRUSTED_APK_HOSTS.contains(parsed.host.lowercase())) {
                                throw SecurityException("Untrusted APK host: ${parsed.host}")
                            }
                            conn = (parsed.openConnection() as HttpURLConnection).apply {
                                instanceFollowRedirects = false
                                connectTimeout = 20000
                                readTimeout = 60000
                                setRequestProperty("User-Agent", "Samay-Updater")
                                setRequestProperty("Accept", "application/octet-stream")
                            }
                            activeConn = conn
                            val code = conn.responseCode
                            if (code in 300..399) {
                                val loc = conn.getHeaderField("Location") ?: break
                                currentUrl = URL(parsed, loc).toString()
                                conn.disconnect()
                                redirects++
                            } else {
                                break
                            }
                        }
                        if (conn.responseCode !in 200..299) {
                            throw IllegalStateException("HTTP ${conn.responseCode}")
                        }
                        val total = conn.contentLengthLong
                        var received = 0L
                        var lastEmitTime = 0L
                        conn.inputStream.use { input ->
                            FileOutputStream(partFile).use { out ->
                                val buf = ByteArray(16384)
                                while (true) {
                                    val n = input.read(buf)
                                    if (n <= 0) break
                                    out.write(buf, 0, n)
                                    received += n
                                    val now = System.currentTimeMillis()
                                    if (total > 0 && (now - lastEmitTime >= 80 || received >= total)) {
                                        lastEmitTime = now
                                        val p = received.toDouble() / total.toDouble()
                                        mainHandler.post {
                                            progressSink?.success(mapOf("progress" to p))
                                        }
                                    }
                                }
                            }
                        }
                        if (destFile.exists()) destFile.delete()
                        if (!partFile.renameTo(destFile)) {
                            partFile.copyTo(destFile, overwrite = true)
                            partFile.delete()
                        }
                        val status = verifyAndLaunchApkInstaller(destFile)
                        mainHandler.post { result.success(status) }
                    } catch (e: Exception) {
                        mainHandler.post {
                            result.error("DOWNLOAD_ERR", e.message ?: "Download failed", null)
                        }
                    } finally {
                        try {
                            activeConn?.disconnect()
                        } catch (_: Exception) {}
                    }
                }
            }

            else -> result.notImplemented()
        }
    }

    private fun verifyAndLaunchApkInstaller(apkFile: File): Map<String, String> {
        if (!apkFile.exists() || apkFile.length() < 100_000L) {
            return mapOf("status" to "error", "error" to "Downloaded file is missing or incomplete.")
        }
        val header = ByteArray(2)
        FileInputStream(apkFile).use { it.read(header) }
        if (header[0] != 0x50.toByte() || header[1] != 0x4B.toByte()) {
            return mapOf("status" to "error", "error" to "Downloaded file is not a valid APK archive.")
        }

        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            @Suppress("DEPRECATION")
            PackageManager.GET_SIGNATURES
        }
        val archiveInfo = packageManager.getPackageArchiveInfo(apkFile.absolutePath, flags)
            ?: return mapOf("status" to "error", "error" to "Could not read APK package metadata.")
        if (archiveInfo.packageName != packageName) {
            return mapOf("status" to "error", "error" to "APK package mismatch (${archiveInfo.packageName}).")
        }
        val installedInfo = packageManager.getPackageInfo(packageName, flags)
        val installedCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            installedInfo.longVersionCode
        } else {
            @Suppress("DEPRECATION")
            installedInfo.versionCode.toLong()
        }
        val archiveCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            archiveInfo.longVersionCode
        } else {
            @Suppress("DEPRECATION")
            archiveInfo.versionCode.toLong()
        }
        if (archiveCode < installedCode) {
            return mapOf(
                "status" to "error",
                "error" to "Downloaded APK version ($archiveCode) is older than installed ($installedCode)."
            )
        }

        val installedSigs = signingCertDigests(installedInfo)
        val archiveSigs = signingCertDigests(archiveInfo)
        if (installedSigs.isEmpty() || archiveSigs != installedSigs) {
            return mapOf(
                "status" to "error",
                "error" to "Signature upgrade required: please uninstall your existing preview Samay build once, then tap Download APK in Browser to install the verified release build."
            )
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            !packageManager.canRequestPackageInstalls()
        ) {
            return mapOf(
                "status" to "permission_required",
                "filePath" to apkFile.absolutePath
            )
        }

        return try {
            val uri = FileProvider.getUriForFile(this, "$packageName.apkupdate.provider", apkFile)
            val installIntent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(installIntent)
            mapOf(
                "status" to "installer_launched",
                "filePath" to apkFile.absolutePath
            )
        } catch (e: Exception) {
            mapOf(
                "status" to "error",
                "filePath" to apkFile.absolutePath,
                "error" to (e.message ?: "Could not launch Android package installer.")
            )
        }
    }

    private fun signingCertDigests(info: android.content.pm.PackageInfo): Set<String> {
        val sigs = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.signingInfo?.apkContentsSigners ?: emptyArray()
        } else {
            @Suppress("DEPRECATION")
            info.signatures ?: emptyArray()
        }
        val md = MessageDigest.getInstance("SHA-256")
        return sigs.map { sig ->
            md.digest(sig.toByteArray()).joinToString("") { "%02x".format(it) }
        }.toSet()
    }
}
