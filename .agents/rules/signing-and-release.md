---
trigger: model_decision
description: "Load whenever touching Android Gradle config, signing, key.properties, CI/CD release workflows, versioning, Firebase google-services.json, or GitHub Releases OTA updates."
---

# Signing, Versioning & Release Rules (`awtpx/samay`)

## Non-Negotiable Rules
1. **Preserve Identity:** `applicationId` and `namespace` in `android/app/build.gradle.kts` MUST remain `fastanchor.samay`. `android/app/google-services.json` must remain bound to `package_name: fastanchor.samay` (Firebase project `samay-78a44`).
2. **Never Replace the Keystore or Fall Back to Debug Signing:**
   - Release builds MUST be signed with the original Samay release keystore via `android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`), with `enableV1Signing = true`, `enableV2Signing = true`, and `enableV3Signing = true`.
   - `android/app/build.gradle.kts` intentionally throws `GradleException("Missing android/key.properties for release signing. Do not fall back to debug keystore.")` when release tasks run without `android/key.properties`. Never remove or bypass this guard.
   - `MainActivity.kt` (`verifyAndLaunchApkInstaller`) rejects in-app OTA APK installs if `archiveInfo.packageName != packageName`, `archiveCode < installedCode`, or `signingCertDigests(archiveInfo) != signingCertDigests(installedInfo)`.
3. **Never Commit Secrets:** `android/key.properties`, `**/*.keystore`, and `**/*.jks` are gitignored in `android/.gitignore`. Never write passwords, tokens, service role keys, or raw API keys to git, docs, or chat output. Only record file paths, GitHub Secret *names*, public certificate DN, and public SHA-1/SHA-256 fingerprints.

## Current Signing Continuity Status (Fresh Arch Linux — BLOCKER)
- `android/key.properties`: **MISSING** on disk (not tracked in git).
- Samay release `.jks`/`.keystore`: **MISSING** on disk. *(Note: `~/.ryoku-signing/ryoku-release.jks` and `~/Downloads/app-release.apk` belong to a different app, `com.zevkef.ryoku`, NOT Samay — never reuse them.)*
- `.github/workflows/`: **NONE** currently in repo (historical Expo workflows were removed in commit `277cb78`).
- `android/app/google-services.json`: `package_name` is `fastanchor.samay`, `oauth_client` count is `0` (no SHA-1 certificate binding present).
- Previous released Samay APK cert (`v1.0.22/Samay.apk`, verified via `apksigner` from `awtpx/samay` Releases):
  - **Package / Version:** `fastanchor.samay`, `versionName: 1.0.22`, `versionCode: 241`, `compileSdk: 37`, `minSdk: 24`, `targetSdk: 36`
  - **APK SHA-256:** `ae1b479fdb5c6d575ec739e74da9495afdabd8751c5c30eb744a1ac2d8059b84` (`46,878,768` bytes)
  - **Schemes verified:** v1 `false`, v2 `true`, v3 `true`
  - **Signer DN:** `CN=Fast Anchor, OU=Samay Mobile, O=Fast Anchor, L=Bengaluru, ST=Karnataka, C=IN`
  - **Key:** `RSA 4096-bit`
  - **Certificate SHA-256:** `24e7fc2f5c3f4202d539d164d927391ef4390ee0476cec45e020bf61c52300c6`
  - **Certificate SHA-1:** `1e37fd3410654a8883ffdd5dcb844ea092d3dfe9`
  - **Certificate MD5:** `4f76235087f8f157c295955d0beb42c0`
- Historical note: Commits `v1.0.11`–`v1.0.19` used `signingConfigs.getByName("debug")` in `build.gradle.kts`; commit `v1.0.20` (`09a8ba4`) introduced `android/key.properties` release signing + R8 (`isMinifyEnabled = true`, `isShrinkResources = true`) + V1/V2/V3 signing.

## Lockstep Version Bumping
Before every release, update **both** files together and ensure `buildCode` strictly increases (`> 241`):
- `pubspec.yaml`: `version: X.Y.Z+buildCode` (current: `1.0.22+241`)
- `lib/utils/app_version.dart`: `fallbackAppVersion = 'X.Y.Z'` and `fallbackBuildCode = buildCode`

## Trusted OTA & GitHub Releases Contract
- App polls `https://api.github.com/repos/awtpx/samay/releases/latest` (`lib/data/services/academic_service.dart`).
- `parseGithubReleaseJson` ignores `draft` and `prerelease`, requires an `.apk` asset (prefers `Samay.apk`), and filters through `ApkUpdaterService.isTrustedApkUrl`.
- Keep `TRUSTED_APK_HOSTS` synchronized between `lib/data/services/apk_updater_service.dart` and `android/app/src/main/kotlin/fastanchor/samay/MainActivity.kt`:
  - `github.com` (restricted to `/awtpx/samay/` paths in Dart)
  - `objects.githubusercontent.com`
  - `release-assets.githubusercontent.com`
  - `github-releases.githubusercontent.com`
  - `ynqykzhfetywtfekjgri.supabase.co`
- No JS-only OTA pipeline remains in the Flutter app (legacy Expo `.github/workflows/publish-ota-patch.yml` was deleted in `277cb78`).

## Pre-Release Verification Gate
1. Restore original `android/key.properties` and Samay `.jks` keystore (do NOT generate a new one).
2. `flutter pub get && flutter analyze && flutter test`
3. `flutter build apk --release`
4. Verify package metadata & certificate (replace `<SDK>` with `$HOME/Android/Sdk/build-tools/36.0.0`):
   ```bash
   <SDK>/aapt2 dump badging build/app/outputs/flutter-apk/app-release.apk | head -n 5
   <SDK>/apksigner verify --verbose --print-certs build/app/outputs/flutter-apk/app-release.apk
   ```
5. Confirm SHA-1 and SHA-256 **exactly match** the previous released `Samay.apk` from `awtpx/samay` Releases.
6. Copy `build/app/outputs/flutter-apk/app-release.apk` to `Samay.apk` and publish to GitHub Releases `awtpx/samay` with tag `vX.Y.Z`.
