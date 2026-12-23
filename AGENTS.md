# Samay — Project Memory (`AGENTS.md`)

> Read this file before editing code or planning releases. For the full codebase, Android, Supabase, environment, and signing audit, see [`docs/SAMAY_OVERVIEW.md`](docs/SAMAY_OVERVIEW.md).

## Project Identity
- **App:** Samay (`awtpx/samay`, remote `https://github.com/awtpx/samay.git`)
- **Branch:** `main` (Flutter app lives at repo root; pre-`v1.0.11` commits were Expo/React Native)
- **Android `applicationId` / `namespace`:** `com.zevkef.corp` (`namespace`: `fastanchor.samay`, `android/app/build.gradle.kts`) — changed from `fastanchor.samay` in `v1.0.25` per owner instruction.
- **Current Version:** `1.0.26+246` (`pubspec.yaml` & `lib/utils/app_version.dart`)
- **Stack:** Flutter (`sdk: ^3.14.0`, `provider`, `go_router`, `webview_flutter`, `flutter_local_notifications`, `shared_preferences`), Supabase (`supabase_flutter`, Postgres + RLS + Realtime + Edge Functions + `academic-assets` bucket), Firebase Cloud Messaging (`firebase_core`, `firebase_messaging`, project `roku-78be8`), native Kotlin Android bridge (`MainActivity.kt`, two `AppWidgetProvider`s).
- **Platforms:** Android (primary, release APK named `Samay.apk` on GitHub Releases) and Flutter Web.

## Architecture Map
- `lib/main.dart` — Bootstrap: `PlatformDispatcher.onError` (ignores transient network errors), `SupabaseClientService.initialize()`, Android Firebase init + `samayFirebaseBackgroundHandler`, `AppController` wiring, `ChangeNotifierProvider`, `SamayApp` (`MaterialApp.router` + global modals/splash + web width cap).
- `lib/app/router.dart` — `GoRouter` (`createSamayRouter`) with auth, mandatory Android update (`/app-update` when `!kIsWeb`), and role-aware redirects.
- `lib/ui/core/state/app_controller.dart` — Central `ChangeNotifier` state store and orchestration across services.
- `lib/ui/core/theme/` & `lib/ui/core/widgets/` — Theme tokens, fonts (`DMSans`, `JetBrainsMono`), reusable modals/banners/avatar widget.
- `lib/ui/features/` — `tabs/` (`TabsShell`, `DeadlinesScreen`, `AssetsScreen`, `MembersScreen`, `ProfileScreen`), `auth/`, `admin/`, `attendance/`, `timetable/`, `chat/`, `customizer/`, `profile/`, `updates/`.
- `lib/domain/models/` — `academic_models.dart`, `attendance_models.dart`, `avatar_models.dart`, `dm_models.dart`, `timetable_models.dart`.
- `lib/data/services/` — `supabase_client_service.dart`, `academic_service.dart`, `cache_service.dart`, `attendance_cache_service.dart`, `offline_asset_service.dart` (+ `_io`/`_stub`), `apk_updater_service.dart`, `notification_service.dart`, `home_widget_service.dart`, `device_reliability_service.dart`, `connectivity_service.dart`.
- `lib/utils/` — `app_version.dart`, `attendance_logic.dart`, `cue_extractor_script.dart`, `ics_export*.dart`, `picked_file_reader.dart`, `time_utils.dart`.
- `android/app/` — Gradle config (`build.gradle.kts`, AGP `9.3.1`, Kotlin `2.4.20`, `compileSdk = 37`, `minSdk = 24`, Gradle wrapper `9.5.0`), `google-services.json`, `proguard-rules.pro`, `AndroidManifest.xml`, Kotlin sources under `fastanchor/samay/` (`MainActivity.kt`, `SamayHomeWidgetProvider.kt`, `SamayTimetableWidgetProvider.kt` [untracked WIP]).
- `supabase/` — Idempotent SQL upgrades `upgrade_v26` through `upgrade_v30` and Edge Functions `bright-responder` and `sync-push-dispatch`.
- `web/` — Standard Flutter Web shell (`index.html`, `manifest.json`, icons).
- `test/widget_test.dart` — Unit/widget regression tests.

