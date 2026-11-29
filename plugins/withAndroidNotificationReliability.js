const fs = require('fs');
const path = require('path');
const {
  AndroidConfig,
  withAndroidManifest,
  withAndroidStyles,
  withAppBuildGradle,
  withDangerousMod,
  withMainApplication,
  withProjectBuildGradle,
} = require('expo/config-plugins');

const REQUIRED_ANDROID_PERMISSIONS = [
  'android.permission.ACCESS_NETWORK_STATE',
  'android.permission.POST_NOTIFICATIONS',
  'android.permission.RECEIVE_BOOT_COMPLETED',
  'android.permission.VIBRATE',
  'android.permission.SCHEDULE_EXACT_ALARM',
  'android.permission.USE_EXACT_ALARM',
  'android.permission.REQUEST_INSTALL_PACKAGES',
];

const OEM_POWER_PACKAGES = [];

function buildModuleKotlin(packageName) {
  return "package " + packageName + "\n" + "\nimport android.app.ActivityManager\nimport android.app.AlarmManager\nimport android.app.NotificationChannel\nimport android.app.NotificationManager\nimport android.content.ComponentName\nimport android.content.Context\nimport android.content.Intent\nimport android.content.pm.PackageManager\nimport android.media.AudioAttributes\nimport android.media.MediaPlayer\nimport android.media.RingtoneManager\nimport android.net.Uri\nimport android.os.Build\nimport android.os.PowerManager\nimport android.provider.Settings\nimport android.security.keystore.KeyGenParameterSpec\nimport android.security.keystore.KeyPermanentlyInvalidatedException\nimport android.security.keystore.KeyProperties\nimport android.util.Base64\nimport androidx.core.content.FileProvider\nimport com.facebook.react.bridge.Arguments\nimport com.facebook.react.bridge.Promise\nimport com.facebook.react.bridge.ReactApplicationContext\nimport com.facebook.react.bridge.ReactContextBaseJavaModule\nimport com.facebook.react.bridge.ReactMethod\nimport java.io.File\nimport java.security.InvalidKeyException\nimport java.security.KeyStore\nimport javax.crypto.AEADBadTagException\nimport javax.crypto.Cipher\nimport javax.crypto.KeyGenerator\nimport javax.crypto.SecretKey\nimport javax.crypto.spec.GCMParameterSpec\n\nclass DeviceReliabilityModule(\n  private val reactContext: ReactApplicationContext\n) : ReactContextBaseJavaModule(reactContext) {\n\n  companion object {\n    private const val KEYSTORE_PROVIDER = \"AndroidKeyStore\"\n    private const val VAULT_KEY_ALIAS = \"samay_local_vault_key_v1\"\n    private const val VAULT_FORMAT_PREFIX = \"v1:\"\n    private const val AES_GCM_TRANSFORMATION = \"AES/GCM/NoPadding\"\n    private const val GCM_IV_LENGTH_BYTES = 12\n    private const val GCM_TAG_LENGTH_BITS = 128\n    private const val GCM_TAG_LENGTH_BYTES = GCM_TAG_LENGTH_BITS / 8\n    private val vaultKeyLock = Any()\n  }\n\n  override fun getName(): String = \"DeviceReliability\"\n\n  private fun autoStartIntents(): List<Intent> = listOf(\n    Intent().setComponent(ComponentName(\"com.miui.securitycenter\", \"com.miui.permcenter.autostart.AutoStartManagementActivity\")),\n    Intent().setComponent(ComponentName(\"com.miui.securitycenter\", \"com.miui.powercenter.PowerSettings\")),\n    Intent().setComponent(ComponentName(\"com.oplus.safecenter\", \"com.oplus.safecenter.permission.startup.StartupAppListActivity\")),\n    Intent().setComponent(ComponentName(\"com.oplus.safecenter\", \"com.oplus.safecenter.startupapp.StartupAppListActivity\")),\n    Intent().setComponent(ComponentName(\"com.coloros.safecenter\", \"com.coloros.safecenter.permission.startup.StartupAppListActivity\")),\n    Intent().setComponent(ComponentName(\"com.coloros.safecenter\", \"com.coloros.safecenter.startupapp.StartupAppListActivity\")),\n    Intent().setComponent(ComponentName(\"com.iqoo.secure\", \"com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity\")),\n    Intent().setComponent(ComponentName(\"com.iqoo.secure\", \"com.iqoo.secure.ui.phoneoptimize.BgStartUpManager\")),\n    Intent().setComponent(ComponentName(\"com.vivo.permissionmanager\", \"com.vivo.permissionmanager.activity.BgStartUpManagerActivity\")),\n    Intent().setComponent(ComponentName(\"com.oneplus.security\", \"com.oneplus.security.chainlaunch.view.ChainLaunchAppListActivity\")),\n    Intent().setComponent(ComponentName(\"com.huawei.systemmanager\", \"com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity\")),\n    Intent().setComponent(ComponentName(\"com.huawei.systemmanager\", \"com.huawei.systemmanager.optimize.process.ProtectActivity\")),\n    Intent().setComponent(ComponentName(\"com.samsung.android.lool\", \"com.samsung.android.sm.ui.battery.BatteryActivity\")),\n    Intent().setComponent(ComponentName(\"com.samsung.android.sm\", \"com.samsung.android.sm.ui.battery.BatteryActivity\")),\n    Intent().setComponent(ComponentName(\"com.asus.mobilemanager\", \"com.asus.mobilemanager.entry.FunctionActivity\")),\n    Intent().setComponent(ComponentName(\"com.letv.android.letvsafe\", \"com.letv.android.letvsafe.AutobootManageActivity\")),\n    Intent().setComponent(ComponentName(\"com.meizu.safe\", \"com.meizu.safe.permission.SmartBGActivity\"))\n  )\n\n  private fun resolveFirstLaunchable(intents: List<Intent>): Intent? {\n    val pm = reactContext.packageManager\n    for (intent in intents) {\n      if (pm.resolveActivity(intent, PackageManager.MATCH_DEFAULT_ONLY) != null) {\n        return intent\n      }\n    }\n    return null\n  }\n\n  private fun openAppDetailsFallback(): Boolean {\n    return try {\n      val fallback = Intent(\n        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,\n        Uri.parse(\"package:\" + reactContext.packageName)\n      ).apply {\n        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)\n      }\n      reactContext.startActivity(fallback)\n      true\n    } catch (_: Exception) {\n      false\n    }\n  }\n\n  private fun launchIntentSafely(intent: Intent): Boolean {\n    return try {\n      intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)\n      if (reactContext.packageManager.resolveActivity(intent, PackageManager.MATCH_DEFAULT_ONLY) != null) {\n        reactContext.startActivity(intent)\n        true\n      } else {\n        false\n      }\n    } catch (_: Exception) {\n      false\n    }\n  }\n\n  @ReactMethod\n  fun getReliabilityStatus(promise: Promise) {\n    try {\n      val packageName = reactContext.packageName\n      val pm = reactContext.getSystemService(Context.POWER_SERVICE) as? PowerManager\n      val ignoringBatteryOptimizations = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && pm != null) {\n        pm.isIgnoringBatteryOptimizations(packageName)\n      } else {\n        true\n      }\n\n      val am = reactContext.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager\n      val backgroundRestricted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P && am != null) {\n        am.isBackgroundRestricted\n      } else {\n        false\n      }\n\n      val alarmManager = reactContext.getSystemService(Context.ALARM_SERVICE) as? AlarmManager\n      val canScheduleExactAlarms = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && alarmManager != null) {\n        alarmManager.canScheduleExactAlarms()\n      } else {\n        true\n      }\n\n      val hasOemAutoStartScreen = resolveFirstLaunchable(autoStartIntents()) != null\n\n      val map = Arguments.createMap().apply {\n        putString(\"manufacturer\", Build.MANUFACTURER ?: \"Android\")\n        putInt(\"sdkInt\", Build.VERSION.SDK_INT)\n        putBoolean(\"ignoringBatteryOptimizations\", ignoringBatteryOptimizations)\n        putBoolean(\"backgroundRestricted\", backgroundRestricted)\n        putBoolean(\"canScheduleExactAlarms\", canScheduleExactAlarms)\n        putBoolean(\"hasOemAutoStartScreen\", hasOemAutoStartScreen)\n      }\n      promise.resolve(map)\n    } catch (e: Exception) {\n      promise.reject(\"E_RELIABILITY_STATUS\", e.message, e)\n    }\n  }\n\n  @ReactMethod\n  fun requestIgnoreBatteryOptimizations(promise: Promise) {\n    // Battery optimization exemption intentionally removed to preserve device battery life.\n    promise.resolve(false)\n  }\n\n  @ReactMethod\n  fun requestExactAlarmPermission(promise: Promise) {\n    try {\n      if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {\n        val alarmManager = reactContext.getSystemService(Context.ALARM_SERVICE) as? AlarmManager\n        if (alarmManager?.canScheduleExactAlarms() == true) {\n          promise.resolve(true)\n          return\n        }\n        val intent = Intent(\n          Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,\n          Uri.parse(\"package:\" + reactContext.packageName)\n        )\n        if (launchIntentSafely(intent)) {\n          promise.resolve(true)\n          return\n        }\n      } else {\n        promise.resolve(true)\n        return\n      }\n\n      promise.resolve(openAppDetailsFallback())\n    } catch (e: Exception) {\n      promise.reject(\"E_REQUEST_EXACT_ALARM\", e.message, e)\n    }\n  }\n\n  @ReactMethod\n  fun openAutoStartSettings(promise: Promise) {\n    try {\n      val candidate = resolveFirstLaunchable(autoStartIntents())\n      if (candidate != null && launchIntentSafely(candidate)) {\n        promise.resolve(true)\n        return\n      }\n      promise.resolve(openAppDetailsFallback())\n    } catch (e: Exception) {\n      promise.reject(\"E_OPEN_AUTOSTART\", e.message, e)\n    }\n  }\n\n  private fun resolveAudioUri(soundUriOrPath: String): Uri? {\n    val trimmed = soundUriOrPath.trim()\n    if (trimmed.isBlank()) return null\n    if (trimmed.startsWith(\"content://\") || trimmed.startsWith(\"android.resource://\")) {\n      return Uri.parse(trimmed)\n    }\n    val rawPath = if (trimmed.startsWith(\"file://\")) {\n      Uri.parse(trimmed).path ?: trimmed.removePrefix(\"file://\")\n    } else {\n      trimmed\n    }\n    val target = File(rawPath)\n    if (!target.exists()) return null\n    return try {\n      val authority = reactContext.packageName + \".apkupdate.provider\"\n      val contentUri = FileProvider.getUriForFile(reactContext, authority, target)\n      listOf(\"com.android.systemui\", \"android\").forEach { pkg ->\n        try {\n          reactContext.grantUriPermission(\n            pkg,\n            contentUri,\n            Intent.FLAG_GRANT_READ_URI_PERMISSION\n          )\n        } catch (_: Exception) {\n        }\n      }\n      contentUri\n    } catch (_: Exception) {\n      Uri.fromFile(target)\n    }\n  }\n\n  @ReactMethod\n  fun ensureCustomSoundChannel(\n    channelId: String,\n    channelName: String,\n    fileUriOrPath: String,\n    promise: Promise\n  ) {\n    try {\n      if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {\n        promise.resolve(true)\n        return\n      }\n      val nm = reactContext.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager\n      if (nm == null) {\n        promise.resolve(false)\n        return\n      }\n      val soundUri = resolveAudioUri(fileUriOrPath)\n        ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)\n      val channel = NotificationChannel(\n        channelId,\n        channelName,\n        NotificationManager.IMPORTANCE_HIGH\n      ).apply {\n        enableVibration(true)\n        vibrationPattern = longArrayOf(0, 250, 200, 250)\n        setShowBadge(true)\n        setSound(\n          soundUri,\n          AudioAttributes.Builder()\n            .setUsage(AudioAttributes.USAGE_NOTIFICATION)\n            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)\n            .build()\n        )\n      }\n      nm.createNotificationChannel(channel)\n      promise.resolve(true)\n    } catch (_: Exception) {\n      promise.resolve(false)\n    }\n  }\n\n  @ReactMethod\n  fun playNotificationSoundPreview(soundKey: String, promise: Promise) {\n    try {\n      val raw = soundKey.trim()\n      val key = raw.lowercase()\n      if (key == \"silent\") {\n        promise.resolve(true)\n        return\n      }\n      val player = if (key == \"default\" || key.isBlank()) {\n        val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)\n        if (uri != null) {\n          MediaPlayer().apply {\n            setAudioAttributes(\n              AudioAttributes.Builder()\n                .setUsage(AudioAttributes.USAGE_NOTIFICATION)\n                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)\n                .build()\n            )\n            setDataSource(reactContext, uri)\n            prepare()\n          }\n        } else null\n      } else if (\n        key.startsWith(\"file://\") ||\n        key.startsWith(\"content://\") ||\n        raw.startsWith(\"/\")\n      ) {\n        val uri = if (key.startsWith(\"file://\") || key.startsWith(\"content://\")) {\n          Uri.parse(raw)\n        } else {\n          Uri.fromFile(File(raw))\n        }\n        MediaPlayer().apply {\n          setAudioAttributes(\n            AudioAttributes.Builder()\n              .setUsage(AudioAttributes.USAGE_NOTIFICATION)\n              .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)\n              .build()\n          )\n          setDataSource(reactContext, uri)\n          prepare()\n        }\n      } else {\n        val resId = reactContext.resources.getIdentifier(key, \"raw\", reactContext.packageName)\n        if (resId != 0) MediaPlayer.create(reactContext, resId) else null\n      }\n      if (player != null) {\n        player.setOnCompletionListener { mp ->\n          try {\n            mp.release()\n          } catch (_: Exception) {\n          }\n        }\n        player.start()\n      }\n      promise.resolve(true)\n    } catch (_: Exception) {\n      promise.resolve(false)\n    }\n  }\n\n  private fun deleteVaultKeyEntry() {\n    synchronized(vaultKeyLock) {\n      try {\n        val keyStore = KeyStore.getInstance(KEYSTORE_PROVIDER).apply { load(null) }\n        keyStore.deleteEntry(VAULT_KEY_ALIAS)\n      } catch (_: Exception) {\n      }\n    }\n  }\n\n  private fun getOrCreateVaultKey(): SecretKey {\n    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {\n      throw UnsupportedOperationException(\n        \"Android KeyStore AES-GCM requires Android 6.0 (API 23) or higher.\"\n      )\n    }\n    synchronized(vaultKeyLock) {\n      val keyStore = KeyStore.getInstance(KEYSTORE_PROVIDER).apply { load(null) }\n      try {\n        val existingKey = keyStore.getKey(VAULT_KEY_ALIAS, null)\n        if (existingKey is SecretKey) {\n          return existingKey\n        }\n      } catch (_: Exception) {\n        try {\n          keyStore.deleteEntry(VAULT_KEY_ALIAS)\n        } catch (_: Exception) {\n        }\n      }\n      val keyGenerator = KeyGenerator.getInstance(\n        KeyProperties.KEY_ALGORITHM_AES,\n        KEYSTORE_PROVIDER\n      )\n      val spec = KeyGenParameterSpec.Builder(\n        VAULT_KEY_ALIAS,\n        KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT\n      )\n        .setBlockModes(KeyProperties.BLOCK_MODE_GCM)\n        .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)\n        .setKeySize(256)\n        .build()\n      keyGenerator.init(spec)\n      return keyGenerator.generateKey()\n    }\n  }\n\n  @ReactMethod\n  fun encryptSecret(plainText: String, promise: Promise) {\n    try {\n      var secretKey = getOrCreateVaultKey()\n      val cipher = Cipher.getInstance(AES_GCM_TRANSFORMATION)\n      try {\n        cipher.init(Cipher.ENCRYPT_MODE, secretKey)\n      } catch (_: KeyPermanentlyInvalidatedException) {\n        deleteVaultKeyEntry()\n        secretKey = getOrCreateVaultKey()\n        cipher.init(Cipher.ENCRYPT_MODE, secretKey)\n      } catch (_: InvalidKeyException) {\n        deleteVaultKeyEntry()\n        secretKey = getOrCreateVaultKey()\n        cipher.init(Cipher.ENCRYPT_MODE, secretKey)\n      }\n      val iv = cipher.iv\n      if (iv == null || iv.size != GCM_IV_LENGTH_BYTES) {\n        promise.reject(\"E_ENCRYPT_SECRET\", \"Unexpected AES-GCM IV length from Android KeyStore.\")\n        return\n      }\n      val plainBytes = plainText.toByteArray(Charsets.UTF_8)\n      val cipherBytes = cipher.doFinal(plainBytes)\n      val combined = ByteArray(GCM_IV_LENGTH_BYTES + cipherBytes.size)\n      System.arraycopy(iv, 0, combined, 0, GCM_IV_LENGTH_BYTES)\n      System.arraycopy(cipherBytes, 0, combined, GCM_IV_LENGTH_BYTES, cipherBytes.size)\n      val encoded = Base64.encodeToString(combined, Base64.NO_WRAP)\n      promise.resolve(VAULT_FORMAT_PREFIX + encoded)\n    } catch (e: Exception) {\n      promise.reject(\"E_ENCRYPT_SECRET\", e.message ?: \"Failed to encrypt secret.\", e)\n    }\n  }\n\n  @ReactMethod\n  fun decryptSecret(cipherText: String, promise: Promise) {\n    try {\n      if (!cipherText.startsWith(VAULT_FORMAT_PREFIX)) {\n        promise.reject(\"E_INVALID_CIPHERTEXT\", \"Unsupported or invalid encrypted secret format.\")\n        return\n      }\n      val encoded = cipherText.removePrefix(VAULT_FORMAT_PREFIX)\n      if (encoded.isEmpty()) {\n        promise.reject(\"E_INVALID_CIPHERTEXT\", \"Encrypted secret payload is empty.\")\n        return\n      }\n      val combined = try {\n        Base64.decode(encoded, Base64.NO_WRAP)\n      } catch (e: IllegalArgumentException) {\n        promise.reject(\"E_INVALID_CIPHERTEXT\", \"Encrypted secret payload is not valid Base64.\", e)\n        return\n      }\n      if (combined.size < GCM_IV_LENGTH_BYTES + GCM_TAG_LENGTH_BYTES) {\n        promise.reject(\"E_INVALID_CIPHERTEXT\", \"Encrypted secret payload is truncated.\")\n        return\n      }\n      val iv = combined.copyOfRange(0, GCM_IV_LENGTH_BYTES)\n      val secretKey = getOrCreateVaultKey()\n      val cipher = Cipher.getInstance(AES_GCM_TRANSFORMATION)\n      val gcmSpec = GCMParameterSpec(GCM_TAG_LENGTH_BITS, iv)\n      try {\n        cipher.init(Cipher.DECRYPT_MODE, secretKey, gcmSpec)\n      } catch (e: KeyPermanentlyInvalidatedException) {\n        deleteVaultKeyEntry()\n        promise.reject(\"E_KEY_INVALIDATED\", \"Encrypted vault key was permanently invalidated.\", e)\n        return\n      } catch (e: InvalidKeyException) {\n        deleteVaultKeyEntry()\n        promise.reject(\"E_KEY_INVALIDATED\", \"Encrypted vault key is invalid.\", e)\n        return\n      }\n      val plainBytes = cipher.doFinal(\n        combined,\n        GCM_IV_LENGTH_BYTES,\n        combined.size - GCM_IV_LENGTH_BYTES\n      )\n      promise.resolve(String(plainBytes, Charsets.UTF_8))\n    } catch (e: AEADBadTagException) {\n      promise.reject(\"E_DECRYPT_TAMPERED\", \"Encrypted secret integrity verification failed.\", e)\n    } catch (e: Exception) {\n      promise.reject(\"E_DECRYPT_SECRET\", e.message ?: \"Failed to decrypt secret.\", e)\n    }\n  }\n}\n";
}

