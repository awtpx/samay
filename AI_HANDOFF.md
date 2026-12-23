# Samay — AI & Developer Handoff Guide

> Read this document completely before modifying any code in this repository. It captures the architecture, Supabase schema, recent changes (`v1.0.20` – `v1.0.22`), and critical invariants so development can resume cleanly on a new OS/environment without breaking existing users or corrupting the codebase.

---

## 1. Project Identity & Current State
- **App Name:** Samay
- **Current Version:** `1.0.22+241` (`pubspec.yaml` and `lib/utils/app_version.dart`)
- **Android Application ID / Namespace:** `fastanchor.samay` (`android/app/build.gradle.kts`)
- **Platforms:** Android (primary release APK: `Samay.apk`) and Flutter Web
- **GitHub Repository:** `https://github.com/awtpx/samay.git` (`main` branch tracks the Flutter app at repo root)
- **Local Directory Note:** This Flutter codebase sits at the root of `awtpx/samay` on `main`. Do **not** overwrite `main` with older legacy directories if migrating folders.

---

## 2. Architecture & Boot Flow

1. **Entrypoint (`lib/main.dart`)**
   - Initializes `SupabaseClientService` (`lib/data/services/supabase_client_service.dart`, project URL `https://ynqykzhfetywtfekjgri.supabase.co`).
   - Initializes Firebase & registers `samayFirebaseBackgroundHandler` on Android for FCM push notifications.
   - Instantiates `AppController` (`lib/ui/core/state/app_controller.dart`) with all data/platform services, calls `controller.initialize()`, and provides it via `ChangeNotifierProvider`.
2. **Routing (`lib/app/router.dart`)**
   - `createSamayRouter(AppController app)` uses `GoRouter` with auth, mandatory update (`!kIsWeb` -> `/app-update`), and role-aware redirects:
     - `/` -> `TabsShell`
     - `/login`, `/register` -> Auth screens
     - `/admin` -> `AdminScreen` (also embedded as a tab when `app.canPublish` is true)
     - `/timetable` -> `TimetableScreen`
     - `/attendance` -> `AttendanceScreen`
     - `/room-chat` -> `RoomChatScreen`
     - `/messages`, `/dm/:peerId` -> `DmInboxScreen`, `DirectChatScreen`
     - `/theme-customizer` -> `ThemeCustomizerScreen`
     - `/avatar-editor` -> `AvatarCustomizerScreen`
     - `/app-update` -> `AppUpdateScreen`
3. **Main Navigation (`lib/ui/features/tabs/tabs_shell.dart`)**
   - Uses `PageView` + `FloatingTabBar`:
     1. `DeadlinesScreen` (Deadlines + embedded `HomeTimetableWidget` + `HomeAttendanceWidget`)
     2. `AssetsScreen` (Shared study resources from `assets` table & `academic-assets` storage bucket)
     3. `AdminScreen` *(shown only when `app.canPublish == true`)*
     4. `MembersScreen` (Classmate directory + chat entry points)
     5. `ProfileScreen` (Theme, Avatar, Attendance, Timetable, Admin shortcuts, App updates)

---

## 3. Multi-Room Concept & Domain Models

### Rooms & Roles (`lib/domain/models/academic_models.dart`)
- **Roles (`UserRole`):** `student` (`Student`), `cr_faculty` (`CR`), `admin` (`Admin`). `app.canPublish` grants studio/publishing capabilities.
- **Class Rooms (`ClassRoom` -> `public.class_rooms`):**
  - Each room represents an independent class/college cohort with:
    - `id`, `roomName`, `semesterBadge`, `secretCode`, `createdAt`
    - `university`, `department`, `section`, `classTeacher`
  - **Batch Derivation (`ClassRoom.defaultBatchesFromSection`):**
    - Non-empty short section (e.g., `E`) automatically generates `['E1', 'E2']`.
    - Empty/long section falls back to generic `['B1', 'B2']`.
  - Students verify a room code during registration via `verify_room_code` RPC (`RegisterScreen` shows University, Department, Section, Semester, and Class Teacher before signup).

