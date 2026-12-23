# Samay — Full Repository, Environment & Signing Audit (`docs/SAMAY_OVERVIEW.md`)

> Generated from read-only inspection on **2026-12-23** on a fresh **Arch Linux** environment. No application source files, Gradle configs, Supabase migrations, Firebase configs, or workflows were modified. All values come directly from repo files, git history, or tool output; unverified items are marked `[UNVERIFIED]`.

---

## 1. Git & Project History

- **Workspace:** `/home/maxpain/Documents/Projects/samay`
- **Remote (`origin`):** `https://github.com/awtpx/samay.git` (fetch & push)
- **Branch:** `main` (tracking `origin/main`)
- **HEAD:** `bfec1c8` — `Add AI_HANDOFF.md for codebase concept, recent changes, and OS migration`
- **Latest release tag:** `v1.0.22` (`f64df99`)
- **All tags:** `v0.9.0`, `v1.0.0`, `v1.0.11`, `v1.0.12`, `v1.0.13`, `v1.0.14`, `v1.0.15`, `v1.0.16`, `v1.0.17`, `v1.0.18`, `v1.0.19`, `v1.0.20`, `v1.0.21`, `v1.0.22`
- **History / Migration note:**
  - `v0.9.0` (`180b4a1`) → `a121197`: Legacy Expo / React Native app (contained `.github/workflows/build-android-apk.yml`, `.github/workflows/publish-ota-patch.yml`, `app.json`, `package.json`, `Dockerfile`).
  - `v1.0.11` (`277cb78`): Replaced codebase with Flutter app (`fastanchor.samay`), removing Expo configs, `Dockerfile`, and `.github/workflows/`.
  - `v1.0.20` (`09a8ba4`): Play Protect hardening, R8 minification/shrinking, `android/key.properties` release signing (V1/V2/V3), Avatar Engine v2, Mon–Sat Timetable.
  - `v1.0.21` (`9f428d1`): Multi-college rooms (`university`, `department`, `section`), dynamic timetable timings (`1..16` periods, configurable `working_days`).
  - `v1.0.22` (`f64df99`): `classTeacher` on rooms, timing guards, live slot progression fixes, scrubbed college-specific defaults.
  - **Historical rebrand note:** No occurrence of `academincsapp` was found in current files or git history (`git log --all -S "academincsapp"` returned empty). However, local `SharedPreferences` keys still carry the legacy `academics-hub:*` prefix, and `supabase/upgrade_v26_avatars_and_dms.sql` references `maxpain@academicshub.com` for initial admin bootstrap.
- **Uncommitted working tree changes (WIP — left untouched):**
  - *Modified (11 files):* `AI_HANDOFF.md`, `android/app/src/main/AndroidManifest.xml`, `android/app/src/main/kotlin/fastanchor/samay/MainActivity.kt`, `android/app/src/main/kotlin/fastanchor/samay/SamayHomeWidgetProvider.kt`, `android/app/src/main/res/values/strings.xml`, `lib/data/services/home_widget_service.dart`, `lib/main.dart`, `lib/ui/core/state/app_controller.dart`, `lib/ui/features/tabs/profile_screen.dart`, `lib/ui/features/timetable/timetable_screen.dart`, `test/widget_test.dart`.
  - *Untracked (6 files — new Timetable Home-Screen Widget):* `android/app/src/main/kotlin/fastanchor/samay/SamayTimetableWidgetProvider.kt`, `android/app/src/main/res/drawable/widget_progress_bar.xml`, `android/app/src/main/res/drawable/widget_tile_active_bg.xml`, `android/app/src/main/res/layout/samay_timetable_widget.xml`, `android/app/src/main/res/xml/samay_timetable_widget_info.xml`, `android/app/src/main/res/xml-v31/samay_timetable_widget_info.xml`.
- **`.gitignore`:** Root ignores `.dart_tool/`, `/build/`, `app.*.symbols`, `app.*.map.json`, `/android/app/{debug,profile,release}`, `/videoback.mp4`. `android/.gitignore` ignores `local.properties`, `key.properties`, `**/*.keystore`, `**/*.jks`, `gradlew`, `gradlew.bat`, `gradle-wrapper.jar`, `/.gradle`, `.cxx/`.

---

## 2. Versions & Dependencies

