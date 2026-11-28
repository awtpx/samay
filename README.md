<div align="center">

<img src="./assets/readme/vuhoo-penguin-hero.svg" alt="Vuhoo animated penguin scholar mascot with orbiting atom rings, live Next Up deadline card, and 85%/75% attendance eligibility tracker" width="100%" />

# Samay — Open-Source Academic Companion, Deadline Tracker & Study Hub

**Built for students, class representatives (CRs), and faculty who want zero missed deadlines, real-time attendance clarity, offline study materials, and classroom collaboration in one fast Android & Web app.**

[![Release v0.9.0](https://img.shields.io/badge/Release-v0.9.0-0C2F7B?style=for-the-badge&logo=android&logoColor=white)](https://github.com/awtpx/samay/releases/latest)
[![React Native 0.88](https://img.shields.io/badge/React_Native-0.88.1-20232A?style=for-the-badge&logo=react&logoColor=61DAFB)](https://reactnative.dev/)
[![Expo SDK 58](https://img.shields.io/badge/Expo-SDK_58-0B1120?style=for-the-badge&logo=expo&logoColor=white)](https://expo.dev/)
[![TypeScript 6](https://img.shields.io/badge/TypeScript-6.0-0C2F7B?style=for-the-badge&logo=typescript&logoColor=white)](https://www.typescriptlang.org/)
[![Supabase](https://img.shields.io/badge/Supabase-Postgres_%2B_RLS-188038?style=for-the-badge&logo=supabase&logoColor=white)](https://supabase.com/)

[Features](#-why-samay) • [Tech Stack](#%EF%B8%8F-languages--tech-stack) • [Android Install](#-android-installation) • [Linux Setup](#-linux-installation-ubuntu--debian--arch--fedora) • [Windows Setup](#-windows-installation-powershell) • [Architecture & Security](#-architecture--security)

</div>

---

## 👋 Why Samay?

Most college portals log you out every 15 minutes, scatter PDFs across chat threads, and leave you guessing whether skipping one lecture drops you below attendance requirements. **Samay** brings your whole class room together cleanly:

- **⏰ Smart Deadlines & Focus Sprints** — Live countdown badges, completion ticks synced across devices, offline queue flushing, one-tap `.ics` calendar export, and an interactive Focus Sprint timer for urgent submissions.
- **📊 Attendance Tracker & 85% / 75% Simulator** — Syncs directly with the **Christ University CUE portal** via an embedded WebView (respecting Cloudflare checks visibly), stores credentials locally inside **Android KeyStore AES-256-GCM**, and runs instant $O(1)$ what-if attend/skip simulations.
- **📚 Multi-Format Offline Assets** — Upload and preview PDFs, slides (`.ppt`/`.pptx`/`.odp`/`.key`), documents (`.docx`/`.zip`), videos, and images. Opening an asset once caches it locally on the device so it opens offline anytime without re-downloading.
- **💬 Room Chat & Role Controls** — Room-scoped real-time classroom chat, CR controls for deadlines/assets/notices, and Admin controls for managing rooms, subjects, broadcasts, and resetting room chat.
- **🔔 Custom Alert Sounds & Reliable Reminders** — Pick bundled chimes (`vuhoo_chime`, `vuhoo_bell`, `vuhoo_pulse`, `vuhoo_soft`) or your own audio file, configure Quiet Hours + Morning Digests, and wake cleanly via background sync and Firebase Cloud Messaging.

<div align="center">
  <img src="./assets/readme/vuhoo-motion-divider.svg" alt="Vuhoo animated UI divider" width="100%" />
</div>

---

## 🛠️ Languages & Tech Stack

Every layer of Samay is strictly typed, cross-platform, and built for low-latency mobile performance:

| Layer | Languages & Technologies | Role in Samay |
| :--- | :--- | :--- |
| **Mobile & Web UI** | **TypeScript** (`~6.0.3`), **React** (`19.3.0`), **React Native** (`0.88.1`, New Architecture + Hermes), **Expo SDK** (`~58.0.25`), **Expo Router** (`~58.0.31`) | File-based navigation, Light & Midnight Dark (`#0C2F7B` / `#0B1120`) theming, adaptive mobile & web layouts |
| **Styling & Motion** | **NativeWind** (`^4.2.7`), **Tailwind CSS** (`^3.4.17`), **React Native Reanimated** (`4.7.1`), **Lucide Icons** | Minimal UI cards, `OrbitRing` atom background graphics, gesture sheets, bottom navigation |
| **Android Native Bridge** | **Kotlin**, **Android SDK** (`compileSdk 37`), **Gradle** (`9.4.1`) | `DeviceReliabilityModule.kt` (Android KeyStore `AES/GCM/NoPadding` vault encryption, custom sound channels, OEM settings) & `ApkUpdaterModule.kt` (HTTPS + SHA-256 signing-cert verified in-app APK updates) |
| **Portal Integration** | **`react-native-webview`** (`14.0.1`), **JavaScript (ES5/DOM)** | DOM attendance extractor (`cueExtractor.ts`), credential autofill, and safe visible Cloudflare verification handoff |
| **Backend & Realtime** | **PostgreSQL**, **PL/pgSQL**, **Supabase** (`@supabase/supabase-js` `^2.119.0`), **Deno Edge Functions** | Row Level Security (RLS), room-scoped RPCs (`verify_room_code`, `get_room_members`), Realtime Postgres Changes + Presence, `bright-responder` / `sync-push-dispatch` FCM v1 push dispatchers |
| **Optional Self-Hosted Files** | **Node.js** (`>=20` / `22`), HTTP/Multipart server (`server/file-server.mjs`) | Authenticated upload/delete endpoints backed by Supabase JWT verification and static Expo web bundle serving |
| **CI/CD Automation** | **GitHub Actions**, Android SDK Build-Tools (`apksigner`) | Automated Android APK builds, signature verification, GitHub Releases, and optional Supabase release notices |

---

<div align="center">
  <table>
    <tr>
      <td width="190" align="center">
        <img src="./assets/readme/vuhoo-penguin-wave.svg" alt="Animated penguin coding at terminal" width="175" />
      </td>
      <td>
        <h3>Ready to run Samay locally or install it on your phone?</h3>
        <p>Follow the guide below for <strong>Android</strong>, <strong>Linux</strong>, or <strong>Windows</strong>. All environment secrets stay outside git, and you can connect your own free Supabase project in minutes.</p>
      </td>
    </tr>
  </table>
</div>

---

## 📱 Android Installation

### Option 1: Install the Prebuilt APK (Fastest for Students)
1. Download the latest `Samay.apk` from the [**Releases Page**](https://github.com/awtpx/samay/releases/latest).
2. Tap the downloaded `.apk` on your Android device and allow **Install unknown apps** when prompted.
3. Open **Samay**, sign in or register using your class **Secret Room Code** (default seeded starter code: `CSE-SEM3-2026` when self-hosting `schema.sql`).

### Option 2: Build the Signed Android APK from Source
Make sure you have completed either the [Linux](#-linux-installation-ubuntu--debian--arch--fedora) or [Windows](#-windows-installation-powershell) prerequisite steps first, then run:

```bash
# Generate / sync native Android project with custom Kotlin modules
npx expo prebuild --platform android --no-install
```

- **Linux / macOS:**
  ```bash
  cd android
  ./gradlew assembleRelease \
    --no-daemon \
    -PreactNativeArchitectures=arm64-v8a,armeabi-v7a,x86_64 \
    -Pandroid.enableMinifyInReleaseBuilds=false \
    -Pandroid.enablePngCrunchInReleaseBuilds=false \
    -Pexpo.useLegacyPackaging=true
  ```
- **Windows (PowerShell):**
  ```powershell
  Push-Location android
  .\gradlew.bat assembleRelease --no-daemon --build-cache `
    "-PreactNativeArchitectures=arm64-v8a,armeabi-v7a,x86_64" `
    "-Pandroid.enableMinifyInReleaseBuilds=false" `
    "-Pandroid.enablePngCrunchInReleaseBuilds=false" `
    "-Pexpo.useLegacyPackaging=true"
  Pop-Location
  ```

The compiled APK will be generated at:
```text
android/app/build/outputs/apk/release/app-release.apk
```

---

## 🐧 Linux Installation (Ubuntu / Debian / Arch / Fedora)

### 1. Install Prerequisites
- **Node.js 22 LTS** & **npm** (e.g. via `nvm` or NodeSource)
- **Git**
- **Java 21 (Temurin / OpenJDK)** & **Android SDK** *(needed only if compiling native Android builds locally)*

```bash
# Ubuntu / Debian example
sudo apt update && sudo apt install -y git curl openjdk-21-jdk unzip

# Install Node 22 via nvm
curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.1/install.sh | bash
source ~/.bashrc
nvm install 22
```

### 2. Clone & Install Dependencies
```bash
git clone https://github.com/awtpx/samay.git
cd samay
npm ci
```

### 3. Configure Environment Variables
Copy `.env.example` into `.env.local` and plug in your Supabase project details:

```bash
cp .env.example .env.local
```

Edit `.env.local`:
```env
EXPO_PUBLIC_SUPABASE_URL=https://your-project.supabase.co
EXPO_PUBLIC_SUPABASE_PUBLISHABLE_KEY=sb_publishable_your_key_here
EXPO_PUBLIC_FILE_SERVER_URL=http://localhost:4000
```

### 4. Initialize Supabase Database (Self-Hosting)
1. Open your **Supabase Dashboard -> SQL Editor**.
2. Paste and execute [`supabase/schema.sql`](./supabase/schema.sql) (this creates tables, RLS policies, privilege-escalation triggers, storage buckets, and starter subjects/rooms).
3. *(Optional)* Deploy the Edge Functions in `supabase/functions/` (`bright-responder`, `sync-push-dispatch`, `ota-manifest`) if you want server-triggered FCM wakeups and OTA manifests.

### 5. Run the App on Linux
```bash
# Start Expo Metro dev server (scan QR in Expo Go / press 'a' for Android emulator / 'w' for Web)
npx expo start

# Or launch directly on a connected Android emulator/device
npm run android

# Or run the Web app in your browser
npm run web

# Optional: start the local asset upload/download server on port 4000
npm run file-server
```

---

## 🪟 Windows Installation (PowerShell)

### 1. Install Prerequisites
- **Node.js 22 LTS** — [nodejs.org](https://nodejs.org/)
- **Git for Windows** — [git-scm.com](https://git-scm.com/)
- **JDK 21** + **Android Studio** *(for Android emulator or compiling native `.apk` files locally; set `JAVA_HOME` and `ANDROID_HOME`)*

You can also install Node, Git, and Temurin JDK 21 quickly via `winget`:
```powershell
winget install OpenJS.NodeJS.LTS Git.Git EclipseAdoptium.Temurin.21.JDK
```

### 2. Clone & Install Dependencies
```powershell
git clone https://github.com/awtpx/samay.git
cd samay
npm ci
```

### 3. Configure Environment Variables
```powershell
Copy-Item .env.example .env.local
notepad .env.local
```
Fill in your Supabase URL, publishable key, and optional local file server URL:
```env
EXPO_PUBLIC_SUPABASE_URL=https://your-project.supabase.co
EXPO_PUBLIC_SUPABASE_PUBLISHABLE_KEY=sb_publishable_your_key_here
EXPO_PUBLIC_FILE_SERVER_URL=http://localhost:4000
```

### 4. Initialize Supabase Database (Self-Hosting)
Run [`supabase/schema.sql`](./supabase/schema.sql) once inside your **Supabase Dashboard -> SQL Editor** to provision all tables, triggers, RPCs, and Row Level Security rules.

### 5. Run the App on Windows
```powershell
# Start Metro bundler (Android emulator, physical device, or Web)
npx expo start

# Run native Android debug build on connected emulator/device
npm run android

# Run Web app locally
npm run web

# Optional: start the companion Node file server on http://localhost:4000
npm run file-server
```

> **Windows long-path tip:** Samay's Expo config plugin ([`withAndroidNotificationReliability.js`](./plugins/withAndroidNotificationReliability.js)) automatically redirects Android CMake staging directories to `C:\Temp\cx` so Gradle builds won't hit Windows `MAX_PATH` errors.

---

## 🔐 Architecture & Security

Samay was audited and hardened across client, native Android, Node server, and PostgreSQL layers:

- **Hardware-Backed Local Encryption:** Portal credentials and offline session recovery records are encrypted on Android via **Android KeyStore (`AES/GCM/NoPadding`, 256-bit key)** in `DeviceReliabilityModule.kt` and [`lib/appCache.ts`](./lib/appCache.ts) / [`lib/attendanceCache.ts`](./lib/attendanceCache.ts).
- **Verified In-App APK Updates:** `ApkUpdaterModule.kt` enforces **HTTPS-only** downloads from allowlisted release hosts (checked across every redirect hop) and verifies the downloaded APK's **package ID and SHA-256 signing certificate digest** against the running app before launching the installer.
- **Database RLS & Trigger Guards:** PostgreSQL triggers block non-admin profile privilege escalation (`role`, `room_id`, `email`), scope CR inserts/deletes to their own assigned room, enforce message length limits (`<= 2000` chars), and avoid hardcoded admin passwords in schema scripts.
- **Safe File Serving:** `server/file-server.mjs` blocks active script/HTML/SVG uploads (HTTP `415`), adds `X-Content-Type-Options: nosniff` + `Referrer-Policy: no-referrer`, protects against spoofed `X-Forwarded-Host` headers, and validates room ownership on file deletions.

---

## 📁 Project Structure

```text
├── app/                     # Expo Router screens (tabs, attendance, room-chat, admin, login, register)
├── assets/                  # App icons, bundled custom notification WAVs, & animated README SVGs
├── components/              # Reusable UI cards, modals, BottomSheet actions, & CUE WebView components
├── constants/               # File type inference helpers & shared academic constants
├── context/                 # Global state, auth vault recovery, sync, notifications & update manager
├── lib/                     # Supabase services, KeyStore cache wrappers, O(1) attendance math, offline assets
├── plugins/                 # Expo Android config plugin generating native Kotlin & Gradle hooks
├── server/                  # Optional Node.js multipart file upload/download & static web server
├── supabase/                # Idempotent PostgreSQL schema, RLS migrations, & Deno Edge Functions
└── utils/                   # Time formatting, haptics, ICS calendar export, & safe navigation
```

---

## 🤝 Contributing

Contributions, bug reports, and feature PRs are welcome!

1. Fork the repository and create a branch from `main` (`git checkout -b feat/your-feature`).
2. Run TypeScript & ESLint verification before committing:
   ```bash
   npx tsc --noEmit
   npx expo lint
   ```
3. Open a Pull Request describing your changes cleanly.

---

<div align="center">

Made with 💙 (`#0C2F7B`) and late-night coffee for students everywhere.  
If **Samay** helps your class stay on track, consider giving the repo a ⭐!

</div>
