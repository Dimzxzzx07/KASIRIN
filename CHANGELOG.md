# Changelog

## 1.1.1 — 2026-12-09

### Anti-lockout safety net (hotfix)
- The previously distributed APK (built 2026-12-08 19:38 UTC) was compiled from a
  pre-fix working tree and could still show a password prompt at startup. Rebuilt
  from the fixed source.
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
- AGP 9 compatibility: vendored `print_bluetooth_thermal`, `audioplayers_android`,
  `mobile_scanner` and `share_plus` under `plugins/` with single clean gradle
  scripts (upstream ships conflicting AGP 8/9 scripts that break evaluation).
- Android: compileSdk/targetSdk 36, versionCode 3, versionName 1.1.1.
- `flutter analyze`: 0 issues.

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

Initial release.

- Local SQLite storage (23 tables) with desktop FFI support, seed data and JSON backup/restore.
- Optional app lock: custom PIN (4–8), custom 3×3 pattern, biometric with fallback; owner/cashier roles; audit log. Fresh install = no password.
- Three-level feature menu, Command Center with global search, notification center, dark mode.
- POS: product grid, live search, category filter, barcode scanning (mobile_scanner) with Open Food Facts fallback, internal barcode generator, cart with repeat-tap qty, hold transactions, promo/coupon codes.
- Payments: Tunai, Kasbon (name required, installments, due reminders), QRIS (gateway webhook/status, admin fee on receipt, demo mode), Campuran.
- Receipts: bluetooth thermal 58/80 mm (ESC/POS) + PDF with transparent sponsor watermark; barcode label sheets; daily report PDFs shareable to WhatsApp.
- Inventory: low stock + expiry alerts, stock opname with auto diff & reasons, purchase orders with automatic stock and supplier debt, konsinyasi (consignment) with payable settlement, price history.
- Suppliers with credit terms and cross-supplier price comparison; CRM with loyalty points.
- Finance: daily closing with cash reconciliation, automatic general ledger, targets (daily/weekly/monthly), public/private expense split.
- Low-stock "tit" alert sound ×5 (mutable).
- Gemini AI: real function calling against SQLite, 10 chart types, business advisor, restock forecast, fraud scan, AI narrative reports.
- Multi-store management.
- CI release workflow building Android/iOS/Windows/Linux/macOS artifacts onto GitHub Releases.