- **Package:** `samay` (`publish_to: 'none'`)
- **Version:** `1.0.22+241`
  - `pubspec.yaml:19` — `version: 1.0.22+241`
  - `lib/utils/app_version.dart:3-4` — `fallbackAppVersion = '1.0.22'`, `fallbackBuildCode = 241`
  - `android/app/build.gradle.kts:32-33` — `versionCode = flutter.versionCode`, `versionName = flutter.versionName`
  - No other hardcoded `1.0.22` / `241` strings found in `lib/`, `android/`, `web/`, or `supabase/`.
- **Dart SDK constraint:** `^3.14.0`
- **Core dependencies (`pubspec.yaml`):**
  - State & routing: `provider: ^6.1.5+1`, `go_router: ^18.1.5`
  - Backend & networking: `supabase_flutter: ^2.18.3`, `http: ^1.6.0`, `connectivity_plus: ^7.3.2`
  - Firebase / notifications: `firebase_core: ^5.2.0`, `firebase_messaging: ^17.1.0`, `flutter_local_notifications: ^23.0.4`, `timezone: ^0.11.2`, `audioplayers: ^6.8.1`
  - WebView & platform utilities: `webview_flutter: ^4.14.1`, `shared_preferences: ^2.5.6`, `file_picker: ^13.4.1`, `path_provider: ^2.1.6`, `path: ^1.9.1`, `url_launcher: ^6.3.3`, `share_plus: ^13.3.1`, `package_info_plus: ^10.2.2`, `video_player: ^2.14.1`, `web: ^1.1.2`, `intl: ^0.20.3`
  - UI & icons: `material_ui: ^1.1.0` *(CAUTION: do not run blind `dart fix --apply`)*, `lucide_icons_flutter: ^4.0.5`, `cupertino_icons: ^1.0.8`
  - Dev: `flutter_test`, `flutter_lints: ^6.0.0`
- **Assets:** `assets/images/` (note leftover unused Expo/React image assets remain), `assets/sounds/` (`samay_bell.wav`, `samay_chime.wav`, `samay_pulse.wav`, `samay_soft.wav`), `assets/videos/videoback.mp4`, fonts `DMSans` (400/500/600/700) & `JetBrainsMono` (400/600/700).

---

## 3. App Architecture (`lib/`)

- **Bootstrap (`lib/main.dart`):** Sets `PlatformDispatcher.instance.onError` to suppress transient network errors (`isNetworkError`); calls `SupabaseClientService.initialize()`; initializes Firebase & binds `samayFirebaseBackgroundHandler` on Android; constructs `AppController` with all services and calls `unawaited(controller.initialize())`; mounts `SamayApp` (`MaterialApp.router` with global overlay `Stack`: `CreateActionSheet`, `DocumentPreviewModal`, `PatchUpdateModal`, `AdminBroadcastModal`, `ReliabilityPermissionModal`, `StatusPopupModal`, `ToastBanner`, `BootSplashWindow`). On web, constrains width (`430` normal, `1140` on `/admin`).
- **Routing (`lib/app/router.dart`):** `createSamayRouter(AppController)` with `refreshListenable: app`. Redirect priority: mandatory update (`/app-update` when `!kIsWeb`) → unauthenticated (`/login`, `/register`) → signed-in home (`/`). Routes: `/`, `/login`, `/register`, `/admin`, `/attendance`, `/timetable`, `/room-chat`, `/messages`, `/dm/:peerId`, `/theme-customizer`, `/avatar-editor`, `/app-update`.
- **Auth & multi-room isolation:** `SupabaseClientService` uses `AuthFlowType.pkce` on Android and `implicit` on Web, configured via `String.fromEnvironment('SUPABASE_URL')` / `SUPABASE_PUBLISHABLE_KEY` with built-in defaults pointing to `https://ynqykzhfetywtfekjgri.supabase.co`. Registration validates secret room codes via `verify_room_code` RPC and registers via `register_with_room_code`. Roles: `student`, `cr_faculty`, `admin`.
- **Offline-first caching (`SharedPreferences`, legacy `academics-hub:*` keys):**
  - `cache_service.dart`: UI snapshot cache, active user id, auth vault (encrypted on Android via `DeviceReliabilityService` AES-256-GCM Android KeyStore), dismissed patch/popups, reliability snooze, pending deadline completions queue.
  - `attendance_cache_service.dart`: Attendance snapshot, target %, encrypted CUE credentials (`enc:` prefix).
  - `offline_asset_service.dart` (+ `_io.dart`/`_stub.dart`): Offline file downloads/preview.