function buildApkUpdaterModuleKotlin(packageName) {
  return "package " + packageName + "\n" + "\nimport android.content.Intent\nimport android.content.pm.PackageInfo\nimport android.content.pm.PackageManager\nimport android.content.pm.Signature\nimport android.net.Uri\nimport android.os.Build\nimport android.provider.Settings\nimport androidx.core.content.FileProvider\nimport com.facebook.react.bridge.Arguments\nimport com.facebook.react.bridge.Promise\nimport com.facebook.react.bridge.ReactApplicationContext\nimport com.facebook.react.bridge.ReactContextBaseJavaModule\nimport com.facebook.react.bridge.ReactMethod\nimport com.facebook.react.modules.core.DeviceEventManagerModule\nimport java.io.File\nimport java.io.FileInputStream\nimport java.io.FileOutputStream\nimport java.net.HttpURLConnection\nimport java.net.URL\nimport java.security.MessageDigest\nimport javax.net.ssl.HttpsURLConnection\n\nclass ApkUpdaterModule(\n  private val reactContext: ReactApplicationContext\n) : ReactContextBaseJavaModule(reactContext) {\n\n  companion object {\n    private val TRUSTED_APK_HOSTS = setOf(\n      \"github.com\",\n      \"objects.githubusercontent.com\",\n      \"release-assets.githubusercontent.com\",\n      \"github-releases.githubusercontent.com\",\n      \"ynqykzhfetywtfekjgri.supabase.co\"\n    )\n  }\n\n  override fun getName(): String = \"ApkUpdater\"\n\n  @ReactMethod\n  fun addListener(eventName: String) {\n    // Required for RN NativeEventEmitter\n  }\n\n  @ReactMethod\n  fun removeListeners(count: Int) {\n    // Required for RN NativeEventEmitter\n  }\n\n  private fun canInstallPackages(): Boolean {\n    return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {\n      reactContext.packageManager.canRequestPackageInstalls()\n    } else {\n      true\n    }\n  }\n\n  private fun openUnknownAppsSettings(): Boolean {\n    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {\n      try {\n        val intent = Intent(\n          Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,\n          Uri.parse(\"package:\" + reactContext.packageName)\n        ).apply {\n          addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)\n        }\n        if (reactContext.packageManager.resolveActivity(intent, 0) != null) {\n          reactContext.startActivity(intent)\n          return true\n        }\n      } catch (_: Exception) {\n        // fallback below\n      }\n    }\n    return try {\n      val fallback = Intent(\n        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,\n        Uri.parse(\"package:\" + reactContext.packageName)\n      ).apply {\n        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)\n      }\n      reactContext.startActivity(fallback)\n      true\n    } catch (_: Exception) {\n      false\n    }\n  }\n\n  private fun emitProgress(progress: Double, bytesRead: Long, totalBytes: Long) {\n    try {\n      if (!reactContext.hasActiveReactInstance()) return\n      val payload = Arguments.createMap().apply {\n        putDouble(\"progress\", progress)\n        putDouble(\"bytesRead\", bytesRead.toDouble())\n        putDouble(\"totalBytes\", totalBytes.toDouble())\n      }\n      reactContext\n        .getJSModule(DeviceEventManagerModule.RCTDeviceEventEmitter::class.java)\n        .emit(\"ApkDownloadProgress\", payload)\n    } catch (_: Exception) {\n      // ignore event emission errors during lifecycle transitions\n    }\n  }\n\n  private fun isTrustedApkHost(host: String?, path: String?): Boolean {\n    val normalized = host?.trim()?.lowercase()?.trimEnd('.') ?: return false\n    if (normalized.isEmpty() || normalized !in TRUSTED_APK_HOSTS) return false\n    if (normalized == \"github.com\") {\n      val cleanPath = path?.trim()?.lowercase() ?: \"\"\n      val hasDotSegment = cleanPath.split(\"/\").any { it == \"..\" || it == \".\" }\n      return !hasDotSegment && (cleanPath.startsWith(\"/awtpx/samay/\") || cleanPath == \"/awtpx/samay\")\n    }\n    return true\n  }\n\n  private fun validateTrustedHttpsUrl(rawUrl: String): URL {\n    val parsed = try {\n      URL(rawUrl.trim())\n    } catch (e: Exception) {\n      throw IllegalArgumentException(\"Invalid APK download URL.\", e)\n    }\n    if (!parsed.protocol.equals(\"https\", ignoreCase = true)) {\n      throw SecurityException(\"APK downloads require HTTPS.\")\n    }\n    if (!parsed.userInfo.isNullOrEmpty()) {\n      throw SecurityException(\"APK download URL must not contain credentials.\")\n    }\n    if (parsed.port != -1 && parsed.port != 443) {\n      throw SecurityException(\"APK download URL uses an unsupported port.\")\n    }\n    if (!isTrustedApkHost(parsed.host, parsed.path)) {\n      throw SecurityException(\"Untrusted APK download host: ${parsed.host}\")\n    }\n    return parsed\n  }\n\n  private fun isValidApkArchive(file: File): Boolean {\n    if (!file.exists() || !file.isFile || file.length() < 100_000L) return false\n    return try {\n      FileInputStream(file).use { fis ->\n        val header = ByteArray(2)\n        val read = fis.read(header)\n        read == 2 && header[0] == 0x50.toByte() && header[1] == 0x4B.toByte()\n      }\n    } catch (_: Exception) {\n      false\n    }\n  }\n\n  @Suppress(\"DEPRECATION\")\n  private fun extractSigningCertSha256Digests(packageInfo: PackageInfo): Set<String> {\n    val signers: Array<out Signature>? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {\n      val signingInfo = packageInfo.signingInfo ?: return emptySet()\n      if (signingInfo.hasMultipleSigners()) {\n        signingInfo.apkContentsSigners\n      } else {\n        signingInfo.signingCertificateHistory ?: signingInfo.apkContentsSigners\n      }\n    } else {\n      packageInfo.signatures\n    }\n    if (signers.isNullOrEmpty()) return emptySet()\n\n    val md = MessageDigest.getInstance(\"SHA-256\")\n    val digests = HashSet<String>(signers.size)\n    for (sig in signers) {\n      val certBytes = sig.toByteArray()\n      val hash = md.digest(certBytes)\n      digests.add(hash.joinToString(\"\") { \"%02x\".format(it) })\n      md.reset()\n    }\n    return digests\n  }\n\n  @Suppress(\"DEPRECATION\")\n  private fun verifyApkSignatureAndPackage(apkFile: File): Boolean {\n    return try {\n      val pm = reactContext.packageManager\n      val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {\n        PackageManager.GET_SIGNING_CERTIFICATES\n      } else {\n        PackageManager.GET_SIGNATURES\n      }\n      val installedInfo = pm.getPackageInfo(reactContext.packageName, flags)\n      val archiveInfo = pm.getPackageArchiveInfo(apkFile.absolutePath, flags) ?: return false\n\n      val archivePackage = archiveInfo.packageName\n      if (archivePackage.isNullOrBlank() || archivePackage != reactContext.packageName) {\n        return false\n      }\n\n      val installedVer = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) installedInfo.longVersionCode else installedInfo.versionCode.toLong()\n      val archiveVer = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) archiveInfo.longVersionCode else archiveInfo.versionCode.toLong()\n      if (archiveVer < installedVer) {\n        return false\n      }\n\n      val installedDigests = extractSigningCertSha256Digests(installedInfo)\n      val archiveDigests = extractSigningCertSha256Digests(archiveInfo)\n      installedDigests.isNotEmpty() &&\n        archiveDigests.isNotEmpty() &&\n        installedDigests == archiveDigests\n    } catch (_: Exception) {\n      false\n    }\n  }\n\n  private fun launchPackageInstaller(apkFile: File) {\n    val authority = reactContext.packageName + \".apkupdate.provider\"\n    val contentUri = FileProvider.getUriForFile(reactContext, authority, apkFile)\n    val installIntent = Intent(Intent.ACTION_VIEW).apply {\n      setDataAndType(contentUri, \"application/vnd.android.package-archive\")\n      addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)\n      addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)\n    }\n    reactContext.startActivity(installIntent)\n  }\n\n  @ReactMethod\n  fun canRequestPackageInstalls(promise: Promise) {\n    try {\n      promise.resolve(canInstallPackages())\n    } catch (e: Exception) {\n      promise.reject(\"E_CAN_INSTALL\", e.message, e)\n    }\n  }\n\n  @ReactMethod\n  fun openInstallUnknownAppsSettings(promise: Promise) {\n    promise.resolve(openUnknownAppsSettings())\n  }\n\n  @ReactMethod\n  fun openLocalFile(fileUriOrPath: String, mimeType: String, promise: Promise) {\n    try {\n      val rawPath = if (fileUriOrPath.startsWith(\"file://\")) {\n        Uri.parse(fileUriOrPath).path ?: fileUriOrPath.removePrefix(\"file://\")\n      } else {\n        fileUriOrPath\n      }\n      val target = File(rawPath).canonicalFile\n      val filesRoot = reactContext.filesDir.canonicalPath + File.separator\n      val cacheRoot = reactContext.cacheDir.canonicalPath + File.separator\n      if (!target.path.startsWith(filesRoot) && !target.path.startsWith(cacheRoot)) {\n        promise.reject(\"E_INVALID_PATH\", \"Access to file outside app storage is not permitted.\")\n        return\n      }\n      if (!target.exists() || !target.isFile) {\n        promise.reject(\"E_FILE_NOT_FOUND\", \"Offline cached file does not exist.\")\n        return\n      }\n      val authority = reactContext.packageName + \".apkupdate.provider\"\n      val contentUri = FileProvider.getUriForFile(reactContext, authority, target)\n      val safeMime = mimeType.trim().ifBlank { \"*/*\" }\n      val normalizedMime = safeMime.substringBefore(\";\").trim().lowercase()\n      if (target.name.endsWith(\".apk\", ignoreCase = true) || normalizedMime == \"application/vnd.android.package-archive\") {\n        promise.reject(\"E_BLOCKED_APK\", \"Package installers must run through the verified updater.\")\n        return\n      }\n\n      val viewIntent = Intent(Intent.ACTION_VIEW).apply {\n        setDataAndType(contentUri, safeMime)\n        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)\n        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)\n      }\n\n      if (reactContext.packageManager.resolveActivity(viewIntent, 0) != null) {\n        reactContext.startActivity(viewIntent)\n        promise.resolve(true)\n        return\n      }\n\n      val genericIntent = Intent(Intent.ACTION_VIEW).apply {\n        setDataAndType(contentUri, \"*/*\")\n        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)\n        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)\n      }\n      val chooser = Intent.createChooser(genericIntent, \"Open File\").apply {\n        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)\n      }\n      reactContext.startActivity(chooser)\n      promise.resolve(true)\n    } catch (e: Exception) {\n      promise.reject(\"E_OPEN_LOCAL_FILE\", e.message ?: \"Unable to open cached file.\", e)\n    }\n  }\n\n  @ReactMethod\n  fun shareCalendarIcs(fileName: String, content: String, promise: Promise) {\n    try {\n      val safeName = fileName.replace(Regex(\"[^a-zA-Z0-9._-]\"), \"_\").ifBlank { \"samay-deadlines.ics\" }\n      val cacheSubDir = File(reactContext.cacheDir, \"calendar-exports\").apply { mkdirs() }\n      val outFile = File(cacheSubDir, safeName)\n      outFile.writeText(content, Charsets.UTF_8)\n\n      val authority = reactContext.packageName + \".apkupdate.provider\"\n      val contentUri = FileProvider.getUriForFile(reactContext, authority, outFile)\n\n      val viewIntent = Intent(Intent.ACTION_VIEW).apply {\n        setDataAndType(contentUri, \"text/calendar\")\n        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)\n        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)\n      }\n\n      if (reactContext.packageManager.resolveActivity(viewIntent, 0) != null) {\n        reactContext.startActivity(viewIntent)\n        promise.resolve(true)\n        return\n      }\n\n      val sendIntent = Intent(Intent.ACTION_SEND).apply {\n        type = \"text/calendar\"\n        putExtra(Intent.EXTRA_STREAM, contentUri)\n        putExtra(Intent.EXTRA_SUBJECT, \"Samay Academic Deadlines\")\n        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)\n      }\n      val chooser = Intent.createChooser(sendIntent, \"Export Deadlines (.ics)\").apply {\n        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)\n      }\n      reactContext.startActivity(chooser)\n      promise.resolve(true)\n    } catch (e: Exception) {\n      promise.reject(\"E_SHARE_ICS\", e.message ?: \"Failed to export calendar file.\", e)\n    }\n  }\n\n  @ReactMethod\n  fun installApkFile(filePath: String, promise: Promise) {\n    try {\n      val updatesDir = File(reactContext.cacheDir, \"apk-updates\").canonicalFile\n      val target = File(filePath).canonicalFile\n      if (!target.path.startsWith(updatesDir.path + File.separator) || !isValidApkArchive(target)) {\n        promise.reject(\"E_INVALID_APK\", \"Downloaded APK file is missing or corrupted.\")\n        return\n      }\n      if (!verifyApkSignatureAndPackage(target)) {\n        target.delete()\n        promise.reject(\"E_APK_SIGNATURE\", \"APK signature verification failed.\")\n        return\n      }\n      if (!canInstallPackages()) {\n        openUnknownAppsSettings()\n        val result = Arguments.createMap().apply {\n          putString(\"status\", \"permission_required\")\n          putString(\"filePath\", target.absolutePath)\n        }\n        promise.resolve(result)\n        return\n      }\n      launchPackageInstaller(target)\n      val result = Arguments.createMap().apply {\n        putString(\"status\", \"installer_launched\")\n        putString(\"filePath\", target.absolutePath)\n      }\n      promise.resolve(result)\n    } catch (e: Exception) {\n      promise.reject(\"E_INSTALL_APK\", e.message ?: \"Failed to launch Android APK installer.\", e)\n    }\n  }\n\n  @ReactMethod\n  fun downloadAndInstallApk(urlString: String, fileName: String, promise: Promise) {\n    val trimmedUrl = urlString.trim()\n    try {\n      validateTrustedHttpsUrl(trimmedUrl)\n    } catch (e: Exception) {\n      promise.reject(\"E_INVALID_URL\", e.message ?: \"Invalid APK download URL.\", e)\n      return\n    }\n\n    Thread {\n      var connection: HttpURLConnection? = null\n      try {\n        val updatesDir = File(reactContext.cacheDir, \"apk-updates\")\n        if (!updatesDir.exists()) {\n          updatesDir.mkdirs()\n        }\n        val safeName = fileName.replace(Regex(\"[^a-zA-Z0-9._-]\"), \"_\").ifBlank { \"Samay-update.apk\" }\n        val finalName = if (safeName.endsWith(\".apk\", ignoreCase = true)) safeName else \"$safeName.apk\"\n        val tempFile = File(updatesDir, \"$finalName.tmp\")\n        val destFile = File(updatesDir, finalName)\n\n        updatesDir.listFiles()?.forEach { oldFile ->\n          if (oldFile.name != finalName) {\n            try {\n              oldFile.delete()\n            } catch (_: Exception) {\n            }\n          }\n        }\n\n        if (isValidApkArchive(destFile)) {\n          if (!verifyApkSignatureAndPackage(destFile)) {\n            destFile.delete()\n            promise.reject(\"E_APK_SIGNATURE\", \"APK signature verification failed.\")\n            return@Thread\n          }\n          val cachedSize = destFile.length()\n          emitProgress(1.0, cachedSize, cachedSize)\n          if (!canInstallPackages()) {\n            openUnknownAppsSettings()\n            val result = Arguments.createMap().apply {\n              putString(\"status\", \"permission_required\")\n              putString(\"filePath\", destFile.absolutePath)\n            }\n            promise.resolve(result)\n            return@Thread\n          }\n          launchPackageInstaller(destFile)\n          val result = Arguments.createMap().apply {\n            putString(\"status\", \"installer_launched\")\n            putString(\"filePath\", destFile.absolutePath)\n          }\n          promise.resolve(result)\n          return@Thread\n        }\n\n        var currentUrl = trimmedUrl\n        if (currentUrl.endsWith(\"/releases/latest\")) {\n          // Resolve /releases/latest redirect to direct Samay.apk release asset\n          val probeParsed = validateTrustedHttpsUrl(currentUrl)\n          val probeConn = (probeParsed.openConnection() as HttpsURLConnection).apply {\n            instanceFollowRedirects = false\n            connectTimeout = 15_000\n            readTimeout = 15_000\n            requestMethod = \"GET\"\n            setRequestProperty(\"User-Agent\", \"Samay-Android-Updater\")\n          }\n          val probeCode: Int\n          val probeLoc: String?\n          try {\n            probeCode = probeConn.responseCode\n            probeLoc = probeConn.getHeaderField(\"Location\")\n          } finally {\n            probeConn.disconnect()\n          }\n          if (probeCode in 300..399 && !probeLoc.isNullOrBlank() && probeLoc.contains(\"/releases/tag/\")) {\n            val resolvedProbe = URL(probeParsed, probeLoc).toString()\n            val candidateUrl = resolvedProbe.replace(\"/releases/tag/\", \"/releases/download/\").trimEnd('/') + \"/Samay.apk\"\n            validateTrustedHttpsUrl(candidateUrl)\n            currentUrl = candidateUrl\n          }\n        }\n        var redirects = 0\n        while (redirects < 6) {\n          connection?.disconnect()\n          connection = null\n          val parsedCurrent = validateTrustedHttpsUrl(currentUrl)\n          val conn = (parsedCurrent.openConnection() as HttpsURLConnection).apply {\n            instanceFollowRedirects = false\n            connectTimeout = 15_000\n            readTimeout = 60_000\n            requestMethod = \"GET\"\n            setRequestProperty(\"User-Agent\", \"Samay-Android-Updater\")\n          }\n          connection = conn\n          val code = conn.responseCode\n          if (code in 300..399) {\n            val location = conn.getHeaderField(\"Location\")\n            conn.disconnect()\n            connection = null\n            if (location.isNullOrBlank()) {\n              throw Exception(\"Redirect response missing Location header.\")\n            }\n            val nextUrl = URL(parsedCurrent, location).toString()\n            validateTrustedHttpsUrl(nextUrl)\n            currentUrl = nextUrl\n            redirects += 1\n            continue\n          }\n          break\n        }\n\n        val activeConn = connection ?: throw Exception(\"Too many redirects while downloading APK.\")\n        val statusCode = activeConn.responseCode\n        if (statusCode !in 200..299) {\n          throw Exception(\"Download failed with HTTP status $statusCode.\")\n        }\n\n        val totalBytes = activeConn.contentLengthLong\n        var bytesRead = 0L\n        var lastEmitBytes = 0L\n\n        emitProgress(0.02, 0L, totalBytes)\n\n        activeConn.inputStream.use { input ->\n          FileOutputStream(tempFile).use { output ->\n            val buffer = ByteArray(32 * 1024)\n            while (true) {\n              val read = input.read(buffer)\n              if (read == -1) break\n              output.write(buffer, 0, read)\n              bytesRead += read\n              if (bytesRead - lastEmitBytes >= 64 * 1024) {\n                lastEmitBytes = bytesRead\n                val pct = if (totalBytes > 0L) {\n                  (bytesRead.toDouble() / totalBytes.toDouble()).coerceIn(0.02, 0.99)\n                } else {\n                  0.5\n                }\n                emitProgress(pct, bytesRead, totalBytes)\n              }\n            }\n            output.flush()\n          }\n        }\n\n        if (!isValidApkArchive(tempFile)) {\n          tempFile.delete()\n          throw Exception(\"Downloaded file is not a valid Android APK package.\")\n        }\n\n        if (!verifyApkSignatureAndPackage(tempFile)) {\n          tempFile.delete()\n          if (destFile.exists()) {\n            destFile.delete()\n          }\n          promise.reject(\"E_APK_SIGNATURE\", \"APK signature verification failed.\")\n          return@Thread\n        }\n\n        if (destFile.exists()) {\n          destFile.delete()\n        }\n        if (!tempFile.renameTo(destFile)) {\n          tempFile.copyTo(destFile, overwrite = true)\n          tempFile.delete()\n        }\n\n        emitProgress(1.0, bytesRead, totalBytes.coerceAtLeast(bytesRead))\n\n        if (!canInstallPackages()) {\n          openUnknownAppsSettings()\n          val result = Arguments.createMap().apply {\n            putString(\"status\", \"permission_required\")\n            putString(\"filePath\", destFile.absolutePath)\n          }\n          promise.resolve(result)\n          return@Thread\n        }\n\n        launchPackageInstaller(destFile)\n        val result = Arguments.createMap().apply {\n          putString(\"status\", \"installer_launched\")\n          putString(\"filePath\", destFile.absolutePath)\n        }\n        promise.resolve(result)\n      } catch (e: Exception) {\n        promise.reject(\"E_DOWNLOAD_APK\", e.message ?: \"Failed to download APK update.\", e)\n      } finally {\n        connection?.disconnect()\n      }\n    }.start()\n  }\n}\n";
}

