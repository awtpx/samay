---
trigger: model_decision
description: "Load whenever touching Android Gradle config, signing, key.properties, CI/CD release workflows, versioning, Firebase google-services.json, or GitHub Releases OTA updates."
---

# Signing, Versioning & Release Rules (`awtpx/samay`)

## Non-Negotiable Rules
1. **Preserve Identity:** `applicationId` in `android/app/build.gradle.kts` MUST remain `com.zevkef.corp` (rotated from `fastanchor.samay` in `v1.0.25` per owner approval), and `namespace` stays `fastanchor.samay` for Kotlin packages/MethodChannels/ProGuard. `android/app/google-services.json` is registered to `package_name: com.zevkef.corp` (Firebase project `roku-78be8`).
2. **Never Replace the Keystore or Fall Back to Debug Signing:**
   - Release builds MUST be signed with the original Samay release keystore via `android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`), with `enableV1Signing = true`, `enableV2Signing = true`, and `enableV3Signing = true`.
   - `android/app/build.gradle.kts` intentionally throws `GradleException("Missing android/key.properties for release signing. Do not fall back to debug keystore.")` when release tasks run without `android/key.properties`. Never remove or bypass this guard.
   - `MainActivity.kt` (`verifyAndLaunchApkInstaller`) rejects in-app OTA APK installs if `archiveInfo.packageName != packageName`, `archiveCode < installedCode`, or `signingCertDigests(archiveInfo) != signingCertDigests(installedInfo)`.
3. **Never Commit Secrets:** `android/key.properties`, `**/*.keystore`, and `**/*.jks` are gitignored in `android/.gitignore`. Never write passwords, tokens, service role keys, or raw API keys to git, docs, or chat output. Only record file paths, GitHub Secret *names*, public certificate DN, and public SHA-1/SHA-256 fingerprints.

## Current Signing Continuity Status (`v1.0.25+` New Keystore & Package ID)
- **Active Release Keystore (`v1.0.25+`, generated 2026-12-23 per explicit owner approval):**
  - `android/samay-release.jks` (`PKCS12`, `chmod 600`, gitignored) + `android/key.properties` (`storeFile=../samay-release.jks`, `keyAlias=samay`, `chmod 600`, gitignored)
  - **Signer DN:** `CN=Zevkef Project, OU=Samay Mobile, O=Zevkef Project Corp, L=Bengaluru, ST=Karnataka, C=IN`
  - **Key:** `RSA 4096-bit`, `SHA384withRSA`, valid `2026-12-23` → `2054-05-10`
  - **Certificate SHA-256:** `d2ff5bf80512e3460517b232e2ebf3dbd8adec41e32e047087b3197a44ace2c7`
  - **Certificate SHA-1:** `d53a7360e0fee7f34e7f16a5bd77053c285b2cc8`
- **Legacy (`v1.0.20`–`v1.0.22`) Keystore (lost; replaced in `v1.0.25`):**
  - `fastanchor.samay`, `CN=Fast Anchor, OU=Samay Mobile, O=Fast Anchor, L=Bengaluru, ST=Karnataka, C=IN`, `RSA 4096-bit`
  - Certificate SHA-256: `24e7fc2f5c3f4202d539d164d927391ef4390ee0476cec45e020bf61c52300c6`
  - Certificate SHA-1: `1e37fd3410654a8883ffdd5dcb844ea092d3dfe9`
- **Firebase FCM note:** `android/app/google-services.json` points to Firebase project `roku-78be8` (`com.zevkef.corp`). Update `FIREBASE_SERVICE_ACCOUNT_JSON` in Supabase Edge Functions to match `roku-78be8` so push notifications dispatch properly.

## Lockstep Version Bumping
Before every release, update **both** files together and ensure `buildCode` strictly increases (`> 246`):
- `pubspec.yaml`: `version: X.Y.Z+buildCode` (current: `1.0.26+246`)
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