- **CUE Attendance integration (`lib/utils/cue_extractor_script.dart`, `lib/ui/features/attendance/`):**
  - Targets `https://cue.christuniversity.in` and `https://cue.christuniversity.in/main/attendence` (typo is upstream portal URL).
  - Injects JS observer bridging via `window.SamayCueBridge.postMessage` (retains legacy `window.ReactNativeWebView` fallback at line 30).
  - Fragile selectors: CSS/ARIA table & card heuristics (`[role="table"]`, `[role="row"]`, `[role="button"]`, `aria-label` regexes matching `classes attended` / `of X hours attended`, `SEMESTER ...`, `Overall Attendance ...`).
  - Explicitly detects Cloudflare/Turnstile/reCAPTCHA/hCaptcha challenges and emits `cloudflare_check` status visibly rather than attempting bypass.
- **In-app APK updater (`lib/data/services/apk_updater_service.dart`, `academic_service.dart`, `MainActivity.kt`):**
  - Checks `https://api.github.com/repos/awtpx/samay/releases/latest` (ignores drafts/prereleases, prefers `Samay.apk` asset).
  - Enforces HTTPS + port 443 + `TRUSTED_APK_HOSTS` (`github.com` restricted to `/awtpx/samay/` in Dart, `objects.githubusercontent.com`, `release-assets.githubusercontent.com`, `github-releases.githubusercontent.com`, `ynqykzhfetywtfekjgri.supabase.co`).
  - Native `verifyAndLaunchApkInstaller` checks ZIP magic (`0x50 0x4B`), matching `packageName`, `archiveCode >= installedCode`, **exact SHA-256 signing certificate equality**, and `canRequestPackageInstalls()`. Launches installer via `FileProvider` (`${applicationId}.apkupdate.provider`).
  - No JS-only OTA updater exists in the Flutter codebase (legacy Expo workflow removed in `277cb78`).
- **Notifications (`lib/data/services/notification_service.dart`):** Local scheduled reminders (`flutter_local_notifications`, max 40, custom `.wav` sounds) + FCM foreground/background (`samayFirebaseBackgroundHandler`) with route parsing (`/dm/:senderId`, `/messages`, `/room-chat`, `/app-update`, `/`) and 3-minute dedup window (`_dedupWindowMs = 180000`).
- **Other utils:** `ics_export*.dart` (calendar export), `attendance_logic.dart`, `time_utils.dart`, `picked_file_reader.dart`.

---

## 4. Android Native Layer (`android/`)

