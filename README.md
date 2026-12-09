# KASIRIN

**Offline-first POS / cashier application for Indonesian warungs & toko — Android, iOS, Windows, macOS & Linux (Flutter).**

> Sponsored by **Pramuka Ambalan Habibie & Ainun — Pangkalan SMK Tri Dharma 2 Bogor**
> The sponsor appears on the splash screen, lock screen, side menu, About page, receipt watermark and every PDF report footer.

---

## Highlights

- **100% local SQLite database** — all master data & transactions are stored on-device, fully usable offline. Backup/restore via JSON export.
- **No password on fresh install.** The app opens directly. The owner can *optionally* enable a lock later in **Settings → Keamanan** with a fully **custom PIN (4–8 digits), custom 3×3 pattern, or biometric (fingerprint/Face ID)** with fallback — and can turn it off again anytime.
- **Owner vs Cashier modes** — a separate cashier PIN unlocks a restricted role: no cost price, no profit reports, no void/edit/delete. Every sensitive action lands in the **audit log** (who, when, what).
- **Three-level feature menu** — Level 1 (daily selling), Level 2 (customers, expenses, reports, suppliers), Level 3 (AI, multi-store, integrations, security) so the app never overwhelms with every feature at once.
- **Command Center** — real-time dashboard, global search (products / customers / invoice numbers / transactions / suppliers), notification center (low stock, expiry, supplier debt due, kasbon overdue, security alerts), dark-mode toggle, backup center.
- **4 payment methods**: Tunai (quick amount keys + change), **Kasbon** (debtor name REQUIRED, installments, overdue reminders), **QRIS** (Gapura Dana / Midtrans / Order Kuota — payment status follows the **gateway webhook/status**, never manual confirmation; admin fee printed on the receipt), **Campuran** (cash + QRIS).
- **Full inventory**: barcode scan (`mobile_scanner`) → local SQLite → **Open Food Facts** fallback (name + image cached), internal barcode generator, purchase orders (draft → dipesan → sebagian → selesai with automatic stock & supplier-debt), **stock opname** (auto diff + reasons), expiry tracking with alerts, price history, **konsinyasi** (consignment stock + payable settlement).
- **Suppliers**: profiles, credit terms with due-date alerts, **cross-supplier price comparison** (cheapest highlighted with % diff).
- **CRM**: purchase history, visit frequency, total spend, favourite products, loyalty points.
- **Print Center**: bluetooth thermal printers (58mm/80mm, multiple copies, test print) via ESC/POS, plus **PDF receipts with a thin transparent sponsor watermark** shareable to WhatsApp. Barcode label sheets included.
- **Closing & finance**: one-tap daily closing (turnover, cash/QRIS/kasbon/expense/profit), cash reconciliation with diff, automatic **general ledger**, public/private expense separation, daily/weekly/monthly turnover targets with progress.
- **Low-stock alert sound**: when stock hits the minimum (esp. 1), a bright **"tit" beep plays 5×** (mutable in settings).
- **Gemini AI with real function calling**: the model reads **live SQLite data** through tools and can render **10 chart types** (bar, line, pie, donut, area, stacked bar, horizontal bar, scatter, radar, combo), business advice, smart restock forecast, fraud monitoring and AI daily/monthly PDF reports. The API key is stored **only** in the device's secure storage.

Theme: warm coffee brown `#5D4037 / #4E342E` + highlight yellow `#FBC02D / #F9A825`, cream background `#FFFDF7`, soft-yellow cards `#FFF8E1` — with a complete dark mode.

---

## Screenshots

_(coming soon — run the app and drop screenshots into `docs/img/`)_

## Architecture

```
lib/
├── main.dart               # entry, routes, theme
├── core/                   # theme (light/dark), constants (sponsor, levels), utils, app state
├── data/
│   ├── database.dart       # SQLite schema (23 tables) + seed + FFI for desktop
│   ├── models.dart         # plain data models
│   ├── repo.dart           # repository (settings, products, txns, kasbon, CRM...)
│   └── repo_ext.dart       # suppliers, PO, opname, konsinyasi, closing, ledger, fraud
├── services/
│   ├── auth_service.dart   # app lock: optional PIN/pattern/biometric (hashed, audited)
│   ├── ai_service.dart     # Gemini REST + function calling (query_data, generate_chart)
│   ├── print_service.dart  # PDF receipts w/ watermark, ESC/POS, labels, reports, coupons
│   ├── qris_service.dart   # gateway integration + webhook verification + demo mode
│   ├── notification_service.dart, sound_service.dart (tit ×5), backup_service.dart,
│   └── global_search.dart  # command-center universal search
├── features/               # screens per feature (lock, home, pos, products, reports, settings, ai…)
└── widgets/                # shared widgets + 10-type chart renderer (fl_chart)
```

See [docs/DATABASE.md](docs/DATABASE.md) for the full schema and [docs/AI_FUNCTION_CALLING.md](docs/AI_FUNCTION_CALLING.md) for the AI tool protocol.

## Lock behavior (important)

| State | Behavior |
| --- | --- |
| Fresh install (default) | **No password** — app opens straight to onboarding/home |
| Settings → Keamanan → create PIN/pattern/biometric | Credentials stored **hashed** (SHA-256, salted) |
| Toggle "Kunci aplikasi" ON | Lock screen appears on app start; "Kunci Sekarang" available on home |
| Toggle OFF / delete all keys | Back to password-free entry |
| 5 wrong attempts | Cooldown + security alert notification (audited) |

## Build & release

```bash
flutter pub get
flutter run                 # or flutter build apk --release
```

For desktop: `flutter create --platforms=windows,linux,macos .` once, then `flutter build windows|linux|macos --release`.
For iOS: `flutter create --platforms=ios . && bash scripts/patch_ios.sh && flutter build ios --release --no-codesign`.

**CI**: `.github/workflows/release.yml` builds **Android APK, Windows zip, Linux tar.gz, macOS app and an unsigned iOS IPA** automatically on every GitHub Release and attaches them to the release page. [docs/BUILD_AND_RELEASE.md](docs/BUILD_AND_RELEASE.md)

## Security notes

- The Gemini API key is entered in-app and kept in `flutter_secure_storage` (encrypted prefs on Android / Keychain on iOS) — **never hardcoded**, never shipped in the repo.
- PIN/pattern/cashier PIN are stored salted & hashed; patterns are never stored raw.
- QRIS live payments trust only gateway webhook/status responses; webhook payloads are signature-verified.
- See [SECURITY.md](SECURITY.md).

## Sponsorship

This project is proudly supported by **Pramuka Ambalan Habibie & Ainun — Pangkalan SMK Tri Dharma 2 Bogor**. Branding placement requirements and the watermark spec are documented in [docs/SPONSORSHIP.md](docs/SPONSORSHIP.md).

## License

MIT — see [LICENSE](LICENSE).