### Per-Room Timetable (`lib/domain/models/timetable_models.dart`)
- Stored separately per room in:
  - `public.room_timetables`: `semester_label`, `department_name`, `class_teacher`, `default_room_no`, `batches` (`jsonb`), `working_days` (`jsonb`, e.g., `[1..5]` or `[1..6]`), `period_definitions` (`jsonb` list of `TimetablePeriodDef` with `periodNumber`, `label`, `startTime`, `endTime`, `isBreak`, `sortOrder`).
  - `public.room_timetable_slots`: `day_of_week` (`1..6`), `start_period` (`1..16`), `period_span` (`1..8`), `batch` (`'ALL'` or batch like `'E1'`), `slot_kind` (`'lecture' | 'lab' | 'activity' | 'free'`), `course_code`, `course_name`, `faculty_name`, `room_override`, `notes`, `is_cancelled`.
- **Defaults:** `TimetablePeriodDef.standardDefaults` (neutral defaults; no college/section-specific hardcoded strings).
- **Timing Validation:**
  - `RoomTimetableMeta.validatePeriodTiming` and `RoomTimetableMeta.validateEntries` reject:
    - `endTime <= startTime`
    - Single non-break periods longer than 4 hours (`> 240` minutes, preventing AM/PM picker mistakes such as `11:00`–`23:55`)
    - Overlapping period ranges across rows
- **Live Progression (`TimetableScheduleHelper.resolveLiveStatus`):**
  - Computes active (`currentSlot`), upcoming (`nextSlot`), active break, and day progress dynamically across configured `workingDays` and `periodDefinitions`.
  - Prefers the latest-starting / narrowest active slot when slots overlap so earlier malformed/long spans cannot freeze progression for later periods.

---

## 4. Services & External Integrations (`lib/data/services/`)

| File | Responsibility |
| :--- | :--- |
| `supabase_client_service.dart` | Supabase initialization (`PKCE` on Android, `implicit` on Web) & network/Postgrest error sanitization |
| `academic_service.dart` | CRUD for rooms, timetables, subjects, deadlines, assets, profiles, chat, updates; includes `isSchemaMissingError` fallbacks |
| `cache_service.dart` & `attendance_cache_service.dart` | Offline-first JSON caching on device |
| `offline_asset_service.dart` (+ `_io.dart` / `_stub.dart`) | Local file downloads & offline preview for class assets |
| `apk_updater_service.dart` | MethodChannel/EventChannel OTA downloader + trusted URL enforcement |
| `notification_service.dart` | Local scheduled deadline notifications + FCM token/message handling |
| `home_widget_service.dart` | Bridges deadline, attendance, & full room timetable snapshots to native `SamayHomeWidgetProvider` (`Samay Summary`) and `SamayTimetableWidgetProvider` (`Samay Timetable`) |
| `device_reliability_service.dart` & `connectivity_service.dart` | Exact alarm / battery / network reliability helpers |

### Key Supabase Tables, Storage, RPC & Edge Functions
- **Tables:** `class_rooms`, `room_timetables`, `room_timetable_slots`, `room_subjects`, `deadlines`, `deadline_completions`, `assets`, `profiles`, `member_presence`, `room_messages`, `dm_conversations`, `dm_messages`, `device_push_tokens`, `app_updates`, `app_popups`.
- **Storage Bucket:** `academic-assets`.
- **RPC:** `verify_room_code(code_input text)`.
- **Edge Functions (`supabase/functions/`):** `sync-push-dispatch`, `bright-responder`.
- **CUE Attendance WebView:** `lib/ui/features/attendance/widgets/cue_portal_webview*.dart` + `lib/utils/cue_extractor_script.dart`.

---

## 5. Recent Changes Summary (So You Know Where Development Left Off)

- **`v1.0.20` (`09a8ba4`):**
  - Android Play Protect hardening (`android/app/build.gradle.kts`, `proguard-rules.pro`, `AndroidManifest.xml`, `res/xml/network_security_config.xml`, `res/raw/keep.xml`).
  - Avatar Engine v2 (`avatar_models.dart`, `samay_avatar_widget.dart`, `avatar_customizer_screen.dart`, `supabase/upgrade_v27_avatar_v2_seeds.sql`).
  - Initial Mon-Sat Class Timetable (`timetable_models.dart`, `timetable_screen.dart`, `home_timetable_widget.dart`, `dashboard_timetable_panel.dart`, `supabase/upgrade_v28_timetable.sql`).
- **`v1.0.21` (`9f428d1`):**
  - Multi-college / multi-room support (`university`, `department`, `section` on `class_rooms` + editable room metadata in `AdminScreen` via `supabase/upgrade_v29_production_rooms_and_timetables.sql`).
  - Dynamic period counts (`1..16`), custom timings per period, configurable `workingDays`, batch derivation from section.
  - Removed the `1BTPHY E Sample` preset loader from UI and controller.