- **Build toolchain:** Gradle wrapper `9.5.0`, AGP `9.3.1`, Kotlin `2.4.20`, Google Services plugin `4.4.4`, Java 17 target, `compileSdk = 37`, `minSdk = 24`, `targetSdk = flutter.targetSdkVersion`, `multiDexEnabled = true`, `coreLibraryDesugaring` (`desugar_jdk_libs:2.1.5`).
- **ABIs & packaging:** `abiFilters += listOf("armeabi-v7a", "arm64-v8a")`, `useLegacyPackaging = false`, excludes `x86`/`x86_64`.
- **R8 / ProGuard (`proguard-rules.pro` & `res/raw/keep.xml`):** Enabled in `release` (`isMinifyEnabled = true`, `isShrinkResources = true`). Keeps `fastanchor.samay.**`, Flutter embedding, `com.dexterous.**`, Firebase, Gson, and `@raw/samay_*`, `@xml/*`, `@layout/*`, `@drawable/widget_*`, `@mipmap/*`.
- **`gradle.properties`:** `android.useAndroidX=true`, `android.newDsl=false`, `android.builtInKotlin=false`, `-Xmx8G`.
- **`AndroidManifest.xml`:**
  - Permissions: `INTERNET`, `ACCESS_NETWORK_STATE`, `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, `VIBRATE`, `SCHEDULE_EXACT_ALARM`, `REQUEST_INSTALL_PACKAGES`.
  - Security: `allowBackup="false"`, `usesCleartextTraffic="false"`, `networkSecurityConfig="@xml/network_security_config"` (system CAs only, no cleartext).
  - `FileProvider`: `${applicationId}.apkupdate.provider` serving `apk-updates/`, `calendar-exports/`, `samay-assets/`, `samay-sounds/` (`res/xml/apk_update_paths.xml`).
  - Default FCM channel: `deadline-alerts-chime`.
  - Receivers: `SamayHomeWidgetProvider` (`Samay Summary`) & `SamayTimetableWidgetProvider` (`Samay Timetable`, untracked WIP) handling `APPWIDGET_UPDATE`, `BOOT_COMPLETED`, `MY_PACKAGE_REPLACED`, `TIME_SET`, `TIMEZONE_CHANGED`.
- **Kotlin sources (`android/app/src/main/kotlin/fastanchor/samay/`):**
  - `MainActivity.kt` — Channels: `fastanchor.samay/device_reliability` (permissions, sound preview/channels, Android KeyStore `AES/GCM/NoPadding` vault `samay_local_vault_key_v1`, OEM auto-start intents), `fastanchor.samay/apk_updater`, `fastanchor.samay/apk_download_progress`, `fastanchor.samay/home_widget` (`updateWidgetSnapshot`, `consumeLaunchRoute`, `requestPinWidget`).
  - `SamayHomeWidgetProvider.kt` — Summary widget (`samay_home_widget_prefs`, `snapshot_json`).
  - `SamayTimetableWidgetProvider.kt` *(untracked WIP)* — Live timetable widget (reads same prefs snapshot).

---

## 5. Backend & Database (`supabase/`)

- **SQL upgrade scripts present (in order; base schema not stored in repo):**
  1. `upgrade_v26_avatars_and_dms.sql` — `default_avatar_config(uuid)`, `profiles.avatar_config` + size check (`<= 4096`), updated `handle_new_user()` (references `maxpain@academicshub.com` for initial admin), updated `get_room_members(uuid)`, `dm_conversations` & `dm_messages` tables + strict RLS + Realtime + `sync_dm_conversation_on_message` trigger + `get_or_create_dm_conversation(uuid)` & `mark_dm_conversation_read(uuid)` RPCs.
  2. `upgrade_v27_avatar_v2_seeds.sql` — Richer `v: 2` starter configs in `default_avatar_config(uuid)`.
  3. `upgrade_v28_timetable.sql` — `room_timetables` & `room_timetable_slots` tables + RLS + Realtime. *(Note: initially had legacy defaults `["E1","E2"]` and `'2026-27 (EVEN SEM)'`, fixed in v30.)*
  4. `upgrade_v29_production_rooms_and_timetables.sql` — Adds `university`, `department`, `section` to `class_rooms`; updates `verify_room_code(text)`; adds `working_days` to `room_timetables`; widens `start_period` (`1..16`) and `period_span` (`1..8`).
  5. `upgrade_v30_room_class_teacher.sql` — Adds `class_teacher` to `class_rooms`; updates `verify_room_code(text)`; resets `room_timetables` defaults to `["B1","B2"]` and `''`. **Confirm applied in Supabase SQL Editor (`[UNVERIFIED]`).**
- **Tables queried by Flutter client (`lib/data/services/`):** `app_popups`, `app_updates`, `assets`, `class_rooms`, `deadline_completions`, `deadlines`, `device_push_tokens`, `dm_conversations`, `dm_messages`, `member_presence`, `profiles`, `room_messages`, `room_subjects`, `room_timetables`, `room_timetable_slots`.
- **RPCs called by Flutter client:** `verify_room_code`, `register_with_room_code`, `get_room_members`, `touch_member_presence`, `admin_update_user_details`, `admin_delete_user`, `get_or_create_dm_conversation`, `mark_dm_conversation_read`.
- **Storage bucket:** `academic-assets`.
- **Edge Functions (`supabase/functions/`):**
  - `bright-responder/index.ts` (invoked first by client) and `sync-push-dispatch/index.ts` (fallback; **files differ**, review before modifying). Client also has a fallback slug `rapid-action` (not present locally in `supabase/functions/`).
  - Secret env var *names* referenced: `FIREBASE_SERVICE_ACCOUNT_JSON`, `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `PUSH_WEBHOOK_SECRET`.

---