function buildPackageKotlin(packageName) {
  return `package ${packageName}

import com.facebook.react.ReactPackage
import com.facebook.react.bridge.NativeModule
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.uimanager.ViewManager

class DeviceReliabilityPackage : ReactPackage {
  override fun createNativeModules(reactContext: ReactApplicationContext): List<NativeModule> =
    listOf(DeviceReliabilityModule(reactContext), ApkUpdaterModule(reactContext))

  override fun createViewManagers(reactContext: ReactApplicationContext): List<ViewManager<*, *>> =
    emptyList()
}
`;
}

function withAndroidNotificationReliability(config) {
  config = withAndroidManifest(config, (cfg) => {
    const manifest = cfg.modResults;
    if (!manifest.manifest['uses-permission']) {
      manifest.manifest['uses-permission'] = [];
    }

    const existing = new Set(
      manifest.manifest['uses-permission']
        .map((entry) => entry?.$?.['android:name'])
        .filter(Boolean)
    );

    for (const perm of REQUIRED_ANDROID_PERMISSIONS) {
      if (!existing.has(perm)) {
        manifest.manifest['uses-permission'].push({
          $: { 'android:name': perm },
        });
        existing.add(perm);
      }
    }

    if (!manifest.manifest.queries) {
      manifest.manifest.queries = [{}];
    }
    if (!Array.isArray(manifest.manifest.queries[0].package)) {
      manifest.manifest.queries[0].package = [];
    }
    const existingQueries = new Set(
      manifest.manifest.queries[0].package
        .map((entry) => entry?.$?.['android:name'])
        .filter(Boolean)
    );
      for (const pkg of OEM_POWER_PACKAGES) {
        if (!existingQueries.has(pkg)) {
          manifest.manifest.queries[0].package.push({
            $: { 'android:name': pkg },
          });
          existingQueries.add(pkg);
        }
      }

      const appNode = manifest.manifest.application?.[0];
      if (appNode) {
        appNode.$ = appNode.$ || {};
        appNode.$["android:allowBackup"] = "false";
        if (!Array.isArray(appNode.provider)) {
          appNode.provider = [];
        }
        const authority = '${applicationId}.apkupdate.provider';
        const hasApkProvider = appNode.provider.some(
          (p) => p?.$?.['android:authorities'] === authority
        );
        if (!hasApkProvider) {
          appNode.provider.push({
            $: {
              'android:name': 'androidx.core.content.FileProvider',
              'android:authorities': authority,
              'android:exported': 'false',
              'android:grantUriPermissions': 'true',
            },
            'meta-data': [
              {
                $: {
                  'android:name': 'android.support.FILE_PROVIDER_PATHS',
                  'android:resource': '@xml/apk_update_paths',
                },
              },
            ],
          });
        }
      }

      return cfg;
  });

  // Disable OEM Force Dark (MIUI / ColorOS / OneUI) so Light and Liquid Black themes render consistently
  config = withAndroidStyles(config, (cfg) => {
    cfg.modResults = AndroidConfig.Styles.assignStylesValue(cfg.modResults, {
      add: true,
      parent: AndroidConfig.Styles.getAppThemeGroup(),
      name: 'android:forceDarkAllowed',
      value: 'false',
    });
    return cfg;
  });

  config = withDangerousMod(config, [
    'android',
    async (cfg) => {
      const packageName = cfg.android?.package || 'fastanchor.samay';
      const packageDir = path.join(
        cfg.modRequest.platformProjectRoot,
        'app',
        'src',
        'main',
        'java',
        ...packageName.split('.')
      );
      fs.mkdirSync(packageDir, { recursive: true });
      fs.writeFileSync(
        path.join(packageDir, 'DeviceReliabilityModule.kt'),
        buildModuleKotlin(packageName),
        'utf8'
      );
      fs.writeFileSync(
        path.join(packageDir, 'ApkUpdaterModule.kt'),
        buildApkUpdaterModuleKotlin(packageName),
        'utf8'
      );
      fs.writeFileSync(
        path.join(packageDir, 'DeviceReliabilityPackage.kt'),
        buildPackageKotlin(packageName),
        'utf8'
      );

      const xmlDir = path.join(
        cfg.modRequest.platformProjectRoot,
        'app',
        'src',
        'main',
        'res',
        'xml'
      );
      fs.mkdirSync(xmlDir, { recursive: true });
      fs.writeFileSync(
        path.join(xmlDir, 'apk_update_paths.xml'),
        `<?xml version="1.0" encoding="utf-8"?>\n<paths>\n  <cache-path name="apk_updates" path="apk-updates/" />\n  <cache-path name="calendar_exports" path="calendar-exports/" />\n  <files-path name="offline_assets" path="samay-assets/" />\n  <files-path name="custom_sounds" path="samay-sounds/" />\n</paths>\n`,
        'utf8'
      );

      const soundsSrcDir = path.join(cfg.modRequest.projectRoot, 'assets', 'sounds');
      const rawDestDir = path.join(
        cfg.modRequest.platformProjectRoot,
        'app',
        'src',
        'main',
        'res',
        'raw'
      );
      if (fs.existsSync(soundsSrcDir)) {
        fs.mkdirSync(rawDestDir, { recursive: true });
        for (const f of fs.readdirSync(soundsSrcDir)) {
          if (/\.(wav|ogg|mp3)$/i.test(f)) {
            fs.copyFileSync(path.join(soundsSrcDir, f), path.join(rawDestDir, f));
          }
        }
      }

      const proguardPath = path.join(
        cfg.modRequest.platformProjectRoot,
        'app',
        'proguard-rules.pro'
      );
      if (fs.existsSync(proguardPath)) {
        const current = fs.readFileSync(proguardPath, 'utf8');
        const keepRule = `-keep class ${packageName}.DeviceReliability** { *; }`;
        const keepApkRule = `-keep class ${packageName}.ApkUpdater** { *; }`;
        let next = current;
        if (!next.includes(keepRule)) {
          next = `${next.trimEnd()}\n\n# AcademicHub native reliability bridge\n${keepRule}\n`;
        }
        if (!next.includes(keepApkRule)) {
          next = `${next.trimEnd()}\n${keepApkRule}\n`;
        }
        if (next !== current) {
          fs.writeFileSync(proguardPath, next, 'utf8');
        }
      }
      return cfg;
    },
  ]);

  config = withMainApplication(config, (cfg) => {
    let contents = cfg.modResults.contents;
    if (!contents.includes('DeviceReliabilityPackage()')) {
      contents = contents.replace(
        /PackageList\(this\)\.packages\.apply\s*\{/,
        `PackageList(this).packages.apply {\n          add(DeviceReliabilityPackage())`
      );
      cfg.modResults.contents = contents;
    }
    return cfg;
  });

  config = withProjectBuildGradle(config, (cfg) => {
    const marker = 'shortCxxBase';
    if (!cfg.modResults.contents.includes(marker)) {
      const snippet = `if (org.gradle.internal.os.OperatingSystem.current().isWindows()) {
  def sysDrive = System.getenv("SystemDrive") ?: "C:"
  def shortCxxBase = new File("\${sysDrive}/Temp/cx")
  shortCxxBase.mkdirs()
  subprojects { proj ->
    proj.afterEvaluate {
      def androidExt = proj.extensions.findByName("android")
      if (androidExt != null && androidExt.hasProperty("externalNativeBuild")) {
        def cmakeExt = androidExt.externalNativeBuild?.cmake
        if (cmakeExt != null && cmakeExt.path != null) {
          cmakeExt.buildStagingDirectory = new File(shortCxxBase, proj.name)
        }
      }
    }
  }
}

`;
      if (cfg.modResults.contents.includes('apply plugin: "expo-root-project"')) {
        cfg.modResults.contents = cfg.modResults.contents.replace(
          'apply plugin: "expo-root-project"',
          `${snippet}apply plugin: "expo-root-project"`
        );
      } else {
        cfg.modResults.contents = `${cfg.modResults.contents.trimEnd()}\n\n${snippet}`;
      }
    }
    return cfg;
  });

  config = withAppBuildGradle(config, (cfg) => {
    if (!cfg.modResults.contents.includes('appCxxDir')) {
      const appSnippet = `    if (org.gradle.internal.os.OperatingSystem.current().isWindows()) {
        def sysDrive = System.getenv("SystemDrive") ?: "C:"
        def appCxxDir = new File("\${sysDrive}/Temp/cx/app")
        appCxxDir.mkdirs()
        def sdkDir = System.getenv("ANDROID_HOME") ?: System.getenv("ANDROID_SDK_ROOT") ?: "\${System.getProperty('user.home')}\\\\AppData\\\\Local\\\\Android\\\\Sdk"
        def hasCmake331 = new File("\${sdkDir}/cmake/3.31.6").exists()
        externalNativeBuild {
            cmake {
                buildStagingDirectory = appCxxDir
                if (hasCmake331) {
                    version = "3.31.6"
                }
            }
        }
    }`;
      cfg.modResults.contents = cfg.modResults.contents.replace(
        /(buildConfigField\s+"String",\s+"REACT_NATIVE_RELEASE_LEVEL"[^\n]*\n\s*\})/,
        `$1\n${appSnippet}`
      );
    }
    return cfg;
  });

  return config;
}

module.exports = withAndroidNotificationReliability;