- **`v1.0.22` (`f64df99`, current `HEAD` before this doc):**
  - Added `classTeacher` directly to `ClassRoom` (Create Room & Edit Room in `AdminScreen`, `RegisterScreen` preview, and `supabase/upgrade_v30_room_class_teacher.sql`) with two-way sync between `class_rooms` and `room_timetables`.
  - Scrubbed all leftover fake/college-specific defaults and hints (`Dr. Tanujit Biswas`, `Block II`, `1BTPHY E`, `christDefaults` -> `standardDefaults`, `['E1', 'E2']` -> `['B1', 'B2']`, empty `semesterBadge`/`semesterLabel` fallback).
  - Fixed live timetable freeze caused by bad period timings (e.g. `23:55` instead of `11:55`) by hardening `TimetableScheduleHelper.resolveLiveStatus` and adding inline `validatePeriodTiming` / `validateEntries` blocking guards in `dashboard_timetable_panel.dart`.
  - Rendered all configured chronological break rows in `timetable_screen.dart` instead of only a single `'Lunch Break'`.
  - Added unit/widget regression tests in `test/widget_test.dart` (`32/32` passing).

### Pending / Manual Supabase Action Check
- `supabase/upgrade_v30_room_class_teacher.sql` was added to the repo in `v1.0.22` and is safe/idempotent. `AcademicService` already handles missing `class_teacher` columns gracefully via `isSchemaMissingError` fallbacks, **but** confirm in **Supabase Dashboard -> SQL Editor** (project `ynqykzhfetywtfekjgri`) that `upgrade_v30_room_class_teacher.sql` has been run so `public.class_rooms.class_teacher` and the updated `verify_room_code` RPC exist in Postgres.

---

## 6. Critical Guardrails (Do Not Break These!)

1. **NEVER run a blind `dart fix --apply` across the repository.**
   - `material_ui` is present in `pubspec.yaml`. Running a blanket automated fix previously rewrote `package:flutter/material.dart` imports to `package:material_ui/material_ui.dart`, breaking `MaterialApp` / `Scaffold` / `MaterialLocalizations` lookups across 40+ files. Keep standard `package:flutter/material.dart` imports intact and always run `flutter test` after edits.
2. **NEVER lose or change the Android identity/signing key when migrating OS.**
   - `applicationId = "fastanchor.samay"` (`android/app/build.gradle.kts`) **must stay identical** so updates install in-place without forcing reinstall or breaking FCM (`google-services.json`).
   - `android/key.properties` and the release `.jks`/`.keystore` file are **gitignored** (`android/.gitignore`)! Back them up securely from the old OS and place them back under `android/` on the new OS. Release Gradle builds intentionally fail if `android/key.properties` is missing.
   - *(Rebranding app name or launcher icon later IS safe for in-place OTA updates as long as `applicationId`, keystore, higher `versionCode`, and trusted OTA host remain unchanged.)*
3. **Keep In-App OTA Updater Rules Intact.**
   - Installed apps check `https://api.github.com/repos/awtpx/samay/releases/latest` (`academic_service.dart`).
   - `ApkUpdaterService.isTrustedApkUrl` (`apk_updater_service.dart`) rejects any APK URL not hosted on `github.com/awtpx/samay/...` (plus GitHub release CDN hosts) or `ynqykzhfetywtfekjgri.supabase.co`.
   - Always bump `version` (`X.Y.Z+buildCode`) in **both** `pubspec.yaml` and `lib/utils/app_version.dart` before releasing.
4. **Preserve `isSchemaMissingError` Fallbacks in `AcademicService`.**
   - Keep schema-fallback retry logic when adding columns to Supabase tables so older DB instances or unmigrated columns never crash client requests.

---

## 7. Quick Setup & Verification Checklist on a New OS

1. Restore gitignored release signing files (`android/key.properties` and your `.jks` keystore).
2. Install dependencies & verify codebase health:
   ```bash
   flutter pub get
   flutter analyze
   flutter test
   ```
   *(Note: `flutter analyze` currently has 0 errors and 0 warnings, with minor pre-existing `info` lints; `flutter test` should pass 100%, `32/32` at `v1.0.22`.)*
3. Build release artifacts:
   ```bash
   flutter build apk --release
   flutter build web --release
   ```
   *(Copy `build/app/outputs/flutter-apk/app-release.apk` to `Samay.apk` before uploading to GitHub Releases `awtpx/samay`.)*