## 6. Web & Deployment Configs

- `web/index.html` & `web/manifest.json`: Valid Flutter Web shell (`title: Samay`, `display: standalone`, dark `#000000` background/theme color, 192/512/maskable icons present).
- **No `Dockerfile` or `vercel.json` currently in repo** (removed when replacing Expo app at `v1.0.11`). Web builds use `flutter build web --release`.

---

## 7. Arch Linux Environment Check (Read-Only)

| Tool / SDK | Status | Path / Version |
| :--- | :--- | :--- |
| `flutter` | **MISSING** | Not on `PATH` and not found in `~/flutter`, `/opt/flutter`, `~/.local/share/flutter` |
| `dart` | Installed | `/usr/bin/dart` — `3.14.1 (stable)` |
| `java` / `keytool` | Installed | `/usr/bin/java`, `/usr/bin/keytool` — OpenJDK `21.0.13.1` |
| `adb` | Installed | `/usr/bin/adb` |
| `git` | Installed | `/usr/bin/git` — `2.56.1` |
| `gh` (GitHub CLI) | **MISSING** | Not installed |
| Android SDK | Installed (not exported) | `~/Android/Sdk` (`platforms/android-36`, `build-tools/36.0.0`, `cmdline-tools`, `emulator`, `platform-tools`, `system-images`). `ANDROID_HOME` & `ANDROID_SDK_ROOT` are **unset**. Note `build.gradle.kts` requests `compileSdk = 37`, so `platforms;android-37` & `build-tools` update will be needed when building. |
| `apksigner` / `aapt2` | Installed (not on `PATH`) | `~/Android/Sdk/build-tools/36.0.0/{apksigner,aapt2}` |
| `~/.pub-cache` | Missing | Not initialized yet |
| `flutter doctor/analyze/test` | **Cannot run yet** | Blocked until Flutter SDK is installed and added to `PATH` |

---

## 8. Signing Certificate & Update-Continuity Audit (BLOCKER)

| Check | Status | Details |
| :--- | :--- | :--- |
| `applicationId` / `namespace` | OK | `fastanchor.samay` (`android/app/build.gradle.kts:18,29`) |
| `google-services.json` | Partial | `project_id: samay-78a44`, `project_number: 520607284217`, `package_name: fastanchor.samay`, `oauth_client` count: **`0`** (no SHA-1 hash bound) |
| Gradle release signing config | OK (strict) | Reads `android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`), enables V1/V2/V3 signing, throws `GradleException` if missing. *(Legacy `v1.0.11`–`v1.0.19` used debug signing; `v1.0.20+` switched to release signing.)* |
| `android/key.properties` | **MISSING (BLOCKER)** | Not on disk; properly gitignored (`android/.gitignore`) |
| Samay `.jks` / `.keystore` | **MISSING (BLOCKER)** | Not found on disk. *(Unrelated `~/.ryoku-signing/ryoku-release.jks` belongs to `com.zevkef.ryoku` — do NOT use.)* |
| GitHub Actions CI workflows | **None in repo** | `.github/workflows/` was deleted in `277cb78`. Historical Expo workflows only referenced `secrets.GITHUB_TOKEN` and `secrets.SUPABASE_SERVICE_ROLE_KEY` (no keystore secrets stored in CI). |
| Previous released `Samay.apk` | **`[UNVERIFIED]`** | Not present locally (`~/Downloads/app-release.apk` is `com.zevkef.ryoku` v1.0.0, SHA-256 `8910aab4...`). `gh` CLI is not installed. |

### Exact Next Commands to Finish Certificate Verification (Run Manually)
1. Download the latest released `Samay.apk` from `https://github.com/awtpx/samay/releases/latest` (or install `gh` and run `gh auth login && gh release download v1.0.22 -R awtpx/samay -p Samay.apk`).
2. Inspect the previous release APK (source of truth):
   ```bash
   ~/Android/Sdk/build-tools/36.0.0/aapt2 dump badging Samay.apk | head -n 5
   ~/Android/Sdk/build-tools/36.0.0/apksigner verify --verbose --print-certs Samay.apk
   ```
3. Restore your original Samay `.jks` keystore and `android/key.properties` from backup into `android/`, then compare its SHA-1/SHA-256 against step 2 via `keytool -list -v` (never share passwords in chat or git).