## Non-Negotiable Release & Continuity Invariants
1. **Preserve `applicationId` (`com.zevkef.corp`) and `namespace` (`fastanchor.samay`)** going forward (rotated from `fastanchor.samay` in `v1.0.25` per owner instruction). In-place APK upgrades depend on `com.zevkef.corp`, `FileProvider` authority (`${applicationId}.apkupdate.provider`), MethodChannels (`fastanchor.samay/*`), and Firebase (`google-services.json`, project `roku-78be8`).
2. **Never alter signing config, generate a replacement keystore, or fall back to debug signing.** `android/app/build.gradle.kts` intentionally throws a `GradleException` for release tasks when `android/key.properties` is missing. Release builds must match the new `v1.0.25+` keystore (`android/samay-release.jks`, SHA-256 `d2ff5bf80512e3460517b232e2ebf3dbd8adec41e32e047087b3197a44ace2c7`; see `.agents/rules/signing-and-release.md`).
3. **Bump versions in lockstep** before every release in both `pubspec.yaml` (`version: X.Y.Z+buildCode`) and `lib/utils/app_version.dart` (`fallbackAppVersion`, `fallbackBuildCode`). Keep `versionCode` strictly higher than the previous release (`> 246`).
4. **Pre-release gate:** Run `flutter analyze`, `flutter test`, build release APK, verify cert with `apksigner verify --verbose --print-certs` (v1/v2/v3 enabled, matching previous release cert), and verify `aapt2 dump badging` shows `package: name='fastanchor.samay'`, expected `versionCode`/`versionName`. Upload APK asset named `Samay.apk` to GitHub Releases on `awtpx/samay` (in-app updater checks `https://api.github.com/repos/awtpx/samay/releases/latest` and enforces `TRUSTED_APK_HOSTS` in both Dart and Kotlin).

## Coding Conventions & Fragile Areas
- **NEVER run blind `dart fix --apply` repo-wide:** `material_ui` is in `pubspec.yaml`; automated fixes previously rewrote `package:flutter/material.dart` imports to `package:material_ui/material_ui.dart` and broke Material lookups across 40+ files.
- **Strict analyzer settings (`analysis_options.yaml`):** `strict-casts`, `strict-inference`, `strict-raw-types`, `prefer_const_constructors`, `prefer_final_locals`, `await_only_futures`, `use_super_parameters`.
- **Supabase compatibility fallbacks:** Preserve `isSchemaMissingError` fallback branches in `lib/data/services/academic_service.dart` (e.g., `class_teacher`, `working_days`) so unmigrated DB instances never crash clients. Confirm `supabase/upgrade_v30_room_class_teacher.sql` has been applied in Supabase SQL Editor (`[UNVERIFIED]`).
- **CUE Attendance WebView (`lib/utils/cue_extractor_script.dart`):** Fragile DOM/ARIA scraping for `https://cue.christuniversity.in/main/attendence` (note portal typo `attendence`). Preserves Cloudflare/CAPTCHA visibility (do not bypass). Still contains one harmless legacy bridge fallback check for `window.ReactNativeWebView`.
- **Android Home-Screen Widgets & Receivers:** Keep `@xml/*`, `@layout/*`, `@drawable/widget_*`, `@raw/samay_*`, and `fastanchor.samay.**` intact via `proguard-rules.pro` and `res/raw/keep.xml`. Note the working tree currently has unstaged/untracked WIP for `SamayTimetableWidgetProvider.kt`.
- **Offline cache keys:** `cache_service.dart`, `attendance_cache_service.dart`, and `notification_service.dart` use `academics-hub:*` SharedPreferences keys — renaming them wipes existing users' cached state, credentials, and sound preferences.
- **Edge Function routing:** `academic_service.dart` invokes `bright-responder` first, then falls back to `rapid-action` and `sync-push-dispatch`. Note `bright-responder/index.ts` and `sync-push-dispatch/index.ts` differ — check before consolidating.

## Security & Scope Rules
- **Never commit or print secrets:** keystore passwords, key passwords, `.jks`/`.keystore` files, `android/key.properties`, `SUPABASE_SERVICE_ROLE_KEY`, `FIREBASE_SERVICE_ACCOUNT_JSON`, `PUSH_WEBHOOK_SECRET`, or raw API keys. Keep `android/key.properties`, `**/*.jks`, and `**/*.keystore` gitignored (`android/.gitignore`).
- **Minimal-diff rule:** Make the smallest change that fully solves the task. Do not touch unrelated files, Gradle signing config, Firebase configs, CI workflows, or Supabase migrations without explicit approval.
