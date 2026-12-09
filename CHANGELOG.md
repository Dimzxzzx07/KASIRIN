# Changelog

## 1.1.1 — 2026-12-09

### Fixed: blank white screen on launch (critical)
- **Root cause**: `DBHelper.init()` forced the `sqflite_common_ffi` factory on
  **Android**, where the sqlite3 shared library cannot be loaded that way. The
  exception fired before the first frame rendered, leaving a permanent blank
  white screen.
- Android/iOS now use sqflite's **native** implementation; the FFI factory is
  used **only on Windows/macOS/Linux** (where it belongs).
- **Anti-white-screen bootstrap**: `runApp()` runs first and all startup work
  (database, notifications, settings cache, upgrade migration) happens inside
  the widget tree. Any startup failure now renders a branded error screen with
  a **"Coba Lagi" retry button** — a blank surface is no longer possible, even
  if the database cannot be opened.
- Splash routing is fail-safe: on any routing error the app falls back to the
  home screen instead of getting stuck.
- Splash/onboarding logo renders with a graceful fallback if the asset is
  missing.

### Anti-lockout safety net
- **Splash auto-heal**: the lock screen can now only appear when a *usable*
  credential exists (PIN, pattern, or working biometric). If the lock flag is on
  but nothing can actually be verified, the flag is automatically turned OFF
  (logged as `SECURITY_HEAL`) and the app opens without a password.
- **LockScreen auto-heal**: same guarantee applied inside the lock screen itself —
  it is impossible to be trapped behind a password with no way in.
- **Upgrade migration**: when upgrading from any pre-1.1.1 install, an app lock
  that was never configured by the user (no `lock_setup_confirmed` flag) is
  removed automatically on first launch — old builds could leave
  `lock_enabled` on with a PIN the owner never chose.

### Added: automated boot verification
- `test/boot_flow_test.dart` — 4 widget tests exercising the real boot path on
  a real SQLite database, generating golden screenshots under `test/goldens/`:
  1. fresh install → onboarding, **no password/lock screen**
  2. onboarded + lock disabled → home, no password
  3. lock enabled in Keamanan → lock screen appears
  4. startup failure → visible error screen + retry (never white)

### Build & compatibility
- AGP 9 compatibility: vendored `print_bluetooth_thermal`, `audioplayers_android`,
  `mobile_scanner` and `share_plus` under `plugins/` with single clean gradle
  scripts (upstream ships conflicting AGP 8/9 scripts that break evaluation).
- Pre-JNI Android implementations pinned via `dependency_overrides`
  (`path_provider_android 2.2.10`, `shared_preferences_android 2.4.10`): the
  newer rewrites embed jni natives and force a multi-GB NDK download for a
  feature this app never uses.
- Jetifier disabled — every resolved plugin is AndroidX-native.
- Android: compileSdk/targetSdk 36, versionCode 3, versionName 1.1.1.
- `flutter analyze`: 0 issues; `flutter test`: 4/4 passing.

## 1.1.0 — 2026-12-09

### Lock flow rework (user request)
- **Fresh install now opens WITHOUT any password** — no PIN/pattern/biometric prompt on first run.
- The lock is fully optional and **customizable in Settings → Keamanan**:
  - create your own PIN (4–8 digits of your choice),
  - draw your own 3×3 pattern (min 4 dots),
  - enable biometric (fingerprint/Face ID) with PIN/pattern fallback,
  - one master switch "Kunci aplikasi" — OFF means the app always opens without a password.
- Separate cashier PIN (restricted role) and a danger-zone to wipe all keys back to password-free mode.
- Onboarding no longer asks for any credentials; it only collects store identity.
- Pattern/PIN setup dialogs rewritten (two-phase confirm), lockout cooldown on 5 wrong attempts kept.

### Other
- Hardened compile issues (type-safe folds, chart axis labels, import paths).
- CI artifacts rebuilt for all platforms on the v1.1.0 release.

## 1.0.0 — 2026-12-09

- Initial release: offline-first POS with local SQLite, three-level menu,
  Kasir/Produk/Stok/Transaksi/Pelanggan/Pengeluaran/Laporan/Supplier, Gemini AI
  hub, Print Center (bluetooth + PDF), sponsor branding by Pramuka Ambalan
  Habibie & Ainun — Pangkalan SMK Tri Dharma 2 Bogor.
